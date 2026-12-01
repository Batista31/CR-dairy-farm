// Implements: ADB-002, ADB-007, PRC-003
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/strings.dart';
import '../../core/tables.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import 'vendor_detail_screen.dart';

/// ADB-002: every vendor's total for a month with days logged, entries, last entry time and open flags, sortable by name or liters,
/// with a grand total. Money appears only where every entry has a rate (ADB-007, PRC-003).
// @req ADB-002, ADB-007, PRC-003
class MonthlyTableScreen extends StatefulWidget {
  const MonthlyTableScreen({super.key});

  @override
  State<MonthlyTableScreen> createState() => _MonthlyTableScreenState();
}

// @req ADB-002, ADB-007
class _MonthlyTableScreenState extends State<MonthlyTableScreen> {
  late String _month = Ist.monthKey(Ist.now());
  bool _byLiters = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('monthly.title')),
        actions: [
          IconButton(
            tooltip: context.tr(_byLiters ? 'monthly.sortName' : 'monthly.sortLiters'),
            icon: Icon(_byLiters ? Icons.sort_by_alpha : Icons.bar_chart),
            onPressed: () => setState(() => _byLiters = !_byLiters),
          ),
        ],
      ),
      body: Column(children: [
        MonthSwitcher(month: _month, onChanged: (m) => setState(() => _month = m)),
        Expanded(
          child: StreamBuilder<List<Vendor>>(
            stream: svc.vendors.watchAll(),
            builder: (context, vendorsSnap) => StreamBuilder<List<MonthlyTotals>>(
              stream: svc.totals.watchAllVendorsMonth(_month),
              builder: (context, totalsSnap) {
                if (vendorsSnap.hasError || totalsSnap.hasError) return ErrorView(message: errorText(context, (vendorsSnap.error ?? totalsSnap.error)!));
                if (!vendorsSnap.hasData || !totalsSnap.hasData) return const LoadingView();
                final rows = buildMonthRows(vendorsSnap.data!, totalsSnap.data!, _month, byLiters: _byLiters);
                if (rows.isEmpty) return EmptyView(message: context.tr('vendors.empty'));
                return Column(children: [
                  Expanded(
                    child: ListView.separated(
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) => _row(context, rows[i]),
                    ),
                  ),
                  Material(
                    elevation: 4,
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: ListTile(title: Text(context.tr('monthly.grandTotal'), style: const TextStyle(fontWeight: FontWeight.w700)), trailing: Text(context.strings.liters(grandTotal(rows)), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                  ),
                ]);
              },
            ),
          ),
        ),
      ]),
    );
  }

  Widget _row(BuildContext context, MonthRow r) {
    final t = r.totals;
    final last = t.lastEntryAt == null ? context.tr('common.noValue') : context.strings.dateTime(t.lastEntryAt!);
    final details = [
      context.tr('monthly.days', {'days': t.daysLogged}),
      context.tr('monthly.entries', {'count': t.entryCount}),
      context.tr('monthly.last', {'when': last}),
      if (t.openFlags > 0) context.tr('monthly.flags', {'count': t.openFlags}),
    ].join('  ·  ');
    return ListTile(
      title: Text(r.vendor.name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${r.vendor.shopName}\n$details${t.partlyPriced ? '\n${context.tr('monthly.rateMissing')}' : ''}'),
      isThreeLine: true,
      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(context.strings.liters(t.liters), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        if (t.showAmount) Text('₹${t.amount!.toStringAsFixed(2)}'),
      ]),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VendorDetailScreen(vendorId: r.vendor.uid, initialMonth: _month))),
    );
  }
}
