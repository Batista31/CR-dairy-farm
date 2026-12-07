// Implements: AUTH-009
import 'package:flutter/material.dart';

import '../../auth/email_auth.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../services.dart';

/// AUTH-009: the backup admin signs in with an e-mail address and password. There is no sign-up here: the farm creates the account.
// @req AUTH-009
class AdminEmailLoginScreen extends StatefulWidget {
  const AdminEmailLoginScreen({super.key, this.controller});

  final EmailLoginController? controller;

  @override
  State<AdminEmailLoginScreen> createState() => _AdminEmailLoginScreenState();
}

// @req AUTH-009
class _AdminEmailLoginScreenState extends State<AdminEmailLoginScreen> {
  late final EmailLoginController _c = widget.controller ?? EmailLoginController(svc.emailAuth);
  bool _hidden = true;

  Future<void> _submit() async {
    final ok = await _c.submit();
    if (ok && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(context.tr('adminLogin.title'))),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(24), children: [
            Text(context.tr('adminLogin.subtitle')),
            const SizedBox(height: 20),
            TextField(
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              enabled: !_c.busy,
              decoration: InputDecoration(labelText: context.tr('adminLogin.email')),
              onChanged: _c.setEmail,
            ),
            const SizedBox(height: 12),
            TextField(
              obscureText: _hidden,
              enableSuggestions: false,
              autocorrect: false,
              enabled: !_c.busy,
              decoration: InputDecoration(
                labelText: context.tr('adminLogin.password'),
                suffixIcon: IconButton(icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => _hidden = !_hidden)),
              ),
              onChanged: _c.setPassword,
              onSubmitted: (_) => _c.canSubmit ? _submit() : null,
            ),
            if (_c.errorKey != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(context.tr(_c.errorKey!), style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 16)),
              ),
            const SizedBox(height: 20),
            BigButton(label: context.tr('adminLogin.signIn'), busy: _c.busy, onPressed: _c.canSubmit ? _submit : null),
          ]),
        ),
      ),
    );
  }
}
