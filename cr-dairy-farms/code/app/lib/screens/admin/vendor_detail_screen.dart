// Implements: UI-022, ADB-003, ADB-006, REG-005, REG-006, REG-007, VMG-002, VMG-003, VMG-004
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/liters.dart';
import '../../core/strings.dart';
import '../../core/tables.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import '../../core/chart_data.dart';
import '../../core/charts.dart';
import '../common/entry_detail_screen.dart';
import 'audit_screen.dart';
import 'daily_screen.dart';
import 'edit_vendor_screen.dart';
import '../../core/money.dart';
import 'log_on_behalf_screen.dart';
import 'rate_section.dart';

/// UI-022: profile, status and its history (including earlier rejection reasons, REG-007), a day-by-day grid of the vendor's liters
/// for any month (ADB-003, ADB-006) and the admin's actions on one vendor.
/// Later checklist items add the rate, log-on-behalf and chart sections here.
// @req UI-022, ADB-003, ADB-006, REG-007
class VendorDetailScreen extends StatefulWidget {
  const VendorDetailScreen({super.key, required this.vendorId, this.initialMonth});

  final String vendorId;
  final String? initialMonth;

  @override
  State<VendorDetailScreen> createState() => _VendorDetailScreenState();
}

// @req UI-022, ADB-003, ADB-006, REG-007
class _VendorDetailScreenState extends State<VendorDetailScreen> {
  late String _month = widget.initialMonth ?? Ist.monthKey(Ist.now());
  String? _flag;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Vendor?>(
      stream: svc.vendors.watch(widget.vendorId),
      builder: (context, snap) {
        final vendor = snap.data;
        return Scaffold(
          appBar: AppBar(title: Text(vendor?.name ?? context.tr('vendor.title'))),
          body: snap.hasError
              ? ErrorView(message: errorText(context, snap.error!))
              : vendor == null
                  ? const LoadingView()
                  : ListView(padding: const EdgeInsets.only(bottom: 24), children: _sections(context, vendor)),
        );
      },
    );
  }

  List<Widget> _sections(BuildContext context, Vendor v) {
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Row(children: [
          Expanded(child: Text(v.shopName, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
          StatusChip(v.status),
        ]),
      ),
      SectionTitle(context.tr('vendor.profile')),
      Card(
        child: Column(children: [
          _row(context, 'field.name', v.name),
          _row(context, 'field.shop', v.shopName),
          _row(context, 'field.address', v.address),
          _row(context, 'field.area', v.area),
          _row(context, 'field.phone', v.phone),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: BigButton(label: context.tr('vendor.edit'), icon: Icons.edit, outlined: true, onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditVendorScreen(vendor: v))))),
      if (v.status == 'pending') ..._pendingActions(context, v),
      if (v.status == 'active')
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: BigButton(label: context.tr('vendor.deactivate'), icon: Icons.block, outlined: true, onPressed: () => _deactivate(context, v))),
      if (v.status == 'deactivated')
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: BigButton(label: context.tr('vendor.reactivate'), icon: Icons.restart_alt, onPressed: () => _reactivate(context, v))),
      if (v.status == 'active' || v.status == 'deactivated')
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: BigButton(label: context.tr('behalf.title'), icon: Icons.add_task, outlined: true, onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LogOnBehalfScreen(vendor: v))))),
      RateSection(vendor: v),
      ..._monthGrid(context, v),
      SectionTitle(context.tr('vendor.history')),
      Card(
        child: Column(children: [
          for (final h in v.statusHistory.reversed)
            ListTile(
              dense: true,
              leading: const Icon(Icons.circle, size: 10),
              title: Text(context.tr('status.${h.status}')),
              subtitle: Text([if (h.at != null) context.strings.dateTime(h.at!), if (h.reason != null && h.reason!.isNotEmpty) h.reason!].join('\n')),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: BigButton(label: context.tr('audit.title'), icon: Icons.history, outlined: true, onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AuditScreen(vendorId: v.uid)))),
      ),
    ];
  }

  /// A day-by-day grid of this vendor's liters per slot for the chosen month; tapping a cell opens the entry (ADB-003).
  List<Widget> _monthGrid(BuildContext context, Vendor v) {
    return [
      SectionTitle(context.tr('vendor.entries')),
      MonthSwitcher(month: _month, onChanged: (m) => setState(() => _month = m)),
      SizedBox(
        height: 52,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
          for (final f in [null, ...kEntryFlags])
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: ChoiceChip(label: Text(f == null ? context.tr('vendors.all') : context.tr('flag.$f')), selected: _flag == f, onSelected: (_) => setState(() => _flag = f)),
            ),
        ]),
      ),
      StreamBuilder<List<Entry>>(
        stream: svc.entries.watchVendorMonth(v.uid, _month),
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(message: errorText(context, snap.error!));
          if (!snap.hasData) return const LoadingView();
          final entries = filterByFlag(snap.data!, _flag);
          final rows = buildDayRows(_month, entries, today: Ist.today()).where((r) => !r.isEmpty || _flag == null).toList();
          final total = Liters.sum(entries.where((e) => e.counts).map((e) => e.liters));
          return Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: StreamBuilder<MonthlyTotals>(
                stream: svc.totals.watchVendorMonth(v.uid, _month),
                builder: (context, totalsSnap) {
                  final t = totalsSnap.data;
                  final money = <String>[
                    if (t != null && t.showAmount) Money.format(t.amount!),
                    if (t != null && t.partlyPriced) context.tr('monthly.rateMissing'),
                  ];
                  return StatTile(label: '${context.tr('home.monthTotal')} · ${context.strings.month(_month)}', value: context.strings.liters(total), sub: money.isEmpty ? null : money.join('  ·  '));
                },
              ),
            ),
            const SizedBox(height: 8),
            LitersBarChart(bars: dailyBars(_month, entries, today: Ist.today()), height: 180, labelEvery: 5),
            Card(
              child: Column(children: [
                _gridHeader(context),
                for (final r in rows) _gridRow(context, r),
              ]),
            ),
          ]);
        },
      ),
    ];
  }

  Widget _gridHeader(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(children: [
        SizedBox(width: 44, child: Text(context.tr('vendor.day'), style: style)),
        for (final s in Slot.values) Expanded(child: Text(context.tr('slot.${s.name}'), style: style, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis)),
        SizedBox(width: 56, child: Text(context.tr('daily.total'), style: style, textAlign: TextAlign.end, maxLines: 1)),
      ]),
    );
  }

  Widget _gridRow(BuildContext context, DayRow r) {
    Widget cell(Slot s) {
      final e = r.bySlot[s];
      return Expanded(
        child: InkWell(
          onTap: e == null ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EntryDetailScreen(entryId: e.id))),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(e == null ? '—' : e.liters.toStringAsFixed(1), textAlign: TextAlign.center, style: TextStyle(fontWeight: e == null ? FontWeight.w400 : FontWeight.w700, color: e != null && e.edited ? Colors.orange.shade800 : null)),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        SizedBox(width: 44, child: Text(r.date.substring(8))),
        for (final s in Slot.values) cell(s),
        SizedBox(width: 56, child: Text(r.bySlot.isEmpty ? '—' : r.total.toStringAsFixed(1), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800))),
      ]),
    );
  }

  List<Widget> _pendingActions(BuildContext context, Vendor v) => [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => _reject(context, v), child: Text(context.tr('approvals.reject')))),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(onPressed: () => runAction(context, () => svc.api.reviewVendor(vendorId: v.uid, action: 'approve'), successMessage: context.tr('approvals.approved', {'name': v.name})), child: Text(context.tr('approvals.approve')))),
          ]),
        ),
      ];

  Widget _row(BuildContext context, String labelKey, String value) => ListTile(
        dense: true,
        title: Text(context.tr(labelKey), style: Theme.of(context).textTheme.bodySmall),
        subtitle: Text(value.isEmpty ? context.tr('common.noValue') : value, style: Theme.of(context).textTheme.bodyLarge),
      );

  Future<void> _reject(BuildContext context, Vendor v) async {
    final reason = await showReasonDialog(context, title: context.tr('approvals.rejectTitle'), confirmLabel: context.tr('approvals.reject'), hint: context.tr('approvals.rejectHint'));
    if (reason == null || !context.mounted) return;
    await runAction(context, () => svc.api.reviewVendor(vendorId: v.uid, action: 'reject', reason: reason), successMessage: context.tr('approvals.rejected', {'name': v.name}));
  }

  /// Deactivation asks for confirmation and takes an optional reason (VMG-003).
  Future<void> _deactivate(BuildContext context, Vendor v) async {
    final reason = await showReasonDialog(
      context,
      title: context.tr('vendor.deactivateTitle', {'name': v.name}),
      confirmLabel: context.tr('vendor.deactivate'),
      required: false,
      hint: context.tr('vendor.deactivateHint'),
    );
    if (reason == null || !context.mounted) return;
    await runAction(context, () => svc.api.reviewVendor(vendorId: v.uid, action: 'deactivate', reason: reason.isEmpty ? null : reason), successMessage: context.tr('vendor.deactivated', {'name': v.name}));
  }

  Future<void> _reactivate(BuildContext context, Vendor v) async {
    await runAction(context, () => svc.api.reviewVendor(vendorId: v.uid, action: 'reactivate'), successMessage: context.tr('vendor.reactivated', {'name': v.name}));
  }
}
