// Implements: UI-012, VDB-002, VDB-003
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
import 'amount_line.dart';

/// UI-012: any month since the vendor joined, day by day, with the month total at the top (VDB-002).
// @req UI-012, VDB-002, VDB-003
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

// @req UI-012, VDB-002, VDB-003
class _HistoryScreenState extends State<HistoryScreen> {
  late String _month = Ist.monthKey(Ist.now());

  String get _uid => svc.session.uid!;

  String? get _firstMonth {
    final joined = svc.session.vendor?.createdAt;
    return joined == null ? null : Ist.monthKey(joined);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.history'))),
      body: Column(children: [
        MonthSwitcher(month: _month, minMonth: _firstMonth, onChanged: (m) => setState(() => _month = m)),
        Expanded(
          child: StreamBuilder<List<Entry>>(
            stream: svc.entries.watchVendorMonth(_uid, _month),
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(message: errorText(context, snap.error!));
              if (!snap.hasData) return const LoadingView();
              final rows = buildDayRows(_month, snap.data!, today: Ist.today());
              final total = Liters.sum(snap.data!.where((e) => e.counts).map((e) => e.liters));
              return ListView(children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: StatTile(label: '${context.tr('home.monthTotal')} · ${context.strings.month(_month)}', value: context.strings.liters(total))),
                StreamBuilder<MonthlyTotals>(stream: svc.totals.watchVendorMonth(_uid, _month), builder: (context, snap) => AmountLine(totals: snap.data, vendorId: _uid)),
                const SizedBox(height: 8),
                for (final row in rows) _day(context, row),
              ]);
            },
          ),
        ),
      ]),
    );
  }

  Widget _day(BuildContext context, DayRow row) {
    if (row.isEmpty) {
      return ListTile(dense: true, title: Text(context.strings.date(row.date)), trailing: Text(context.tr('common.noValue')));
    }
    final entries = [...row.bySlot.values, ...row.voided]..sort((a, b) => a.slot.index.compareTo(b.slot.index));
    return Card(
      child: Column(children: [
        ListTile(
          title: Text(context.strings.date(row.date), style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: Text(context.strings.liters(row.total), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ),
        for (final e in entries)
          ListTile(
            dense: true,
            title: Text(context.tr('slot.${e.slot.name}'), style: TextStyle(decoration: e.voided ? TextDecoration.lineThrough : null)),
            subtitle: Wrap(spacing: 4, children: [if (e.voided) const FlagChip('voided'), if (e.edited) const FlagChip('edited'), if (e.adminEntered) const FlagChip('admin_entered')]),
            trailing: Text(context.strings.liters(e.liters), style: TextStyle(decoration: e.voided ? TextDecoration.lineThrough : null)),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EntryDetailScreen(entryId: e.id))),
          ),
      ]),
    );
  }
}
