// Implements: CHT-003, CHT-004, CHT-005, CHT-006, UI-020
import 'package:flutter/material.dart';

import '../../core/chart_data.dart';
import '../../core/charts.dart';
import '../../core/ist.dart';
import '../../core/strings.dart';
import '../../core/tables.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';

/// On the admin's home screen: the whole farm's liters per day this month (CHT-003) and every vendor's liters side by side,
/// highest first (CHT-004). Values come from the same totals as the tables, and are in liters only (CHT-006).
// @req CHT-003, CHT-004, CHT-006, UI-020
class FarmCharts extends StatelessWidget {
  const FarmCharts({super.key, required this.vendors});

  final List<Vendor> vendors;

  @override
  Widget build(BuildContext context) {
    final today = Ist.today();
    final month = today.substring(0, 7);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionTitle(context.tr('charts.farmDaily')),
      StreamBuilder<List<FarmDaily>>(
        stream: svc.totals.watchFarmDaily(month),
        builder: (context, snap) => snap.hasData ? LitersBarChart(bars: farmDailyBars(month, snap.data!, today: today), labelEvery: 5) : const SizedBox(height: 220, child: LoadingView()),
      ),
      SectionTitle(context.tr('charts.vendors')),
      StreamBuilder<List<MonthlyTotals>>(
        stream: svc.totals.watchAllVendorsMonth(month),
        builder: (context, snap) => snap.hasData ? HorizontalLitersBars(bars: vendorComparison(buildMonthRows(vendors, snap.data!, month, byLiters: true))) : const LoadingView(),
      ),
    ]);
  }
}
