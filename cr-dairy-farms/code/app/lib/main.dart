// Implements: GEN-003, NFR-008, SEC-007, AUTH-005, AUTH-006, OFF-002, OFF-007, DATA-010, NTF-001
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
import 'core/strings.dart';
import 'data/background_sync.dart';
import 'data/file_pending_store.dart';
import 'firebase_options.dart';
import 'push/push_service.dart';
import 'screens/common/root_gate.dart';
import 'services.dart';

/// Starts Firebase, App Check (SEC-007) and crash reporting without personal data (NFR-008), then restores the session (AUTH-005).
// @req GEN-003, NFR-001, NFR-008, SEC-007, AUTH-005, OFF-002, OFF-007, DATA-010
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await FirebaseAppCheck.instance.activate(
    androidProvider: kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug,
    appleProvider: kReleaseMode ? AppleProvider.appAttest : AppleProvider.debug,
  );
  // Crash reports carry stack traces only: no user id, phone number or other personal data is attached.
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(kReleaseMode);
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };
  await _clearCachedDataIfLoggedOut();
  // Everything already loaded stays readable without a connection (OFF-007).
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);
  await localeController.restore();
  svc = Services.live(pending: await FilePendingStore.open());
  svc.session.onResume = () => svc.sync.syncNow(force: true);
  svc.session.start();
  svc.sync.start();
  PushService(users: svc.users, session: svc.session, pending: svc.pending).start();
  await registerBackgroundSync();
  runApp(const CrDairyApp(home: RootGate()));
}

/// After a logout the saved Firestore data is wiped at the next start, before anything reads it (AUTH-006).
// @req AUTH-006
Future<void> _clearCachedDataIfLoggedOut() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(SessionController.clearCacheFlag) ?? false) {
      await FirebaseFirestore.instance.clearPersistence();
      await prefs.remove(SessionController.clearCacheFlag);
    }
  } catch (_) {
    // Wiping is best effort: every query is filtered by the signed-in user, so another user's data is never shown.
  }
}
