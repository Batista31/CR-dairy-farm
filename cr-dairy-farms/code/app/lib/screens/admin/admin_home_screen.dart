// Implements: UI-020, ADB-001, REG-004
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import 'approvals_screen.dart';
import '../../core/missed_slots.dart';
import 'alerts_screen.dart';
import 'audit_screen.dart';
import 'missed_slots_screen.dart';
import 'edits_review_screen.dart';
import 'farm_charts.dart';
import 'monthly_table_screen.dart';

/// UI-020 / ADB-001: today's farm total, month to date, active vendors, how many of today's Morning and Evening deliveries are
/// logged out of those expected (2 per active vendor), and badges that open the lists needing attention.
// @req UI-020, ADB-001, REG-004, NFR-001
class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final today = Ist.today();
    final month = today.substring(0, 7);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('app.name'))),
      body: StreamBuilder<List<Vendor>>(
        stream: svc.vendors.watchAll(),
        builder: (context, vendorsSnap) {
          if (vendorsSnap.hasError) return ErrorView(message: errorText(context, vendorsSnap.error!));
          if (!vendorsSnap.hasData) return const LoadingView();
          final vendors = vendorsSnap.data!;
          final active = vendors.where((v) => v.status == 'active').toList();
          final pending = vendors.where((v) => v.status == 'pending').length;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(
                child: StreamBuilder<List<FarmDaily>>(
                  stream: svc.totals.watchFarmDaily(month),
                  builder: (context, snap) {
                    final day = (snap.data ?? const <FarmDaily>[]).where((d) => d.date == today);
                    return StatTile(label: context.tr('admin.home.today'), value: context.strings.liters(day.isEmpty ? 0 : day.first.liters));
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StreamBuilder<FarmMonthly>(
                  stream: svc.totals.watchFarmMonth(month),
                  builder: (context, snap) => StatTile(label: context.tr('admin.home.month'), value: context.strings.liters(snap.data?.liters ?? 0), sub: context.strings.month(month)),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: StatTile(label: context.tr('admin.home.activeVendors'), value: '${active.length}')),
              const SizedBox(width: 12),
              Expanded(
                child: StreamBuilder<List<Entry>>(
                  stream: svc.entries.watchDay(today),
                  builder: (context, snap) {
                    final logged = (snap.data ?? const <Entry>[]).where((e) => e.counts && (e.slot == Slot.morning || e.slot == Slot.evening) && active.any((v) => v.uid == e.vendorId)).length;
                    return StatTile(label: context.tr('admin.home.loggedToday'), value: '$logged / ${active.length * 2}');
                  },
                ),
              ),
            ]),
            const SizedBox(height: 12),
            StatTile(
              label: context.tr('admin.home.approvals'),
              value: '$pending',
              badge: pending,
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ApprovalsScreen())),
            ),
            const SizedBox(height: 12),
            StreamBuilder<List<Entry>>(
              stream: svc.entries.watchOpenEdits(),
              builder: (context, snap) {
                final count = snap.data?.length ?? 0;
                return StatTile(
                  label: context.tr('review.title'),
                  value: '$count',
                  badge: count,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EditsReviewScreen())),
                );
              },
            ),
            const SizedBox(height: 12),
            StreamBuilder<List<Entry>>(
              stream: svc.entries.watchDay(Ist.addDays(today, -1)),
              builder: (context, snap) {
                final missed = missedSlots(Ist.addDays(today, -1), vendors, snap.data ?? const <Entry>[]).length;
                return StatTile(
                  label: context.tr('missed.title'),
                  value: '$missed',
                  sub: context.tr('missed.yesterdayCount'),
                  badge: snap.hasData ? missed : 0,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MissedSlotsScreen())),
                );
              },
            ),
            const SizedBox(height: 12),
            StreamBuilder<int>(
              stream: svc.alerts.watchUnreadCount(),
              builder: (context, snap) => StatTile(
                label: context.tr('alerts.title'),
                value: '${snap.data ?? 0}',
                badge: snap.data ?? 0,
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AlertsScreen())),
              ),
            ),
            const SizedBox(height: 12),
            _link(context, Icons.table_chart_outlined, 'monthly.title', () => const MonthlyTableScreen()),
            FarmCharts(vendors: vendors),
            _link(context, Icons.history, 'admin.home.audit', () => const AuditScreen()),
          ]);
        },
      ),
    );
  }

  Widget _link(BuildContext context, IconData icon, String labelKey, Widget Function() page) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          tileColor: Colors.white,
          leading: Icon(icon),
          title: Text(context.tr(labelKey)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page())),
        ),
      );
}
