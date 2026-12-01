// Verifies: AUTH-003, AUTH-005, AUTH-006, AUTH-008, I18N-002
import 'package:cr_dairy_farms/auth/session_controller.dart';
import 'package:cr_dairy_farms/core/strings.dart';
import 'package:cr_dairy_farms/data/api.dart';
import 'package:cr_dairy_farms/data/repositories.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Harness h;
  late SessionController session;

  setUp(() {
    freshInstall();
    h = makeHarness();
    session = SessionController(auth: h.auth, api: h.api, vendors: VendorRepository(h.db), users: UserRepository(h.db));
  });

  tearDown(() {
    session.dispose();
    resetClock();
  });

  Future<void> signIn(String uid, {required String role, String? status}) async {
    h.api.handler = (name, data) => name == 'bootstrapSession' ? {'role': role, 'status': status, 'claimsChanged': false} : {};
    session.start();
    h.auth.emit(FakeUser(uid));
    await pumpEventQueue(times: 30);
  }

  // @verifies AUTH-005
  test('a signed-in user is restored when the app starts, with no new sign-in', () async {
    await seedVendor(h.db, 'v1');
    expect(session.phase, SessionPhase.starting);
    await signIn('v1', role: 'vendor', status: 'active');
    expect(session.phase, SessionPhase.active);
    expect(session.uid, 'v1');
    expect(h.api.called('bootstrapSession').length, 1);
  });

  // @verifies AUTH-003
  test('every role and status leads to its own screen', () async {
    final expected = {
      ('admin', null): SessionPhase.admin,
      ('vendor', 'active'): SessionPhase.active,
      ('vendor', 'pending'): SessionPhase.pending,
      ('vendor', 'rejected'): SessionPhase.rejected,
      ('vendor', 'deactivated'): SessionPhase.deactivated,
      ('none', null): SessionPhase.needsSignup,
    };
    for (final entry in expected.entries) {
      final fresh = SessionController(auth: h.auth, api: h.api, vendors: VendorRepository(h.db), users: UserRepository(h.db));
      h.api.handler = (name, data) => name == 'bootstrapSession' ? {'role': entry.key.$1, 'status': entry.key.$2} : {};
      fresh.start();
      h.auth.emit(FakeUser('u-${entry.key.$1}-${entry.key.$2}'));
      await pumpEventQueue(times: 30);
      expect(fresh.phase, entry.value, reason: '${entry.key}');
      h.auth.emit(null);
      await pumpEventQueue();
      expect(fresh.phase, SessionPhase.signedOut);
      fresh.dispose();
    }
  });

  // @verifies AUTH-008
  test('a vendor who is deactivated while the app is open is moved to the Deactivated screen without a new login', () async {
    await seedVendor(h.db, 'v1');
    await signIn('v1', role: 'vendor', status: 'active');
    expect(session.phase, SessionPhase.active);
    await h.db.collection('vendors').doc('v1').update({'status': 'deactivated'});
    await pumpEventQueue(times: 30);
    expect(session.phase, SessionPhase.deactivated);
    await h.db.collection('vendors').doc('v1').update({'status': 'active'});
    await pumpEventQueue(times: 30);
    expect(session.phase, SessionPhase.active, reason: 'reactivation is picked up as well');
  });

  // @verifies AUTH-008
  test('refresh re-checks the status with the server each time (also called on resume and every 60 seconds)', () async {
    await seedVendor(h.db, 'v1');
    await signIn('v1', role: 'vendor', status: 'active');
    final before = h.api.called('bootstrapSession').length;
    h.api.handler = (name, data) => {'role': 'vendor', 'status': 'deactivated'};
    await session.refresh();
    expect(h.api.called('bootstrapSession').length, before + 1);
    expect(session.phase, SessionPhase.deactivated);
  });

  // @verifies AUTH-005
  test('with no connection and no saved role, the app offers a retry instead of guessing', () async {
    h.api.failWith = const ApiException('unavailable', '');
    session.start();
    h.auth.emit(FakeUser('v1'));
    await pumpEventQueue(times: 30);
    expect(session.phase, SessionPhase.starting);
    expect(session.resolveFailed, isTrue);
  });

  // @verifies AUTH-006
  test('logging out removes the push token first, marks cached data to be wiped on the next start, and returns to the login screen', () async {
    await seedVendor(h.db, 'v1');
    await signIn('v1', role: 'vendor', status: 'active');
    var tokenRemoved = false;
    session.beforeSignOut = () async => tokenRemoved = true;
    await session.signOut();
    await pumpEventQueue();
    expect(tokenRemoved, isTrue);
    expect(h.auth.signOuts, 1);
    expect(session.phase, SessionPhase.signedOut);
    expect((await SharedPreferences.getInstance()).getBool(SessionController.clearCacheFlag), isTrue);
  });

  // @verifies I18N-002
  test('signing in on a new phone adopts the language saved on the profile', () async {
    await seedVendor(h.db, 'v1');
    await h.db.collection('users').doc('v1').set({'role': 'vendor', 'phone': '+91v1', 'language': 'te', 'fcmTokens': <String>[]});
    expect(localeController.locale.languageCode, 'en');
    await signIn('v1', role: 'vendor', status: 'active');
    expect(localeController.locale.languageCode, 'te');
  });

  // @verifies I18N-002
  test('changing the language while signed in saves it on the profile', () async {
    await seedVendor(h.db, 'v1');
    await h.db.collection('users').doc('v1').set({'role': 'vendor', 'phone': '+91v1', 'language': 'en', 'fcmTokens': <String>[]});
    await signIn('v1', role: 'vendor', status: 'active');
    await localeController.choose('te');
    expect((await h.db.collection('users').doc('v1').get()).data()!['language'], 'te');
  });
}
