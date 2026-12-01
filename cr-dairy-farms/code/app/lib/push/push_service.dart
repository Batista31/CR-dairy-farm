// Implements: NTF-001, NTF-002, NTF-009, NTF-010
import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../auth/session_controller.dart';
import '../core/ist.dart';
import '../data/pending_store.dart';
import '../data/repositories.dart';
import '../navigation.dart';
import 'open_link.dart';

/// Push notifications: asks permission after the first sign-in, saves this phone's token on the user's profile (and removes it on
/// logout), shows messages that arrive while the app is open, and opens the right screen when one is tapped (NTF-001, NTF-009).
/// The text arrives already in the user's language (NTF-010).
// @req NTF-001, NTF-002, NTF-009, NTF-010
class PushService {
  PushService({required UserRepository users, required SessionController session, required PendingStore pending})
      : _users = users,
        _session = session,
        _pending = pending;

  final UserRepository _users;
  final SessionController _session;
  final PendingStore _pending;
  final FirebaseMessaging _fcm = FirebaseMessaging.instance;

  String? _registeredFor;
  String? _token;
  StreamSubscription<String>? _refreshSub;

  void start() {
    _session.beforeSignOut = unregister;
    _session.addListener(_onSession);
    FirebaseMessaging.onMessage.listen(_foreground);
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data['route'] as String?));
    _fcm.getInitialMessage().then((m) {
      if (m != null) _openLater(m.data['route'] as String?);
    });
    _onSession();
  }

  Future<void> _onSession() async {
    final uid = _session.uid;
    final signedIn = _session.phase == SessionPhase.active || _session.phase == SessionPhase.admin;
    if (signedIn && uid != null && _registeredFor != uid) await _register(uid);
  }

  Future<void> _register(String uid) async {
    try {
      final settings = await _fcm.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await _fcm.getToken();
      if (token == null) return;
      _token = token;
      await _users.addToken(uid, token);
      _registeredFor = uid;
      _refreshSub?.cancel();
      _refreshSub = _fcm.onTokenRefresh.listen((t) async {
        _token = t;
        try {
          await _users.addToken(uid, t);
        } catch (_) {}
      });
    } catch (_) {
      // Notifications are a convenience: the app works without them, and the admin's alert list keeps every alert (NTF-008).
    }
  }

  /// Removes this phone's token from the profile; called just before logging out (NTF-001).
  Future<void> unregister() async {
    final uid = _registeredFor;
    final token = _token;
    _registeredFor = null;
    _refreshSub?.cancel();
    if (uid == null || token == null) return;
    try {
      await _users.removeToken(uid, token);
      await _fcm.deleteToken();
    } catch (_) {}
  }

  /// A message that arrives while the app is open is shown as a banner with an "Open" button. A reminder is dropped when this phone
  /// already holds that delivery waiting to upload (NTF-002).
  Future<void> _foreground(RemoteMessage m) async {
    final kind = m.data['kind'] as String?;
    if (kind == 'reminder_morning' || kind == 'reminder_evening') {
      final slot = kind == 'reminder_morning' ? 'morning' : 'evening';
      final today = Ist.today();
      final waiting = (await _pending.all()).any((d) => d.vendorId == _session.uid && d.date == today && d.slot.name == slot);
      if (waiting) return;
    }
    final text = [m.notification?.title, m.notification?.body].whereType<String>().join('\n');
    if (text.isEmpty) return;
    final route = m.data['route'] as String?;
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 8), action: route == null ? null : SnackBarAction(label: 'OK', onPressed: () => _open(route))));
  }

  void _open(String? route) => openDeepLink(route, isAdmin: _session.isAdmin);

  /// From a cold start the navigator is not ready yet.
  void _openLater(String? route) => Future<void>.delayed(const Duration(seconds: 2), () => _open(route));
}
