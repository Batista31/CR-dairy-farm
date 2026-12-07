// Implements: UI-003, AUTH-001, AUTH-002, GEN-001, AUTH-009
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../auth/phone_auth.dart';
import 'admin_email_login_screen.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../services.dart';

/// UI-003: phone number, then the 6-digit SMS code. Wrong/expired codes show clear errors; Resend unlocks after 30 seconds.
// @req UI-003, AUTH-001, AUTH-002, GEN-001
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.controller});

  /// Injected by tests.
  final LoginController? controller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

// @req UI-003, AUTH-001, AUTH-002
class _LoginScreenState extends State<LoginScreen> {
  late final LoginController _c = widget.controller ?? LoginController(svc.phone);
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _code = TextEditingController();
  Timer? _ticker;
  int _clearSeen = 0;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _c.step == LoginStep.code) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        if (_c.clearCodeTick != _clearSeen) {
          _clearSeen = _c.clearCodeTick;
          _code.clear();
        }
        final inCodeStep = _c.step == LoginStep.code || _c.step == LoginStep.verifying;
        final busy = _c.step == LoginStep.sending || _c.step == LoginStep.verifying;
        return Scaffold(
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(24), children: [
              const SizedBox(height: 24),
              Icon(Icons.water_drop, size: 56, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 8),
              Text(context.tr('app.name'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 28),
              Text(context.tr('login.title'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(context.tr('login.subtitle')),
              const SizedBox(height: 20),
              if (!inCodeStep) _phoneStep(context, busy) else _codeStep(context, busy),
              if (_c.errorKey != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(context.tr(_c.errorKey!), style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 16)),
                ),
            ]),
          ),
        );
      },
    );
  }

  Widget _phoneStep(BuildContext context, bool busy) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        maxLength: 10,
        enabled: !busy,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontSize: 22, letterSpacing: 1.5),
        decoration: InputDecoration(labelText: context.tr('login.phoneLabel'), prefixText: '+91  ', counterText: ''),
        onChanged: _c.setDigits,
      ),
      const SizedBox(height: 16),
      BigButton(label: context.tr('login.sendOtp'), busy: busy, onPressed: _c.canSend ? _c.sendCode : null),
      const SizedBox(height: 12),
      TextButton(
        onPressed: busy ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminEmailLoginScreen())),
        child: Text(context.tr('login.adminEmail')),
      ),
    ]);
  }

  Widget _codeStep(BuildContext context, bool busy) {
    final seconds = _c.resendSecondsLeft();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(context.tr('login.otpSentTo', {'phone': _c.digits}), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      TextField(
        controller: _code,
        keyboardType: TextInputType.number,
        maxLength: 6,
        autofocus: true,
        enabled: !busy,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 28, letterSpacing: 8),
        decoration: InputDecoration(labelText: context.tr('login.otpLabel'), counterText: ''),
        onChanged: (v) {
          setState(() {});
          if (v.length == 6) _c.confirm(v);
        },
      ),
      const SizedBox(height: 16),
      BigButton(label: context.tr('login.verify'), busy: _c.step == LoginStep.verifying, onPressed: _code.text.length == 6 ? () => _c.confirm(_code.text) : null),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: seconds == 0 && !busy ? _c.sendCode : null,
        child: Text(seconds == 0 ? context.tr('login.resend') : context.tr('login.resendIn', {'seconds': seconds})),
      ),
      TextButton(onPressed: busy ? null : _c.changeNumber, child: Text(context.tr('login.changeNumber'))),
    ]);
  }
}
