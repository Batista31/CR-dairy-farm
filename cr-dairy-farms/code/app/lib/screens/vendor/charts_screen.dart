// Implements: UI-014, CHT-001, CHT-002, CHT-006
import 'package:flutter/material.dart';

import '../../core/chart_data.dart';
import '../../core/charts.dart';
import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';

/// UI-014: a bar for every day of the chosen month, and the last six months side by side. Liters only (CHT-006).
// @req UI-014, CHT-001, CHT-002, CHT-006
class ChartsScreen extends StatefulWidget {
  const ChartsScreen({super.key});

  @override
  State<ChartsScreen> createState() => _ChartsScreenState();
}

// @req UI-014, CHT-001, CHT-002
class _ChartsScreenState extends State<ChartsScreen> {
  late String _month = Ist.monthKey(Ist.now());

  String get _uid => svc.session.uid!;

  @override
  Widget build(BuildContext context) {
    final joined = svc.session.vendor?.createdAt;
    final firstMonth = joined == null ? null : Ist.monthKey(joined);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.charts'))),
      body: ListView(children: [
        MonthSwitcher(month: _month, minMonth: firstMonth, onChanged: (m) => setState(() => _month = m)),
        SectionTitle(context.tr('charts.daily')),
        StreamBuilder<List<Entry>>(
          stream: svc.entries.watchVendorMonth(_uid, _month),
          builder: (context, snap) {
            if (snap.hasError) return ErrorView(message: errorText(context, snap.error!));
            if (!snap.hasData) return const SizedBox(height: 220, child: LoadingView());
            return LitersBarChart(bars: dailyBars(_month, snap.data!, today: Ist.today()), labelEvery: 5);
          },
        ),
        SectionTitle(context.tr('charts.trend')),
        StreamBuilder<List<MonthlyTotals>>(
          stream: svc.totals.watchVendorMonths(_uid),
          builder: (context, snap) {
            if (snap.hasError) return ErrorView(message: errorText(context, snap.error!));
            if (!snap.hasData) return const SizedBox(height: 220, child: LoadingView());
            final bars = monthlyTrend(snap.data!, currentMonth: Ist.monthKey(Ist.now()), firstMonth: firstMonth, label: (m) => context.strings.month(m).split(' ').first);
            return LitersBarChart(bars: bars);
          },
        ),
        const SizedBox(height: 24),
      ]),
    );
  }
}
