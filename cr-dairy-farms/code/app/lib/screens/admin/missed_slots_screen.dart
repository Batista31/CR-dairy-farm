// Implements: UI-026, ADB-005, VMG-005
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/missed_slots.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import 'log_on_behalf_screen.dart';

/// UI-026: active vendors who did not log their Morning or Evening delivery on a day (default: today; yesterday and any date are
/// one tap away). A slot logged later, for example by the admin, disappears from the list (ADB-005).
// @req UI-026, ADB-005, VMG-005
class MissedSlotsScreen extends StatefulWidget {
  const MissedSlotsScreen({super.key, this.initialDate});

  final String? initialDate;

  @override
  State<MissedSlotsScreen> createState() => _MissedSlotsScreenState();
}

// @req UI-026, ADB-005
class _MissedSlotsScreenState extends State<MissedSlotsScreen> {
  late String _date = widget.initialDate ?? Ist.today();

  Future<void> _pick() async {
    final p = _date.split('-').map(int.parse).toList();
    final picked = await showDatePicker(context: context, initialDate: DateTime(p[0], p[1], p[2]), firstDate: DateTime(2020), lastDate: DateTime.now().add(const Duration(days: 1)));
    if (picked != null) setState(() => _date = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
  }

  @override
  Widget build(BuildContext context) {
    final today = Ist.today();
    final yesterday = Ist.addDays(today, -1);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('missed.title'))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(spacing: 8, children: [
            ChoiceChip(label: Text(context.tr('missed.today')), selected: _date == today, onSelected: (_) => setState(() => _date = today)),
            ChoiceChip(label: Text(context.tr('missed.yesterday')), selected: _date == yesterday, onSelected: (_) => setState(() => _date = yesterday)),
            ActionChip(avatar: const Icon(Icons.calendar_today, size: 18), label: Text(context.strings.date(_date)), onPressed: _pick),
          ]),
        ),
        Expanded(
          child: StreamBuilder<List<Vendor>>(
            stream: svc.vendors.watchAll(),
            builder: (context, vendorsSnap) => StreamBuilder<List<Entry>>(
              stream: svc.entries.watchDay(_date),
              builder: (context, entriesSnap) {
                if (vendorsSnap.hasError || entriesSnap.hasError) return ErrorView(message: errorText(context, (vendorsSnap.error ?? entriesSnap.error)!));
                if (!vendorsSnap.hasData || !entriesSnap.hasData) return const LoadingView();
                final missed = missedSlots(_date, vendorsSnap.data!, entriesSnap.data!);
                if (missed.isEmpty) return EmptyView(message: context.tr('missed.empty'));
                final byVendor = <String, List<MissedSlot>>{};
                for (final m in missed) {
                  (byVendor[m.vendor.uid] ??= []).add(m);
                }
                final groups = byVendor.values.toList()..sort((a, b) => a.first.vendor.name.toLowerCase().compareTo(b.first.vendor.name.toLowerCase()));
                return ListView.separated(
                  itemCount: groups.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final g = groups[i];
                    final v = g.first.vendor;
                    return ListTile(
                      title: Text(v.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${v.shopName}\n${g.map((m) => context.tr('slot.${m.slot.name}')).join(', ')}'),
                      isThreeLine: true,
                      trailing: TextButton(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LogOnBehalfScreen(vendor: v, initialDate: _date, initialSlot: g.first.slot))),
                        child: Text(context.tr('missed.logFor')),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}
