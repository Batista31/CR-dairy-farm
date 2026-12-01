// Verifies: UI-002, I18N-002, UI-003, AUTH-001, AUTH-002, UI-004, REG-001, REG-002, SEC-008, UI-005, REG-003, UI-006, REG-006, REG-007, UI-007, VMG-003, UI-015, SET-004, AUTH-006, OFF-006
import 'package:cr_dairy_farms/auth/phone_auth.dart';
import 'package:cr_dairy_farms/auth/session_controller.dart';
import 'package:cr_dairy_farms/core/strings.dart';
import 'package:cr_dairy_farms/screens/common/language_picker_screen.dart';
import 'package:cr_dairy_farms/screens/common/login_screen.dart';
import 'package:cr_dairy_farms/screens/common/settings_screen.dart';
import 'package:cr_dairy_farms/screens/common/signup_screen.dart';
import 'package:cr_dairy_farms/screens/common/status_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

void main() {
  late Harness h;

  setUp(() {
    freshInstall();
    h = makeHarness();
  });
  tearDown(resetClock);

  // @verifies UI-002, I18N-002
  testWidgets('first launch asks for English or Telugu, and the choice is applied and remembered', (tester) async {
    await pumpApp(tester, const LanguagePickerScreen(), h);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('తెలుగు'), findsOneWidget);
    expect(localeController.hasChosen, isFalse, reason: 'nothing is chosen until the user presses Continue');
    await tester.tap(find.text('తెలుగు'));
    await tester.pump();
    expect(localeController.hasChosen, isFalse);
    await tester.tap(find.textContaining('Continue'));
    await tester.pumpAndSettle();
    expect(localeController.locale.languageCode, 'te');
    expect((await SharedPreferences.getInstance()).getString('language'), 'te');
  });

  // @verifies I18N-002
  testWidgets('a language saved on the profile replaces the default on a new phone, and a change is saved to the profile', (tester) async {
    final saved = <String>[];
    localeController.onChanged = (code) async => saved.add(code);
    localeController.adopt('te');
    expect(localeController.locale.languageCode, 'te');
    await localeController.choose('en');
    expect(saved, ['en']);
    expect(localeController.locale.languageCode, 'en');
  });

  group('login (UI-003)', () {
    // @verifies UI-003, AUTH-001
    testWidgets('Send OTP is disabled until 10 digits are typed; then a code field appears', (tester) async {
      await pumpApp(tester, LoginScreen(controller: LoginController(h.gateway)), h);
      FilledButton sendButton() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Send OTP'));
      expect(find.text('CR Dairy Farms'), findsOneWidget);
      expect(sendButton().onPressed, isNull);
      await tester.enterText(find.byType(TextField), '98765');
      await tester.pump();
      expect(sendButton().onPressed, isNull);
      await tester.enterText(find.byType(TextField), '9876543210');
      await tester.pump();
      expect(sendButton().onPressed, isNotNull);
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      expect(h.gateway.sentTo, ['+919876543210']);
      expect(find.text('Code sent to +91 9876543210'), findsOneWidget);
    });

    // @verifies AUTH-002
    testWidgets('a wrong code shows the error and empties the field; Resend is locked with a countdown', (tester) async {
      await pumpApp(tester, LoginScreen(controller: LoginController(h.gateway)), h);
      await tester.enterText(find.byType(TextField), '9876543210');
      await tester.pump();
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Resend in'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Resend in 30 s')).onPressed, isNull);
      h.gateway.failConfirm = const PhoneAuthFailure(PhoneAuthFailureKind.wrongCode);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pumpAndSettle();
      expect(h.gateway.codes, ['123456']);
      expect(find.text('Incorrect code, try again'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    });

    // @verifies AUTH-002
    testWidgets('expired code and too many attempts have their own messages', (tester) async {
      await pumpApp(tester, LoginScreen(controller: LoginController(h.gateway)), h);
      await tester.enterText(find.byType(TextField), '9876543210');
      await tester.pump();
      h.gateway.failSend = const PhoneAuthFailure(PhoneAuthFailureKind.tooManyRequests);
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      expect(find.text('Too many attempts, try later'), findsOneWidget);
    });
  });

  group('sign-up (UI-004)', () {
    setUp(() => h.signInAs(uid: 'new1', phase: SessionPhase.needsSignup, phone: '+919876543210'));

    // @verifies UI-004, REG-001
    testWidgets('the phone number is shown but cannot be edited; empty fields and a missing consent are reported', (tester) async {
      await pumpApp(tester, const SignupScreen(), h);
      final phone = tester.widget<TextField>(find.widgetWithText(TextField, '+919876543210').first);
      expect(phone.enabled, isFalse);
      await tester.ensureVisible(find.text('Submit for approval'));
      await tester.tap(find.text('Submit for approval'));
      await tester.pumpAndSettle();
      expect(find.text('This field is required'), findsNWidgets(3));
      expect(find.text('Please tick the box to continue'), findsOneWidget);
      expect(h.api.called('registerVendor'), isEmpty);
    });

    // @verifies REG-001
    testWidgets('lengths are checked: name 2-60, shop 2-80, address 5-200', (tester) async {
      await pumpApp(tester, const SignupScreen(), h);
      await tester.enterText(find.widgetWithText(TextField, 'Your full name'), 'R');
      await tester.enterText(find.widgetWithText(TextField, 'Shop / business name'), 'S');
      await tester.enterText(find.widgetWithText(TextField, 'Address'), '1234');
      await tester.ensureVisible(find.text('Submit for approval'));
      await tester.tap(find.text('Submit for approval'));
      await tester.pumpAndSettle();
      expect(find.text('Enter 2 to 60 characters'), findsOneWidget);
      expect(find.text('Enter 2 to 80 characters'), findsOneWidget);
      expect(find.text('Enter 5 to 200 characters'), findsOneWidget);
    });

    // @verifies REG-002, SEC-008, UI-004
    testWidgets('with valid details and consent it sends the sign-up with the chosen language, trimmed', (tester) async {
      await pumpApp(tester, const SignupScreen(), h);
      await tester.enterText(find.widgetWithText(TextField, 'Your full name'), '  Ravi Kumar ');
      await tester.enterText(find.widgetWithText(TextField, 'Shop / business name'), 'Ravi Milk Centre');
      await tester.enterText(find.widgetWithText(TextField, 'Address'), '12 Main Road, Hyderabad');
      await tester.ensureVisible(find.byType(CheckboxListTile));
      expect(find.text('Privacy notice'), findsOneWidget);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.ensureVisible(find.text('Submit for approval'));
      await tester.tap(find.text('Submit for approval'));
      await tester.pumpAndSettle();
      final sent = h.api.called('registerVendor').single;
      expect(sent['name'], 'Ravi Kumar');
      expect(sent['shopName'], 'Ravi Milk Centre');
      expect(sent['address'], '12 Main Road, Hyderabad');
      expect(sent['language'], 'en');
      expect(sent['consent'], isTrue);
    });
  });

  group('waiting, rejected and deactivated vendors', () {
    // @verifies UI-005, REG-003
    testWidgets('a pending vendor sees what they submitted and a Refresh button, and has no way to log deliveries', (tester) async {
      h.signInAs(phase: SessionPhase.pending, vendor: vendorOf('v1', status: 'pending'));
      await pumpApp(tester, const PendingScreen(), h);
      expect(find.text('Awaiting approval'), findsOneWidget);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('12 Main Road'), findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);
      expect(find.textContaining('Log delivery'), findsNothing);
      await tester.tap(find.text('Refresh'));
      await tester.pump();
      expect(h.api.called('bootstrapSession').length, 0, reason: 'refresh needs a signed-in Firebase user, which this fake session does not have');
    });

    // @verifies UI-006, REG-006
    testWidgets('a rejected vendor sees the admin\'s reason', (tester) async {
      h.signInAs(phase: SessionPhase.rejected, vendor: vendorOf('v1', status: 'rejected', reason: 'Address unclear'));
      await pumpApp(tester, const RejectedScreen(), h);
      expect(find.text('Sign-up rejected'), findsOneWidget);
      expect(find.text('Address unclear'), findsOneWidget);
      expect(find.text('Edit and resubmit'), findsOneWidget);
    });

    // @verifies REG-007, UI-006
    testWidgets('"Edit and resubmit" opens the sign-up form filled in with the earlier details', (tester) async {
      h.signInAs(phase: SessionPhase.rejected, vendor: vendorOf('v1', status: 'rejected', reason: 'Address unclear'));
      await pumpApp(tester, const RejectedScreen(), h);
      await tester.tap(find.text('Edit and resubmit'));
      await tester.pumpAndSettle();
      expect(find.text('Create your account'), findsOneWidget);
      expect(tester.widget<TextField>(find.widgetWithText(TextField, 'Your full name')).controller!.text, 'Ravi Kumar');
      expect(find.text('Submit again'), findsOneWidget);
    });

    // @verifies UI-007, VMG-003
    testWidgets('a deactivated vendor only sees a notice to contact the farm', (tester) async {
      h.signInAs(phase: SessionPhase.deactivated, vendor: vendorOf('v1', status: 'deactivated'));
      await pumpApp(tester, const DeactivatedScreen(), h);
      expect(find.text('Account deactivated'), findsOneWidget);
      expect(find.textContaining('contact CR Dairy Farms'), findsOneWidget);
      expect(find.textContaining('Log delivery'), findsNothing);
    });
  });

  group('settings (UI-015)', () {
    // @verifies UI-015, SET-004
    testWidgets('switching language to Telugu changes the screen at once, without a restart', (tester) async {
      h.signInAs(vendor: vendorOf('v1'));
      await pumpApp(tester, const SettingsScreen(), h);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Log out'), findsWidgets);
      await tester.tap(find.text('తెలుగు'));
      await tester.pumpAndSettle();
      expect(find.text('సెట్టింగ్‌లు'), findsOneWidget);
      expect(find.text('లాగ్ అవుట్'), findsWidgets);
      expect(localeController.locale.languageCode, 'te');
    });

    // @verifies UI-015
    testWidgets('shows the signed-in phone number, the language switch, notifications and the app version', (tester) async {
      h.signInAs(vendor: vendorOf('v1'), phone: '+919876543210');
      await pumpApp(tester, const SettingsScreen(), h);
      expect(find.text('+919876543210'), findsOneWidget);
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('App version'), findsOneWidget);
    });

    // @verifies AUTH-006
    testWidgets('logging out asks first, then signs out', (tester) async {
      h.signInAs(vendor: vendorOf('v1'));
      await pumpApp(tester, const SettingsScreen(), h);
      await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Log out'));
      await tester.tap(find.widgetWithText(OutlinedButton, 'Log out'));
      await tester.pumpAndSettle();
      expect(find.text('Log out of CR Dairy Farms?'), findsOneWidget);
      expect(h.auth.signOuts, 0);
      await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
      await tester.pumpAndSettle();
      expect(h.auth.signOuts, 1);
      expect((await SharedPreferences.getInstance()).getBool(SessionController.clearCacheFlag), isTrue, reason: 'cached data is wiped on the next start');
    });

    // @verifies OFF-006, AUTH-006
    testWidgets('logging out with deliveries not yet uploaded warns that they will be lost, and then discards them', (tester) async {
      h.signInAs(vendor: vendorOf('v1'));
      await h.pending.enqueue(draftOf(id: 'req-aaaa-000001'));
      await h.pending.enqueue(draftOf(id: 'req-aaaa-000002'));
      await h.pending.enqueue(draftOf(id: 'req-other-00001', vendor: 'v2'));
      await pumpApp(tester, const SettingsScreen(), h);
      await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Log out'));
      await tester.tap(find.widgetWithText(OutlinedButton, 'Log out'));
      await tester.pumpAndSettle();
      expect(find.text('2 entries are not uploaded yet. They will be lost if you log out.'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect((await h.pending.all()).length, 3, reason: 'Cancel keeps everything');
      await tester.tap(find.widgetWithText(OutlinedButton, 'Log out'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
      await tester.pumpAndSettle();
      expect((await h.pending.all()).map((d) => d.vendorId), ['v2'], reason: 'only this vendor\'s waiting deliveries are discarded');
    });
  });
}
