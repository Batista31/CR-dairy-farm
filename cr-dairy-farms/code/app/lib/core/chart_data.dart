// Implements: CHT-001, CHT-002, CHT-003, CHT-004, CHT-005, CHT-006
// What the charts plot. Everything here is in liters: no chart ever shows money (CHT-006), and voided entries never appear.
import '../data/models.dart';
import 'ist.dart';
import 'liters.dart';
import 'tables.dart';

/// One bar: a label (day number, month or vendor name) and its liters.
// @req CHT-006
class ChartBar {
  const ChartBar(this.label, this.liters);

  final String label;
  final double liters;
}

/// One bar per day of the month, from the 1st up to today (a past month: all its days) (CHT-001, CHT-005).
// @req CHT-001, CHT-005, CHT-006
List<ChartBar> dailyBars(String month, Iterable<Entry> entries, {required String today}) =>
    [for (final r in buildDayRows(month, entries, today: today, newestFirst: false)) ChartBar(r.date.substring(8).replaceFirst(RegExp(r'^0'), ''), r.total)];

/// The whole farm per day, from the server's day totals; days without a total are zero (CHT-003).
// @req CHT-003, CHT-006
List<ChartBar> farmDailyBars(String month, Iterable<FarmDaily> days, {required String today}) {
  final byDate = {for (final d in days) d.date: d.liters};
  final last = month == today.substring(0, 7) ? int.parse(today.substring(8)) : (month.compareTo(today.substring(0, 7)) < 0 ? Ist.daysInMonth(month) : 0);
  return [for (var day = 1; day <= last; day++) ChartBar('$day', byDate[Ist.dateInMonth(month, day)] ?? 0)];
}

/// The last [months] months ending with [currentMonth], oldest first. Months before the vendor joined are left out (CHT-002).
// @req CHT-002, CHT-006
List<ChartBar> monthlyTrend(Iterable<MonthlyTotals> totals, {required String currentMonth, String? firstMonth, int months = 6, String Function(String month)? label}) {
  final byMonth = {for (final t in totals) t.month: t.liters};
  final list = Ist.previousMonths(currentMonth, months).reversed.where((m) => firstMonth == null || m.compareTo(firstMonth) >= 0);
  return [for (final m in list) ChartBar(label?.call(m) ?? m, Liters.round(byMonth[m] ?? 0))];
}

/// Every vendor's liters for the month, highest first, vendors without deliveries left out (CHT-004).
// @req CHT-004, CHT-006
List<ChartBar> vendorComparison(Iterable<MonthRow> rows) {
  final bars = [for (final r in rows.where((r) => r.totals.liters > 0)) ChartBar(r.vendor.name, r.totals.liters)];
  bars.sort((a, b) => b.liters.compareTo(a.liters));
  return bars;
}

/// A tidy upper limit for the vertical axis: 10, 20, 50, 100, 200, 500, ... above the tallest bar.
// @req CHT-006
double niceMax(double maxLiters) {
  if (maxLiters <= 0) return 10;
  var step = 1.0;
  while (step * 10 < maxLiters) {
    step *= 10;
  }
  for (final m in const [1, 2, 5, 10]) {
    if (m * step >= maxLiters * 1.05) return m * step;
  }
  return 10 * step;
}
