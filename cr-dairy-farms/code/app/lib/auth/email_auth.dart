// Implements: AUTH-009
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

// @req AUTH-009
enum EmailAuthFailureKind { wrongCredentials, tooManyRequests, network, other }

// @req AUTH-009
class EmailAuthFailure implements Exception {
  const EmailAuthFailure(this.kind);
  final EmailAuthFailureKind kind;

  @override
  String toString() => 'EmailAuthFailure($kind)';
}

/// The part of Firebase e-mail sign-in the admin form needs, so the flow can be tested without a network.
// @req AUTH-009
abstract class EmailAuthGateway {
  /// Signs in; throws [EmailAuthFailure] when it cannot.
  Future<void> signIn(String email, String password);
}

// @req AUTH-009
class FirebaseEmailAuthGateway implements EmailAuthGateway {
  FirebaseEmailAuthGateway(this._auth);

  final FirebaseAuth _auth;

  static EmailAuthFailure map(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
      case 'user-disabled':
        return const EmailAuthFailure(EmailAuthFailureKind.wrongCredentials);
      case 'too-many-requests':
        return const EmailAuthFailure(EmailAuthFailureKind.tooManyRequests);
      case 'network-request-failed':
        return const EmailAuthFailure(EmailAuthFailureKind.network);
      default:
        return const EmailAuthFailure(EmailAuthFailureKind.other);
    }
  }

  @override
  Future<void> signIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    } on FirebaseAuthException catch (e) {
      throw map(e);
    }
  }
}

/// State of the admin e-mail form (AUTH-009): both fields filled, then sign in; each failure has its own message.
// @req AUTH-009
class EmailLoginController extends ChangeNotifier {
  EmailLoginController(this._gateway);

  final EmailAuthGateway _gateway;

  String email = '';
  String password = '';
  bool busy = false;

  /// Translation key of the error to show, or null.
  String? errorKey;

  static final RegExp _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool get emailValid => _emailShape.hasMatch(email.trim());

  bool get canSubmit => !busy && emailValid && password.isNotEmpty;

  void setEmail(String value) {
    email = value;
    errorKey = null;
    notifyListeners();
  }

  void setPassword(String value) {
    password = value;
    errorKey = null;
    notifyListeners();
  }

  /// Returns true when Firebase accepted the sign-in; the session then resolves the role by itself.
  Future<bool> submit() async {
    if (!canSubmit) return false;
    busy = true;
    errorKey = null;
    notifyListeners();
    try {
      await _gateway.signIn(email, password);
      return true;
    } on EmailAuthFailure catch (f) {
      errorKey = switch (f.kind) {
        EmailAuthFailureKind.wrongCredentials => 'adminLogin.wrong',
        EmailAuthFailureKind.tooManyRequests => 'auth.otp.tooMany',
        EmailAuthFailureKind.network => 'auth.error.network',
        EmailAuthFailureKind.other => 'adminLogin.wrong',
      };
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
