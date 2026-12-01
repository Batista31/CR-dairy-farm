// Verifies: VDB-002, ADB-002, ADB-003, ADB-004, ADB-006, LOG-009
import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/core/tables.dart';
import 'package:cr_dairy_farms/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

Entry _e(String vendor, String date, Slot slot, double liters, {bool voided = false, List<String> flags = const [], bool open = false}) => Entry(
      id: '${vendor}_${date}_${slot.name}',
      vendorId: vendor,
      date: date,
      month: date.substring(0, 7),
      slot: slot,
      liters: liters,
      capturedAt: DateTime.utc(2026),
      enteredBy: 'vendor',
      voided: voided,
      flags: flags,
      editFlagOpen: open,
      revision: 1,
    );

Vendor _v(String uid, String name, String status) => Vendor(uid: uid, name: name, shopName: '$name shop', address: 'x', area: '', phone: '+91$uid', status: status);

void main() {
  // @verifies VDB-002
  test('a month lists every day up to today, newest first, with "no entries" days included', () {
    final rows = buildDayRows('2026-12', [_e('v', '2026-12-02', Slot.morning, 10), _e('v', '2026-12-02', Slot.evening, 5.5)], today: '2026-12-03');
    expect(rows.map((r) => r.date), ['2026-12-03', '2026-12-02', '2026-12-01']);
    expect(rows[0].isEmpty, isTrue);
    expect(rows[1].total, 15.5);
    expect(rows[1].bySlot.keys, [Slot.morning, Slot.evening]);
  });

  // @verifies VDB-002
  test('a past month shows all its days; a future month shows none', () {
    expect(buildDayRows('2026-11', const [], today: '2026-12-03').length, 30);
    expect(buildDayRows('2028-02', const [], today: '2028-03-01').length, 29);
    expect(buildDayRows('2027-01', const [], today: '2026-12-03'), isEmpty);
  });

  // @verifies LOG-009
  test('voided entries are listed on their day but never added to the day total', () {
    final rows = buildDayRows('2026-12', [_e('v', '2026-12-01', Slot.morning, 10), _e('v', '2026-12-01', Slot.evening, 500, voided: true)], today: '2026-12-01');
    expect(rows.single.total, 10);
    expect(rows.single.voided.single.slot, Slot.evening);
    expect(rows.single.bySlot.containsKey(Slot.evening), isFalse);
  });

  group('admin month table', () {
    final vendors = [_v('1', 'Ravi', 'active'), _v('2', 'Anita', 'active'), _v('3', 'Suresh', 'deactivated'), _v('4', 'Meena', 'deactivated'), _v('5', 'Pending', 'pending')];
    final totals = [
      MonthlyTotals(vendorId: '1', month: '2026-12', liters: 100, entryCount: 8, daysLogged: 4),
      MonthlyTotals(vendorId: '3', month: '2026-12', liters: 40, entryCount: 3, daysLogged: 2),
      MonthlyTotals(vendorId: '4', month: '2026-12', liters: 0, entryCount: 0, daysLogged: 0),
    ];

    // @verifies ADB-002
    test('includes active vendors and deactivated ones that have entries that month, with a grand total', () {
      final rows = buildMonthRows(vendors, totals, '2026-12');
      expect(rows.map((r) => r.vendor.name), ['Anita', 'Ravi', 'Suresh']);
      expect(grandTotal(rows), 140);
      expect(rows.first.totals.liters, 0, reason: 'an active vendor with no entries shows zero');
    });

    // @verifies ADB-002
    test('can be sorted by liters, highest first', () {
      expect(buildMonthRows(vendors, totals, '2026-12', byLiters: true).map((r) => r.vendor.name), ['Ravi', 'Suresh', 'Anita']);
    });
  });

  group('admin daily view', () {
    final vendors = [_v('1', 'Ravi', 'active'), _v('2', 'Anita', 'active'), _v('3', 'Suresh', 'deactivated'), _v('4', 'Meena', 'deactivated')];
    final entries = [
      _e('1', '2026-12-02', Slot.morning, 10),
      _e('1', '2026-12-02', Slot.evening, 5, flags: ['edited']),
      _e('3', '2026-12-02', Slot.morning, 7, flags: ['late_sync']),
      _e('2', '2026-12-02', Slot.morning, 99, voided: true),
    ];

    // @verifies ADB-004
    test('lists active vendors (with "no entries" ones) and deactivated vendors that logged something, with slot values and day totals', () {
      final rows = buildDailyRows(vendors, entries);
      expect(rows.map((r) => r.vendor.name), ['Anita', 'Ravi', 'Suresh']);
      final ravi = rows.firstWhere((r) => r.vendor.uid == '1');
      expect(ravi.total, 15);
      expect(ravi.bySlot.length, 2);
      expect(rows.firstWhere((r) => r.vendor.uid == '2').bySlot, isEmpty, reason: 'only a voided entry: counts as nothing logged');
    });

    // @verifies ADB-006
    test('filtering by flag keeps only vendors with an entry carrying that flag', () {
      expect(buildDailyRows(vendors, entries, flag: 'edited').map((r) => r.vendor.name), ['Ravi']);
      expect(buildDailyRows(vendors, entries, flag: 'late_sync').map((r) => r.vendor.name), ['Suresh']);
      expect(buildDailyRows(vendors, entries, flag: 'time_mismatch'), isEmpty);
    });
  });

  // @verifies ADB-006
  test('one vendor\'s entries can be filtered by flag', () {
    final list = [_e('1', '2026-12-01', Slot.morning, 1, flags: ['edited']), _e('1', '2026-12-02', Slot.morning, 2)];
    expect(filterByFlag(list, null).length, 2);
    expect(filterByFlag(list, 'edited').single.liters, 1);
  });

  // @verifies ADB-003
  test('the vendor detail grid has one row per day with a total', () {
    final rows = buildDayRows('2026-12', [_e('1', '2026-12-01', Slot.morning, 3), _e('1', '2026-12-01', Slot.extra1, 2)], today: '2026-12-02', newestFirst: false);
    expect(rows.map((r) => r.date), ['2026-12-01', '2026-12-02']);
    expect(rows.first.total, 5);
  });
}
