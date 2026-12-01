// Verifies: DATA-002, DATA-003, DATA-005, DATA-007, PRC-003
import 'package:cr_dairy_farms/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // @verifies DATA-003
  test('an entry is read from its Firestore map', () {
    final e = Entry.fromMap('vA_20261210_morning', {
      'vendorId': 'vA',
      'date': '2026-12-10',
      'month': '2026-12',
      'slot': 'morning',
      'liters': 12.5,
      'enteredBy': 'admin',
      'status': 'active',
      'flags': ['edited', 'admin_entered'],
      'editFlagOpen': true,
      'revision': 2,
      'gps': {'lat': 17.4, 'lng': 78.4, 'accuracy': 8},
      'capturedAt': DateTime.utc(2026, 12, 10, 1),
    });
    expect(e.liters, 12.5);
    expect(e.edited, isTrue);
    expect(e.adminEntered, isTrue);
    expect(e.counts, isTrue);
    expect(e.gps!.lat, 17.4);
    expect(e.revision, 2);
  });

  // @verifies DATA-003
  test('a voided entry does not count towards totals', () {
    expect(Entry.fromMap('x', {'status': 'voided', 'slot': 'evening'}).counts, isFalse);
  });

  // @verifies DATA-002
  test('a vendor is read with its status history', () {
    final v = Vendor.fromMap('vA', {
      'name': 'Ravi',
      'status': 'rejected',
      'statusReason': 'Address unclear',
      'statusHistory': [
        {'status': 'pending', 'reason': null},
        {'status': 'rejected', 'reason': 'Address unclear'},
      ],
    });
    expect(v.isActive, isFalse);
    expect(v.statusHistory.length, 2);
    expect(v.statusHistory.last.reason, 'Address unclear');
  });

  // @verifies DATA-005, PRC-003
  test('money is shown only when every entry of the month is priced', () {
    expect(MonthlyTotals.fromMap({'liters': 100, 'amount': 5000, 'pricedEntries': 10, 'unpricedEntries': 0}).showAmount, isTrue);
    final partly = MonthlyTotals.fromMap({'liters': 100, 'pricedEntries': 6, 'unpricedEntries': 4});
    expect(partly.showAmount, isFalse);
    expect(partly.partlyPriced, isTrue);
    expect(MonthlyTotals.empty('vA', '2026-12').showAmount, isFalse);
  });

  // @verifies DATA-007
  test('settings default to 09:00, 20:00, 23:59 with reminders on', () {
    const s = AppSettings();
    expect([s.morningReminder, s.eveningReminder, s.missedCutoff, s.remindersEnabled], ['09:00', '20:00', '23:59', true]);
    expect(AppSettings.fromMap(null).remindersEnabled, isTrue);
  });
}
