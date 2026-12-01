// Implements: UI-029, SET-001, SET-002, SET-005
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/missed_slots.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';

/// UI-029: the admin's own settings, shown on the Settings screen: morning and evening reminder times, the missed-deliveries
/// cutoff (all IST) and one switch for all vendor reminders. Saved changes are written to the audit log (SET-001, SET-002, SET-005).
// @req UI-029, SET-001, SET-002, SET-005
class AdminSettingsSection extends StatefulWidget {
  const AdminSettingsSection({super.key});

  @override
  State<AdminSettingsSection> createState() => _AdminSettingsSectionState();
}

// @req UI-029, SET-001, SET-002
class _AdminSettingsSectionState extends State<AdminSettingsSection> {
  AppSettings? _loaded;
  late String _morning;
  late String _evening;
  late String _cutoff;
  late bool _enabled;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    svc.settings.watch().first.then((s) {
      if (!mounted) return;
      setState(() {
        _loaded = s;
        _morning = s.morningReminder;
        _evening = s.eveningReminder;
        _cutoff = s.missedCutoff;
        _enabled = s.remindersEnabled;
      });
    });
  }

  Future<String?> _pick(String current) async {
    final m = SettingsRules.minutes(current) ?? 0;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60), builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!));
    if (t == null) return null;
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  bool get _valid => SettingsRules.isValidOrder(_morning, _evening, _cutoff);

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await runAction(
      context,
      () => svc.api.updateSettings(morningReminder: _morning, eveningReminder: _evening, missedCutoff: _cutoff, remindersEnabled: _enabled),
      successMessage: context.tr('settings.saved'),
    );
    if (mounted) setState(() => _busy = false);
    if (!ok) return;
  }

  @override
  Widget build(BuildContext context) {
    if (_loaded == null) return const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
    Widget timeTile(String labelKey, String value, ValueChanged<String> onChanged) => ListTile(
          leading: const Icon(Icons.schedule),
          title: Text(context.tr(labelKey)),
          trailing: Text('$value IST', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          onTap: () async {
            final picked = await _pick(value);
            if (picked != null) setState(() => onChanged(picked));
          },
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionTitle(context.tr('settings.admin.title')),
      SwitchListTile(title: Text(context.tr('settings.remindersEnabled')), value: _enabled, onChanged: (v) => setState(() => _enabled = v)),
      timeTile('settings.morningReminder', _morning, (v) => _morning = v),
      timeTile('settings.eveningReminder', _evening, (v) => _evening = v),
      timeTile('settings.missedCutoff', _cutoff, (v) => _cutoff = v),
      if (!_valid) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(context.tr('settings.error.order'), style: TextStyle(color: Theme.of(context).colorScheme.error))),
      Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: BigButton(label: context.tr('action.save'), busy: _busy, onPressed: _valid ? _save : null)),
    ]);
  }
}
