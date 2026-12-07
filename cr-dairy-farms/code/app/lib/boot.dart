// Implements: GEN-003, UI-001, NFR-008, SEC-007, AUTH-005, AUTH-006, OFF-002, OFF-007, DATA-010, NTF-001
import 'dart:async';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'auth/session_controller.dart';
import 'core/app_logo.dart';
import 'core/strings.dart';
import 'core/theme.dart';
import 'data/background_sync.dart';
import 'data/file_pending_store.dart';
import 'firebase_options.dart';
import 'push/push_service.dart';
import 'screens/common/root_gate.dart';
import 'services.dart';

/// Result of one start-up step, shown on screen so a stuck start can be reported precisely.
// @req UI-001
typedef BootStep = Future<void> Function();

/// Runs [step] but never waits longer than [limit]; a step that is not essential only logs its failure.
// @req UI-001, GEN-003
Future<void> runBootStep(String name, BootStep step, {Duration limit = const Duration(seconds: 15), bool essential = false, void Function(String)? onProgress}) async {
  onProgress?.call(name);
  try {
    await step().timeout(limit);
  } catch (e) {
    debugPrint('Boot step "$name" failed: $e');
    if (essential) throw BootFailure(name, e);
  }
}

// @req UI-001
class BootFailure implements Exception {
  BootFailure(this.step, this.cause);
  final String step;
  final Object cause;
  @override
  String toString() => '$step: $cause';
}

/// First thing on screen: logo, the current start-up step, and — if something essential fails — the reason and a Retry button.
/// The real app replaces it as soon as start-up finishes (GEN-003, UI-001).
// @req UI-001, GEN-003
class BootApp extends StatefulWidget {
  const BootApp({super.key, this.start = startServices, this.launch = launchApp});

  final Future<void> Function(void Function(String step) progress) start;
  final VoidCallback launch;

  @override
  State<BootApp> createState() => _BootAppState();
}

// @req UI-001, GEN-003
class _BootAppState extends State<BootApp> {
  String _step = 'Starting';
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() => _error = null);
    try {
      await widget.start((s) {
        if (mounted) setState(() => _step = s);
      });
      widget.launch();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.light();
    final scheme = theme.colorScheme;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Scaffold(
        backgroundColor: scheme.primary,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const AppLogo(size: 120),
              const SizedBox(height: 20),
              Text('CR Dairy Farms', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: scheme.onPrimary)),
              const SizedBox(height: 28),
              if (_error == null) ...[
                CircularProgressIndicator(color: scheme.onPrimary),
                const SizedBox(height: 12),
                Text('$_step…', style: TextStyle(color: scheme.onPrimary.withValues(alpha: 0.8))),
              ] else ...[
                Text("Couldn't start the app", style: TextStyle(color: scheme.onPrimary, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: scheme.onPrimary.withValues(alpha: 0.85))),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: scheme.onPrimary, foregroundColor: scheme.primary),
                  onPressed: _run,
                  child: const Text('Retry'),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Hands over from the start-up screen to the real app.
// @req GEN-003
void launchApp() => runApp(const CrDairyApp(home: RootGate()));

/// Starts Firebase, App Check (SEC-007) and crash reporting without personal data (NFR-008), then restores the session (AUTH-005).
/// Only Firebase and the local services are essential; App Check, crash reports, push and background sync may fail without blocking.
// @req GEN-003, NFR-001, NFR-008, SEC-007, AUTH-005, OFF-002, OFF-007, DATA-010, NTF-001
Future<void> startServices(void Function(String step) progress) async {
  await runBootStep('Connecting', () async {
    if (Firebase.apps.isEmpty) {
      try {
        await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      } catch (e) {
        // A single plugin (for example crash reports) failing to report in must not stop the app: use the app Firebase already created.
        Firebase.app();
        debugPrint('Firebase started with a plugin warning: $e');
      }
    }
  }, essential: true, onProgress: progress);
  await runBootStep('Securing', () => FirebaseAppCheck.instance.activate(
        androidProvider: kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug,
        appleProvider: kReleaseMode ? AppleProvider.appAttest : AppleProvider.debug,
      ), limit: const Duration(seconds: 8), onProgress: progress);
  await runBootStep('Crash reports', () async {
    // Crash reports carry stack traces only: no user id, phone number or other personal data is attached.
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(kReleaseMode);
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }, limit: const Duration(seconds: 5), onProgress: progress);
  await runBootStep('Preparing data', () async {
    await _clearCachedDataIfLoggedOut();
    // Everything already loaded stays readable without a connection (OFF-007).
    FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);
    await localeController.restore();
    svc = Services.live(pending: await FilePendingStore.open());
  }, essential: true, onProgress: progress);
  await runBootStep('Restoring session', () async {
    svc.session.onResume = () => svc.sync.syncNow(force: true);
    svc.session.start();
    svc.sync.start();
  }, essential: true, limit: const Duration(seconds: 5), onProgress: progress);
  await runBootStep('Notifications', () async {
    PushService(users: svc.users, session: svc.session, pending: svc.pending).start();
  }, limit: const Duration(seconds: 5), onProgress: progress);
  // Not awaited for long: the app must open even when the phone is slow to register background work.
  await runBootStep('Background sync', registerBackgroundSync, limit: const Duration(seconds: 5), onProgress: progress);
}

/// After a logout the saved Firestore data is wiped at the next start, before anything reads it (AUTH-006).
// @req AUTH-006
Future<void> _clearCachedDataIfLoggedOut() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(SessionController.clearCacheFlag) ?? false) {
      await FirebaseFirestore.instance.clearPersistence().timeout(const Duration(seconds: 8));
      await prefs.remove(SessionController.clearCacheFlag);
    }
  } catch (_) {
    // Wiping is best effort: every query is filtered by the signed-in user, so another user's data is never shown.
  }
}
