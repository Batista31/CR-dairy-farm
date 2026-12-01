// Implements: VDB-002, ADB-002, ADB-003, ADB-004, ADB-006, CHT-001, CHT-003
import '../data/models.dart';
import 'ist.dart';
import 'liters.dart';

/// One calendar day of one vendor: its entries by slot (voided ones apart) and the day total (VDB-002, ADB-003).
// @req VDB-002, ADB-003
class DayRow {
  const DayRow({required this.date, required this.bySlot, required this.voided, required this.total});

  final String date;
  final Map<Slot, Entry> bySlot;
  final List<Entry> voided;
  final double total;

  bool get isEmpty => bySlot.isEmpty && voided.isEmpty;
}

/// Every day of [month] (up to [today] for the current month; none for a future month), newest first by default.
/// Days without entries are included so they can be shown as "—". Voided entries are listed but never added to the total.
// @req VDB-002, ADB-003
List<DayRow> buildDayRows(String month, Iterable<Entry> entries, {required String today, bool newestFirst = true}) {
  final todayMonth = today.substring(0, 7);
  if (month.compareTo(todayMonth) > 0) return const [];
  final lastDay = month == todayMonth ? int.parse(today.substring(8)) : Ist.daysInMonth(month);
  final byDate = <String, List<Entry>>{};
  for (final e in entries) {
    (byDate[e.date] ??= []).add(e);
  }
  final rows = <DayRow>[];
  for (var day = 1; day <= lastDay; day++) {
    final date = Ist.dateInMonth(month, day);
    final list = byDate[date] ?? const <Entry>[];
    final live = {for (final e in list.where((e) => e.counts)) e.slot: e};
    rows.add(DayRow(date: date, bySlot: live, voided: list.where((e) => !e.counts).toList(), total: Liters.sum(live.values.map((e) => e.liters))));
  }
  return newestFirst ? rows.reversed.toList() : rows;
}

/// A vendor and their totals for one month (admin month table, ADB-002).
// @req ADB-002
class MonthRow {
  const MonthRow({required this.vendor, required this.totals});

  final Vendor vendor;
  final MonthlyTotals totals;
}

/// Active vendors plus any other vendor (for example deactivated) that has entries in the month. Sorted by name or by liters.
// @req ADB-002
List<MonthRow> buildMonthRows(Iterable<Vendor> vendors, Iterable<MonthlyTotals> totals, String month, {bool byLiters = false}) {
  final byVendor = {for (final t in totals) t.vendorId: t};
  final rows = [
    for (final v in vendors)
      if (v.status == 'active' || (byVendor[v.uid]?.entryCount ?? 0) > 0) MonthRow(vendor: v, totals: byVendor[v.uid] ?? MonthlyTotals.empty(v.uid, month)),
  ];
  rows.sort(byLiters
      ? (a, b) => b.totals.liters != a.totals.liters ? b.totals.liters.compareTo(a.totals.liters) : a.vendor.name.toLowerCase().compareTo(b.vendor.name.toLowerCase())
      : (a, b) => a.vendor.name.toLowerCase().compareTo(b.vendor.name.toLowerCase()));
  return rows;
}

// @req ADB-002
double grandTotal(Iterable<MonthRow> rows) => Liters.sum(rows.map((r) => r.totals.liters));

/// One vendor's entries on one day, for the admin's daily view (ADB-004).
// @req ADB-004
class DailyRow {
  const DailyRow({required this.vendor, required this.bySlot, required this.total, required this.flags});

  final Vendor vendor;
  final Map<Slot, Entry> bySlot;
  final double total;
  final Set<String> flags;
}

/// Every vendor that is active or has entries that day, with their slots and day total; with [flag] only vendors that have an
/// entry carrying that flag (ADB-004, ADB-006).
// @req ADB-004, ADB-006
List<DailyRow> buildDailyRows(Iterable<Vendor> vendors, Iterable<Entry> dayEntries, {String? flag}) {
  final byVendor = <String, List<Entry>>{};
  for (final e in dayEntries.where((e) => e.counts)) {
    (byVendor[e.vendorId] ??= []).add(e);
  }
  final rows = <DailyRow>[];
  for (final v in vendors) {
    final list = byVendor[v.uid] ?? const <Entry>[];
    if (v.status != 'active' && list.isEmpty) continue;
    final flags = {for (final e in list) ...e.flags, if (list.any((e) => e.editFlagOpen)) 'edited'};
    if (flag != null && !list.any((e) => e.flags.contains(flag))) continue;
    rows.add(DailyRow(vendor: v, bySlot: {for (final e in list) e.slot: e}, total: Liters.sum(list.map((e) => e.liters)), flags: flags));
  }
  rows.sort((a, b) => a.vendor.name.toLowerCase().compareTo(b.vendor.name.toLowerCase()));
  return rows;
}

/// Entries of one vendor filtered by flag (vendor detail, ADB-006).
// @req ADB-006
List<Entry> filterByFlag(Iterable<Entry> entries, String? flag) => flag == null ? entries.toList() : entries.where((e) => e.flags.contains(flag)).toList();
