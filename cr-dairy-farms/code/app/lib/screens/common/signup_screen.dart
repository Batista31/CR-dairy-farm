// Implements: UI-004, REG-001, REG-002, REG-007, SEC-008
import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/validators.dart';
import '../../core/widgets.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../services.dart';

/// UI-004: vendor sign-up. The phone number comes from the OTP login and cannot be edited; the privacy consent must be ticked.
/// Also used to correct and resubmit after a rejection ([initial], REG-007).
// @req UI-004, REG-001, REG-002, REG-007, SEC-008
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key, this.initial});

  final Vendor? initial;

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

// @req UI-004, REG-001, REG-002, REG-007, SEC-008
class _SignupScreenState extends State<SignupScreen> {
  late final TextEditingController _name = TextEditingController(text: widget.initial?.name);
  late final TextEditingController _shop = TextEditingController(text: widget.initial?.shopName);
  late final TextEditingController _address = TextEditingController(text: widget.initial?.address);
  late final TextEditingController _area = TextEditingController(text: widget.initial?.area);
  late String _language = localeController.locale.languageCode;
  bool _consent = false;
  bool _attempted = false;
  bool _busy = false;
  Map<String, String> _errors = {};
  String? _serverError;

  static const Map<String, List<int>> _limits = {'name': [2, 60], 'shopName': [2, 80], 'address': [5, 200], 'area': [0, 60]};

  @override
  void dispose() {
    _name.dispose();
    _shop.dispose();
    _address.dispose();
    _area.dispose();
    super.dispose();
  }

  Map<String, String> _validate() => Validators.signup(name: _name.text, shopName: _shop.text, address: _address.text, area: _area.text, language: _language);

  String? _error(String field) {
    final code = _errors[field];
    if (code == null) return null;
    if (code == 'required') return context.tr('validation.required');
    final l = _limits[field] ?? const [0, 0];
    return context.tr('validation.length', {'min': l[0], 'max': l[1]});
  }

  Future<void> _submit() async {
    setState(() {
      _attempted = true;
      _serverError = null;
      _errors = _validate();
    });
    if (_errors.isNotEmpty || !_consent) return;
    setState(() => _busy = true);
    try {
      await svc.api.registerVendor(name: _name.text.trim(), shopName: _shop.text.trim(), address: _address.text.trim(), area: _area.text.trim(), language: _language);
      await localeController.choose(_language);
      await svc.session.refresh();
      if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'already-exists') {
          _serverError = context.tr('signup.alreadyExists');
        } else if (e.isNetwork) {
          _serverError = context.tr('auth.error.network');
        } else {
          _serverError = context.tr('state.error');
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final resubmit = widget.initial != null;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('signup.title'))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(context.tr('signup.intro')),
          const SizedBox(height: 16),
          TextField(
            controller: TextEditingController(text: svc.session.phone),
            enabled: false,
            decoration: InputDecoration(labelText: context.tr('signup.phone')),
          ),
          const SizedBox(height: 12),
          _field(_name, 'signup.name', 'name'),
          _field(_shop, 'signup.shop', 'shopName'),
          _field(_address, 'signup.address', 'address', lines: 3),
          _field(_area, 'signup.area', 'area'),
          const SizedBox(height: 4),
          Text(context.tr('signup.language'), style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: [ButtonSegment(value: 'en', label: Text(context.tr('lang.english'))), ButtonSegment(value: 'te', label: Text(context.tr('lang.telugu')))],
            selected: {_language},
            onSelectionChanged: (s) => setState(() => _language = s.first),
          ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.tr('signup.privacyTitle'), style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(context.tr('signup.privacyBody')),
              ]),
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consent,
            title: Text(context.tr('signup.consent')),
            subtitle: _attempted && !_consent ? Text(context.tr('signup.consentRequired'), style: TextStyle(color: Theme.of(context).colorScheme.error)) : null,
            onChanged: (v) => setState(() => _consent = v ?? false),
          ),
          if (_serverError != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_serverError!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          BigButton(label: context.tr(resubmit ? 'signup.resubmit' : 'signup.submit'), busy: _busy, onPressed: _submit),
          const SizedBox(height: 8),
          TextButton(onPressed: _busy ? null : svc.session.signOut, child: Text(context.tr('settings.logout'))),
        ]),
      ),
    );
  }

  Widget _field(TextEditingController c, String labelKey, String field, {int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        maxLines: lines,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: context.tr(labelKey), errorText: _attempted ? _error(field) : null),
        onChanged: (_) {
          if (_attempted) setState(() => _errors = _validate());
        },
      ),
    );
  }
}
