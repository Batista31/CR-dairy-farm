// Verifies: CHT-001, CHT-002, CHT-003, CHT-004, CHT-005, CHT-006
import 'package:cr_dairy_farms/core/chart_data.dart';
import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/core/tables.dart';
import 'package:cr_dairy_farms/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

Entry _e(String date, Slot slot, double liters, {bool voided = false}) => Entry(
      id: '$date$slot', vendorId: 'v', date: date, month: date.substring(0, 7), slot: slot, liters: liters, capturedAt: DateTime.utc(2026), enteredBy: 'vendor', voided: voided, revision: 1);

void main() {
  // @verifies CHT-001, CHT-005
  test('one bar per day up to today with that day\'s total; voided entries do not count', () {
    final bars = dailyBars('2026-12', [_e('2026-12-01', Slot.morning, 10), _e('2026-12-01', Slot.evening, 5.5), _e('2026-12-03', Slot.morning, 7), _e('2026-12-03', Slot.evening, 99, voided: true)], today: '2026-12-04');
    expect(bars.map((b) => b.label), ['1', '2', '3', '4']);
    expect(bars.map((b) => b.liters), [15.5, 0, 7, 0]);
  });

  // @verifies CHT-001
  test('a past month shows all its days; a future month none', () {
    expect(dailyBars('2026-11', const [], today: '2026-12-04').length, 30);
    expect(dailyBars('2027-01', const [], today: '2026-12-04'), isEmpty);
  });

  // @verifies CHT-003
  test('the farm chart matches the day totals of the server and fills missing days with zero', () {
    final bars = farmDailyBars('2026-12', [const FarmDaily(date: '2026-12-01', month: '2026-12', liters: 120.5, entryCount: 8, vendorsLogged: 4), const FarmDaily(date: '2026-12-03', month: '2026-12', liters: 99, entryCount: 6, vendorsLogged: 3)], today: '2026-12-03');
    expect(bars.map((b) => b.liters), [120.5, 0, 99]);
    expect(farmDailyBars('2026-11', const [], today: '2026-12-03').length, 30);
  });

  // @verifies CHT-002
  test('the trend shows the last 6 months oldest first and leaves out months before the vendor joined', () {
    final totals = [
      MonthlyTotals(vendorId: 'v', month: '2026-12', liters: 300, entryCount: 1, daysLogged: 1),
      MonthlyTotals(vendorId: 'v', month: '2026-10', liters: 250.5, entryCount: 1, daysLogged: 1),
    ];
    final all = monthlyTrend(totals, currentMonth: '2026-12');
    expect(all.map((b) => b.label), ['2026-07', '2026-08', '2026-09', '2026-10', '2026-11', '2026-12']);
    expect(all.map((b) => b.liters), [0, 0, 0, 250.5, 0, 300]);
    final joined = monthlyTrend(totals, currentMonth: '2026-12', firstMonth: '2026-10');
    expect(joined.map((b) => b.label), ['2026-10', '2026-11', '2026-12']);
    expect(monthlyTrend(totals, currentMonth: '2026-12', label: (m) => m.substring(5)).first.label, '07');
  });

  // @verifies CHT-004
  test('the vendor comparison matches the monthly table: highest first, vendors with nothing left out', () {
    final vendors = [
      const Vendor(uid: '1', name: 'Ravi', shopName: '', address: '', area: '', phone: '', status: 'active'),
      const Vendor(uid: '2', name: 'Anita', shopName: '', address: '', area: '', phone: '', status: 'active'),
      const Vendor(uid: '3', name: 'Suresh', shopName: '', address: '', area: '', phone: '', status: 'active'),
    ];
    final totals = [MonthlyTotals(vendorId: '1', month: '2026-12', liters: 100, entryCount: 1, daysLogged: 1), MonthlyTotals(vendorId: '2', month: '2026-12', liters: 250, entryCount: 1, daysLogged: 1)];
    final bars = vendorComparison(buildMonthRows(vendors, totals, '2026-12'));
    expect(bars.map((b) => '${b.label}:${b.liters}'), ['Anita:250.0', 'Ravi:100.0']);
  });

  // @verifies CHT-006
  test('the axis limit is a tidy number just above the tallest bar', () {
    expect(niceMax(0), 10);
    expect(niceMax(7), 10);
    expect(niceMax(10), 20, reason: 'a bar must not touch the top');
    expect(niceMax(48), 50);
    expect(niceMax(52), 100);
    expect(niceMax(180), 200);
    expect(niceMax(950), 1000);
  });
}
