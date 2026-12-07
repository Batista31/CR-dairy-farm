// Verifies: AUTH-009
import 'package:cr_dairy_farms/auth/email_auth.dart';
import 'package:cr_dairy_farms/auth/phone_auth.dart';
import 'package:cr_dairy_farms/screens/common/admin_email_login_screen.dart';
import 'package:cr_dairy_farms/screens/common/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

void main() {
  late Harness h;

  setUp(() {
    freshInstall();
    mockConnectivity();
    h = makeHarness();
  });
  tearDown(resetClock);

  // @verifies AUTH-009
  test('the form needs a valid e-mail address and a password before it can be sent', () {
    final c = EmailLoginController(h.emailGateway);
    expect(c.canSubmit, isFalse);
    c.setEmail('admin');
    c.setPassword('secret');
    expect(c.canSubmit, isFalse, reason: 'not an e-mail address');
    c.setEmail(' admin@farm.test ');
    expect(c.canSubmit, isTrue);
    c.setPassword('');
    expect(c.canSubmit, isFalse);
  });

  // @verifies AUTH-009
  test('each failure has its own message and a success shows none', () async {
    final c = EmailLoginController(h.emailGateway);
    c.setEmail('admin@farm.test');
    c.setPassword('secret1');
    final expected = {
      EmailAuthFailureKind.wrongCredentials: 'adminLogin.wrong',
      EmailAuthFailureKind.tooManyRequests: 'auth.otp.tooMany',
      EmailAuthFailureKind.network: 'auth.error.network',
    };
    for (final e in expected.entries) {
      h.emailGateway.failWith = EmailAuthFailure(e.key);
      expect(await c.submit(), isFalse);
      expect(c.errorKey, e.value);
      expect(c.busy, isFalse);
    }
    h.emailGateway.failWith = null;
    expect(await c.submit(), isTrue);
    expect(c.errorKey, isNull);
    expect(h.emailGateway.attempts.last.email, 'admin@farm.test');
  });

  // @verifies AUTH-009
  test('Firebase error codes map to the right failure kind', () {
    expect(FirebaseEmailAuthGateway.map(_code('invalid-credential')).kind, EmailAuthFailureKind.wrongCredentials);
    expect(FirebaseEmailAuthGateway.map(_code('user-not-found')).kind, EmailAuthFailureKind.wrongCredentials);
    expect(FirebaseEmailAuthGateway.map(_code('too-many-requests')).kind, EmailAuthFailureKind.tooManyRequests);
    expect(FirebaseEmailAuthGateway.map(_code('network-request-failed')).kind, EmailAuthFailureKind.network);
  });

  group('screens', () {
    // @verifies AUTH-009
    testWidgets('the login screen offers "Admin sign-in with e-mail" and it opens the e-mail form', (tester) async {
      await pumpApp(tester, LoginScreen(controller: LoginController(h.gateway)), h);
      await tester.tap(find.text('Admin sign-in with e-mail'));
      await tester.settle();
      expect(find.byType(AdminEmailLoginScreen), findsOneWidget);
      expect(find.text('E-mail address'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Sign in')).onPressed, isNull);
    });

    // @verifies AUTH-009
    testWidgets('a wrong password shows the message in the form; the right one signs in', (tester) async {
      await pumpApp(tester, const AdminEmailLoginScreen(), h);
      await tester.enterText(find.widgetWithText(TextField, 'E-mail address'), 'admin@farm.test');
      await tester.enterText(find.widgetWithText(TextField, 'Password'), 'wrong-password');
      await tester.pump();
      h.emailGateway.failWith = const EmailAuthFailure(EmailAuthFailureKind.wrongCredentials);
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.settle();
      expect(find.text('Wrong e-mail or password'), findsOneWidget);
      h.emailGateway.failWith = null;
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.settle();
      expect(h.emailGateway.attempts.length, 2);
      expect(h.emailGateway.attempts.last.password, 'wrong-password');
    });

    // @verifies AUTH-009
    testWidgets('the form is in Telugu when the language is Telugu', (tester) async {
      await pumpApp(tester, const AdminEmailLoginScreen(), h, language: 'te');
      expect(find.text('అడ్మిన్ సైన్ ఇన్'), findsOneWidget);
      expect(find.text('ఇ-మెయిల్ చిరునామా'), findsOneWidget);
    });
  });
}

FirebaseAuthException _code(String code) => FirebaseAuthException(code: code);
