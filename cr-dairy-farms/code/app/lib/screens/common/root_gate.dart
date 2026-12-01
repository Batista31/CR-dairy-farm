// Implements: UI-001, AUTH-003, AUTH-005, AUTH-008, UI-002, I18N-002
import 'package:flutter/material.dart';

import '../../auth/session_controller.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../services.dart';
import '../admin/admin_shell.dart';
import '../vendor/vendor_shell.dart';
import 'language_picker_screen.dart';
import 'login_screen.dart';
import 'signup_screen.dart';
import 'splash_screen.dart';
import 'status_screens.dart';

/// Decides which screen a person sees: language picker, login, sign-up, a waiting/rejected/deactivated notice, or their home (AUTH-003).
// @req AUTH-003, AUTH-005, AUTH-008, UI-001, UI-002
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([svc.session, localeController]),
      builder: (context, _) {
        final s = svc.session;
        switch (s.phase) {
          case SessionPhase.starting:
            return s.resolveFailed
                ? Scaffold(body: ErrorView(message: context.tr('auth.error.network'), onRetry: s.refresh))
                : const SplashScreen();
          case SessionPhase.signedOut:
            return localeController.hasChosen ? const LoginScreen() : const LanguagePickerScreen();
          case SessionPhase.needsSignup:
            return const SignupScreen();
          case SessionPhase.pending:
            return const PendingScreen();
          case SessionPhase.rejected:
            return const RejectedScreen();
          case SessionPhase.deactivated:
            return const DeactivatedScreen();
          case SessionPhase.active:
            return const VendorShell();
          case SessionPhase.admin:
            return const AdminShell();
        }
      },
    );
  }
}
