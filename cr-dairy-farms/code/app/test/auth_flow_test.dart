// Verifies: AUTH-001, AUTH-002, REG-001, REG-006, VMG-002
import 'dart:convert';
import 'dart:io';

import 'package:cr_dairy_farms/auth/phone_auth.dart';
import 'package:cr_dairy_farms/core/validators.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeGateway implements PhoneAuthGateway {
  PhoneAuthFailure? failNextSend;
  PhoneAuthFailure? failConfirm;
  int sends = 0;
  String? confirmedWith;

  @override
  Future<void> sendCode({
    required String phoneE164,
    required void Function(String) onCodeSent,
    required void Function(PhoneAuthFailure) onFailed,
    required void Function() onAutoVerified,
  }) async {
    sends++;
    if (failNextSend != null) {
      onFailed(failNextSend!);
      return;
    }
    onCodeSent('verification-$sends');
  }

  @override
  Future<void> confirmCode(String verificationId, String code) async {
    if (failConfirm != null) throw failConfirm!;
    confirmedWith = '$verificationId:$code';
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  late _FakeGateway gateway;
  late DateTime now;
  late LoginController c;

  setUp(() {
    gateway = _FakeGateway();
    now = DateTime.utc(2026, 12, 2, 10);
    c = LoginController(gateway, clock: () => now);
  });

  // @verifies AUTH-001
  test('Send OTP stays disabled until exactly 10 digits are entered', () {
    c.setDigits('98765');
    expect(c.canSend, isFalse);
    c.setDigits('98765 43210');
    expect(c.digits, '9876543210');
    expect(c.canSend, isTrue);
    c.setDigits('98765432101');
    expect(c.canSend, isFalse);
  });

  // @verifies AUTH-001
  test('a correct 6-digit code signs the user in', () async {
    c.setDigits('9876543210');
    await c.sendCode();
    expect(c.step, LoginStep.code);
    await c.confirm('123456');
    expect(gateway.confirmedWith, 'verification-1:123456');
    expect(c.errorKey, isNull);
  });

  // @verifies AUTH-001
  test('a code of the wrong length is never sent', () async {
    c.setDigits('9876543210');
    await c.sendCode();
    await c.confirm('12345');
    expect(gateway.confirmedWith, isNull);
  });

  // @verifies AUTH-002
  test('a wrong code shows the error and empties the code field', () async {
    c.setDigits('9876543210');
    await c.sendCode();
    gateway.failConfirm = const PhoneAuthFailure(PhoneAuthFailureKind.wrongCode);
    await c.confirm('000000');
    expect(c.errorKey, 'auth.otp.wrong');
    expect(c.clearCodeTick, 1);
    expect(c.step, LoginStep.code);
  });

  // @verifies AUTH-002
  test('expired code and rate limiting show their own messages', () async {
    c.setDigits('9876543210');
    await c.sendCode();
    gateway.failConfirm = const PhoneAuthFailure(PhoneAuthFailureKind.expired);
    await c.confirm('111111');
    expect(c.errorKey, 'auth.otp.expired');
    gateway.failConfirm = null;
    now = now.add(const Duration(seconds: 31));
    gateway.failNextSend = const PhoneAuthFailure(PhoneAuthFailureKind.tooManyRequests);
    await c.sendCode();
    expect(c.errorKey, 'auth.otp.tooMany');
  });

  // @verifies AUTH-002
  test('Resend is locked for 30 seconds with a countdown, then allowed', () async {
    c.setDigits('9876543210');
    await c.sendCode();
    expect(c.resendSecondsLeft(), 30);
    expect(c.canResend, isFalse);
    now = now.add(const Duration(seconds: 12));
    expect(c.resendSecondsLeft(), 18);
    now = now.add(const Duration(seconds: 18));
    expect(c.resendSecondsLeft(), 0);
    expect(c.canResend, isTrue);
    await c.sendCode();
    expect(gateway.sends, 2);
    expect(c.resendSecondsLeft(), 30);
  });

  // @verifies AUTH-001
  test('Change number returns to the phone step', () async {
    c.setDigits('9876543210');
    await c.sendCode();
    c.changeNumber();
    expect(c.step, LoginStep.phone);
    expect(c.verificationId, isNull);
  });

  // @verifies REG-001
  test('sign-up validation follows the shared vectors', () {
    final cases = (jsonDecode(File('../contract/vectors/signup.json').readAsStringSync()) as Map<String, dynamic>)['cases'] as List;
    for (final v in cases) {
      final input = Map<String, dynamic>.from(v['input'] as Map);
      final errors = Validators.signup(
        name: input['name'] as String? ?? '',
        shopName: input['shopName'] as String? ?? '',
        address: input['address'] as String? ?? '',
        area: input['area'] as String? ?? '',
        language: input['language'] as String?,
      );
      expect(errors, Map<String, String>.from(v['errors'] as Map), reason: jsonEncode(input));
    }
  });

  // @verifies REG-006
  test('a reason needs 5 to 200 characters', () {
    expect(Validators.reason('abcd'), 'length');
    expect(Validators.reason('   '), 'required');
    expect(Validators.reason(null), 'required');
    expect(Validators.reason(' Address unclear '), isNull);
    expect(Validators.reason('x' * 201), 'length');
  });

  // @verifies VMG-002
  test('profile edits use the same rules as sign-up', () {
    expect(Validators.profile(name: 'Ravi', shopName: 'Shop', address: '12 Main Road', area: ''), isEmpty);
    expect(Validators.profile(name: 'R', shopName: 'Shop', address: '12 Main Road', area: ''), {'name': 'length'});
  });
}
