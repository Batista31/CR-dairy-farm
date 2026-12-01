// Implements: AUTH-003, AUTH-005, AUTH-006, AUTH-008, I18N-002
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/strings.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../data/repositories.dart';

/// Which screen the signed-in person belongs on (AUTH-003).
// @req AUTH-003
enum SessionPhase { starting, signedOut, needsSignup, pending, active, rejected, deactivated, admin }

/// Knows who is signed in and what their account status is. It restores the session on launch (AUTH-005) and re-checks the
/// status on every resume and every 60 seconds while the app is open (AUTH-008).
// @req AUTH-003, AUTH-005, AUTH-006, AUTH-008, I18N-002
class SessionController extends ChangeNotifier with WidgetsBindingObserver {
  SessionController({required FirebaseAuth auth, required Api api, required VendorRepository vendors, required UserRepository users})
      : _auth = auth,
        _api = api,
        _vendors = vendors,
        _users = users;

  static const String clearCacheFlag = 'clearFirestoreCacheOnStart';

  final FirebaseAuth _auth;
  final Api _api;
  final VendorRepository _vendors;
  final UserRepository _users;

  /// Runs just before logging out, while still signed in (removes this phone's push token).
  Future<void> Function()? beforeSignOut;

  /// Called every time the app returns to the foreground (the offline sync uses it).
  VoidCallback? onResume;

  SessionPhase phase = SessionPhase.starting;
  User? user;
  Vendor? vendor;

  /// Set when the status could not be determined (for example offline on first launch); the splash offers a retry.
  bool resolveFailed = false;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<Vendor?>? _vendorSub;
  Timer? _poll;
  bool _resolving = false;

  String? get uid => user?.uid;
  String get phone => user?.phoneNumber ?? '';
  bool get isAdmin => phase == SessionPhase.admin;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _authSub = _auth.authStateChanges().listen(_onAuth);
    _poll = Timer.periodic(const Duration(seconds: 60), (_) => refresh());
    localeController.onChanged = _saveLanguage;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    _vendorSub?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
      onResume?.call();
    }
  }

  Future<void> _saveLanguage(String code) async {
    final id = uid;
    if (id == null || phase == SessionPhase.signedOut || phase == SessionPhase.needsSignup) return;
    try {
      await _users.setLanguage(id, code);
    } catch (_) {
      // Saved on the next change; the choice is also kept on this phone.
    }
  }

  Future<void> _onAuth(User? next) async {
    user = next;
    _vendorSub?.cancel();
    _vendorSub = null;
    vendor = null;
    resolveFailed = false;
    if (next == null) {
      _set(SessionPhase.signedOut);
      return;
    }
    _set(SessionPhase.starting);
    await refresh();
  }

  void _set(SessionPhase next) {
    if (phase != next) {
      phase = next;
    }
    notifyListeners();
  }

  /// Re-checks who the user is and their status; safe to call at any time (AUTH-008).
  Future<void> refresh() async {
    final current = user;
    if (current == null || _resolving) return;
    _resolving = true;
    try {
      final info = await _api.bootstrapSession(language: localeController.locale.languageCode);
      if (info.claimsChanged || phase == SessionPhase.starting) await current.getIdToken(true);
      resolveFailed = false;
      await _apply(info.role, info.status);
    } on ApiException catch (e) {
      if (e.code == 'unauthenticated') {
        await signOut();
      } else {
        await _fallbackFromToken(current);
      }
    } catch (_) {
      await _fallbackFromToken(current);
    } finally {
      _resolving = false;
    }
  }

  /// No connection: use the role and status carried on the saved token and the cached vendor record.
  Future<void> _fallbackFromToken(User current) async {
    try {
      final result = await current.getIdTokenResult();
      final role = result.claims?['role'] as String?;
      final status = result.claims?['status'] as String?;
      if (role == null) {
        resolveFailed = phase == SessionPhase.starting;
        notifyListeners();
        return;
      }
      resolveFailed = false;
      await _apply(role, status);
    } catch (_) {
      resolveFailed = phase == SessionPhase.starting;
      notifyListeners();
    }
  }

  Future<void> _apply(String role, String? status) async {
    final id = uid!;
    if (role == 'admin') {
      _vendorSub?.cancel();
      _vendorSub = null;
      await _adoptProfileLanguage(id);
      _set(SessionPhase.admin);
    } else if (role == 'vendor') {
      _watchVendor(id);
      await _adoptProfileLanguage(id);
      _set(_phaseForStatus(status));
    } else {
      _set(SessionPhase.needsSignup);
    }
  }

  static SessionPhase _phaseForStatus(String? status) => switch (status) {
        'active' => SessionPhase.active,
        'rejected' => SessionPhase.rejected,
        'deactivated' => SessionPhase.deactivated,
        _ => SessionPhase.pending,
      };

  /// Live vendor record: a change of status on the server (approved, rejected, deactivated) is reflected at once.
  void _watchVendor(String id) {
    if (_vendorSub != null) return;
    _vendorSub = _vendors.watch(id).listen((v) async {
      final previous = vendor?.status;
      vendor = v;
      if (v != null && previous != null && previous != v.status) {
        try {
          await user?.getIdToken(true); // storage rules read the status from the token
        } catch (_) {}
        _set(_phaseForStatus(v.status));
      } else {
        notifyListeners();
      }
    }, onError: (_) {});
  }

  /// On a new phone, the language saved on the profile replaces the default (I18N-002).
  Future<void> _adoptProfileLanguage(String id) async {
    try {
      final profile = await _users.watch(id).first.timeout(const Duration(seconds: 5));
      localeController.adopt(profile?.language);
    } catch (_) {}
  }

  /// Logs out. Cached Firestore data is cleared on the next start, before anything reads it (AUTH-006).
  Future<void> signOut() async {
    try {
      await beforeSignOut?.call();
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(clearCacheFlag, true);
    } catch (_) {}
    await _auth.signOut();
  }
}
