// Implements: UI-002, I18N-002
import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/widgets.dart';

/// UI-002: shown once on first launch, before login. The choice can be changed later in Settings.
// @req UI-002, I18N-002
class LanguagePickerScreen extends StatefulWidget {
  const LanguagePickerScreen({super.key});

  @override
  State<LanguagePickerScreen> createState() => _LanguagePickerScreenState();
}

// @req UI-002, I18N-002
class _LanguagePickerScreenState extends State<LanguagePickerScreen> {
  String _selected = 'en';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Spacer(),
            Icon(Icons.water_drop, size: 64, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(context.tr('app.name'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 32),
            Text(context.tr('lang.title'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            _option('en', 'English'),
            const SizedBox(height: 12),
            _option('te', 'తెలుగు'),
            const Spacer(),
            BigButton(label: context.tr('lang.continue'), onPressed: () => localeController.choose(_selected)),
          ]),
        ),
      ),
    );
  }

  Widget _option(String code, String label) {
    final selected = _selected == code;
    return Material(
      color: selected ? Theme.of(context).colorScheme.primaryContainer : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? Theme.of(context).colorScheme.primary : Colors.black26, width: 2)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _selected = code),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600))),
            if (selected) const Icon(Icons.check_circle),
          ]),
        ),
      ),
    );
  }
}
