// Implements: CHT-001, CHT-002, CHT-003, CHT-004, CHT-005, CHT-006, UI-040
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'chart_data.dart';
import 'liters.dart';
import 'strings.dart';

/// A vertical bar chart of liters. Tapping a bar shows that bar's liters (CHT-001). The axis is liters only (CHT-006).
// @req CHT-001, CHT-002, CHT-003, CHT-005, CHT-006
class LitersBarChart extends StatelessWidget {
  const LitersBarChart({super.key, required this.bars, this.height = 220, this.labelEvery = 1});

  final List<ChartBar> bars;
  final double height;

  /// Show every n-th label under the bars (a 31-day month needs 2 or 5 so the labels fit).
  final int labelEvery;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty || bars.every((b) => b.liters == 0)) {
      return SizedBox(height: height, child: Center(child: Text(context.tr('charts.empty'))));
    }
    final maxY = niceMax(bars.map((b) => b.liters).reduce((a, b) => a > b ? a : b));
    final color = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 12, 4),
        child: BarChart(
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceAround,
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40, interval: maxY / 4, getTitlesWidget: (v, meta) => Text(v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1), style: const TextStyle(fontSize: 11)))),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  getTitlesWidget: (v, meta) {
                    final i = v.toInt();
                    if (i < 0 || i >= bars.length || i % labelEvery != 0) return const SizedBox.shrink();
                    return Padding(padding: const EdgeInsets.only(top: 6), child: Text(bars[i].label, style: const TextStyle(fontSize: 11)));
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem('${bars[groupIndex].label}: ${Liters.format(rod.toY)}', const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ),
            barGroups: [
              for (var i = 0; i < bars.length; i++)
                BarChartGroupData(x: i, barRods: [BarChartRodData(toY: bars[i].liters, color: color, width: bars.length > 20 ? 6 : 14, borderRadius: const BorderRadius.vertical(top: Radius.circular(3)))]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Horizontal bars, one per vendor, highest first (CHT-004). Liters only (CHT-006).
// @req CHT-004, CHT-006
class HorizontalLitersBars extends StatelessWidget {
  const HorizontalLitersBars({super.key, required this.bars});

  final List<ChartBar> bars;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) return Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(context.tr('charts.empty'))));
    final top = bars.first.liters <= 0 ? 1.0 : bars.first.liters;
    final color = Theme.of(context).colorScheme.primary;
    return Column(children: [
      for (final b in bars)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(children: [
            SizedBox(width: 110, child: Text(b.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
            Expanded(
              child: Stack(children: [
                Container(height: 22, decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(4))),
                FractionallySizedBox(widthFactor: (b.liters / top).clamp(0.02, 1.0), child: Container(height: 22, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)))),
              ]),
            ),
            SizedBox(width: 78, child: Text(Liters.format(b.liters), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        ),
    ]);
  }
}
