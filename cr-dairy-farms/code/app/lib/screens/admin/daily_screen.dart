// Implements: UI-025, ADB-004, ADB-006
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/liters.dart';
import '../../core/strings.dart';
import '../../core/tables.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import '../common/entry_detail_screen.dart';

/// Flags the admin can filter entries by (ADB-006).
// @req ADB-006
const List<String> kEntryFlags = ['edited', 'admin_entered', 'gps_unavailable', 'time_mismatch', 'late_sync', 'sync_conflict'];

/// UI-025: pick a date (default today) and see every vendor's Morning, Evening and extra liters with the day total; vendors
/// without entries show "—". Filter by flag (ADB-004, ADB-006).
// @req UI-025, ADB-004, ADB-006
class DailyScreen extends StatefulWidget {
  const DailyScreen({super.key});

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

// @req UI-025, ADB-004, ADB-006
class _DailyScreenState extends State<DailyScreen> {
  late String _date = Ist.today();
  String? _flag;

  Future<void> _pickDate() async {
    final parts = _date.split('-').map(int.parse).toList();
    final picked = await showDatePicker(context: context, initialDate: DateTime(parts[0], parts[1], parts[2]), firstDate: DateTime(2020), lastDate: DateTime.now().add(const Duration(days: 1)));
    if (picked != null) {
      setState(() => _date = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.daily'))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(children: [
            IconButton(iconSize: 32, icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => _date = Ist.addDays(_date, -1))),
            Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.calendar_today), label: Text(context.strings.date(_date)), onPressed: _pickDate)),
            IconButton(iconSize: 32, icon: const Icon(Icons.chevron_right), onPressed: _date.compareTo(Ist.today()) >= 0 ? null : () => setState(() => _date = Ist.addDays(_date, 1))),
          ]),
        ),
        SizedBox(
          height: 56,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final f in [null, ...kEntryFlags])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: ChoiceChip(label: Text(f == null ? context.tr('vendors.all') : context.tr('flag.$f')), selected: _flag == f, onSelected: (_) => setState(() => _flag = f)),
              ),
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
                final rows = buildDailyRows(vendorsSnap.data!, entriesSnap.data!, flag: _flag);
                final dayTotal = Liters.sum(rows.map((r) => r.total));
                return Column(children: [
                  Material(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: ListTile(title: Text(context.tr('daily.total'), style: const TextStyle(fontWeight: FontWeight.w700)), trailing: Text(context.strings.liters(dayTotal), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
                  ),
                  Expanded(
                    child: rows.isEmpty
                        ? const EmptyView()
                        : ListView.separated(itemCount: rows.length, separatorBuilder: (_, __) => const Divider(height: 1), itemBuilder: (context, i) => _vendorRow(context, rows[i])),
                  ),
                ]);
              },
            ),
          ),
        ),
      ]),
    );
  }

  Widget _vendorRow(BuildContext context, DailyRow r) {
    Widget cell(Slot slot) {
      final e = r.bySlot[slot];
      return Expanded(
        child: InkWell(
          onTap: e == null ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EntryDetailScreen(entryId: e.id))),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(children: [
              Text(context.tr('slot.${slot.name}'), style: Theme.of(context).textTheme.bodySmall),
              Text(e == null ? context.tr('common.noValue') : context.strings.liters(e.liters), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(r.vendor.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          Text(r.bySlot.isEmpty ? context.tr('common.noValue') : context.strings.liters(r.total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ]),
        Row(children: [for (final s in Slot.values) cell(s)]),
        if (r.flags.isNotEmpty) Wrap(spacing: 4, children: [for (final f in r.flags) FlagChip(f)]),
      ]),
    );
  }
}
