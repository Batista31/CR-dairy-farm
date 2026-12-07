// Implements: AUTH-001, AUTH-002, AUTH-006
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/validators.dart';

// @req AUTH-002
enum PhoneAuthFailureKind { wrongCode, expired, tooManyRequests, invalidPhone, network, other }

// @req AUTH-002
class PhoneAuthFailure implements Exception {
  const PhoneAuthFailure(this.kind, [this.detail]);
  final PhoneAuthFailureKind kind;

  /// Technical code and message from Firebase, shown small under an unexpected error so it can be reported.
  final String? detail;

  @override
  String toString() => 'PhoneAuthFailure($kind)';
}

/// The part of Firebase Phone Auth the login screen needs, so the flow can be tested without a phone or network.
// @req AUTH-001
abstract class PhoneAuthGateway {
  /// Sends the SMS code. [onCodeSent] receives the verification id; [onAutoVerified] fires when Android reads the SMS itself.
  Future<void> sendCode({
    required String phoneE164,
    required void Function(String verificationId) onCodeSent,
    required void Function(PhoneAuthFailure failure) onFailed,
    required void Function() onAutoVerified,
  });

  Future<void> confirmCode(String verificationId, String code);

  Future<void> signOut();
}

// @req AUTH-001, AUTH-002
class FirebasePhoneAuthGateway implements PhoneAuthGateway {
  FirebasePhoneAuthGateway(this._auth);

  final FirebaseAuth _auth;
  int? _resendToken;

  static PhoneAuthFailure map(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-verification-code':
        return const PhoneAuthFailure(PhoneAuthFailureKind.wrongCode);
      case 'session-expired':
      case 'code-expired':
        return const PhoneAuthFailure(PhoneAuthFailureKind.expired);
      case 'too-many-requests':
        return const PhoneAuthFailure(PhoneAuthFailureKind.tooManyRequests);
      case 'invalid-phone-number':
        return const PhoneAuthFailure(PhoneAuthFailureKind.invalidPhone);
      case 'network-request-failed':
        return const PhoneAuthFailure(PhoneAuthFailureKind.network);
      default:
        return PhoneAuthFailure(PhoneAuthFailureKind.other, '${e.code}: ${e.message}');
    }
  }

  @override
  Future<void> sendCode({
    required String phoneE164,
    required void Function(String verificationId) onCodeSent,
    required void Function(PhoneAuthFailure failure) onFailed,
    required void Function() onAutoVerified,
  }) {
    return _auth.verifyPhoneNumber(
      phoneNumber: phoneE164,
      timeout: const Duration(seconds: 60),
      forceResendingToken: _resendToken,
      verificationCompleted: (credential) async {
        try {
          await _auth.signInWithCredential(credential);
          onAutoVerified();
        } on FirebaseAuthException catch (e) {
          onFailed(map(e));
        }
      },
      verificationFailed: (e) => onFailed(map(e)),
      codeSent: (id, token) {
        _resendToken = token;
        onCodeSent(id);
      },
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  @override
  Future<void> confirmCode(String verificationId, String code) async {
    try {
      await _auth.signInWithCredential(PhoneAuthProvider.credential(verificationId: verificationId, smsCode: code));
    } on FirebaseAuthException catch (e) {
      throw map(e);
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();
}

// @req AUTH-001
enum LoginStep { phone, sending, code, verifying }

/// State machine of the login screen: enter number -> send code -> enter code -> signed in.
// @req AUTH-001, AUTH-002
class LoginController extends ChangeNotifier {
  LoginController(this._gateway, {DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  static const Duration resendDelay = Duration(seconds: 30);

  final PhoneAuthGateway _gateway;
  final DateTime Function() _now;

  LoginStep step = LoginStep.phone;
  String digits = '';
  String? verificationId;
  DateTime? resendAvailableAt;

  /// Translation key of the error to show, or null.
  String? errorKey;

  /// Firebase's own code and message for an unexpected failure (shown small for reporting).
  String? errorDetail;

  /// Incremented whenever the code field must be emptied (wrong code).
  int clearCodeTick = 0;

  bool get canSend => step == LoginStep.phone && Validators.isTenDigitPhone(digits);

  String get phoneE164 => '+91$digits';

  void setDigits(String value) {
    digits = value.replaceAll(RegExp(r'\D'), '');
    errorKey = null;
    notifyListeners();
  }

  /// Seconds until "Resend" is allowed; 0 when it is.
  int resendSecondsLeft() {
    final at = resendAvailableAt;
    if (at == null) return 0;
    final left = (at.difference(_now()).inMilliseconds / 1000).ceil();
    return left > 0 ? (left > resendDelay.inSeconds ? resendDelay.inSeconds : left) : 0;
  }

  bool get canResend => step == LoginStep.code && resendSecondsLeft() == 0;

  Future<void> sendCode() async {
    if (!(canSend || canResend)) return;
    step = LoginStep.sending;
    errorKey = null;
    errorDetail = null;
    notifyListeners();
    await _gateway.sendCode(
      phoneE164: phoneE164,
      onCodeSent: (id) {
        verificationId = id;
        step = LoginStep.code;
        resendAvailableAt = _now().add(resendDelay);
        notifyListeners();
      },
      onFailed: (failure) {
        step = verificationId == null ? LoginStep.phone : LoginStep.code;
        errorKey = _errorFor(failure.kind);
        errorDetail = failure.detail;
        notifyListeners();
      },
      onAutoVerified: () {
        step = LoginStep.phone;
        notifyListeners();
      },
    );
  }

  Future<void> confirm(String code) async {
    if (step != LoginStep.code || verificationId == null || code.length != 6) return;
    step = LoginStep.verifying;
    errorKey = null;
    notifyListeners();
    try {
      await _gateway.confirmCode(verificationId!, code);
      step = LoginStep.phone;
    } on PhoneAuthFailure catch (f) {
      step = LoginStep.code;
      errorKey = _errorFor(f.kind);
      if (f.kind == PhoneAuthFailureKind.wrongCode) clearCodeTick++;
    }
    notifyListeners();
  }

  void changeNumber() {
    step = LoginStep.phone;
    verificationId = null;
    resendAvailableAt = null;
    errorKey = null;
    notifyListeners();
  }

  static String _errorFor(PhoneAuthFailureKind kind) => switch (kind) {
        PhoneAuthFailureKind.wrongCode => 'auth.otp.wrong',
        PhoneAuthFailureKind.expired => 'auth.otp.expired',
        PhoneAuthFailureKind.tooManyRequests => 'auth.otp.tooMany',
        PhoneAuthFailureKind.invalidPhone => 'auth.phone.invalid',
        PhoneAuthFailureKind.network => 'auth.error.network',
        PhoneAuthFailureKind.other => 'state.error',
      };
}
