// Verifies: GEN-005, GEN-006, GEN-007, LOG-001, LOG-004, LOG-008
// Runs the same shared vectors as functions/test/time_liters.test.ts so the two implementations cannot drift apart.
import 'dart:convert';
import 'dart:io';

import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/core/liters.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _vec(String name) => jsonDecode(File('../contract/vectors/$name.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  final time = _vec('time');
  final liters = _vec('liters');

  // @verifies GEN-006, GEN-007
  test('IST date, month and clock time follow the shared vectors', () {
    for (final v in time['businessDate'] as List) {
      final t = DateTime.parse(v['utc'] as String);
      expect(Ist.dateKey(t), v['date'], reason: v['utc'] as String);
      expect(Ist.monthKey(t), v['month'], reason: v['utc'] as String);
      expect(Ist.hhmm(t), v['hhmm'], reason: v['utc'] as String);
    }
  });

  // @verifies GEN-006
  test('a phone set to another time zone does not change the business date', () {
    // 20:00 UTC on 31 Jan is already 1 Feb in IST, however the DateTime was created.
    expect(Ist.dateKey(DateTime.utc(2026, 1, 31, 20)), '2026-02-01');
    expect(Ist.dateKey(DateTime.parse('2026-02-01T01:30:00+05:30')), '2026-02-01');
  });

  // @verifies GEN-007
  test('month helpers', () {
    for (final v in time['previousMonths'] as List) {
      expect(Ist.previousMonths(v['month'] as String, v['count'] as int), (v['result'] as List).cast<String>());
    }
    expect(Ist.daysInMonth('2028-02'), 29);
    expect(Ist.daysInMonth('2026-12'), 31);
    expect(Ist.shiftMonth('2026-01', -1), '2025-12');
    final saved = Ist.clock;
    Ist.clock = () => DateTime.utc(2026, 12, 2, 4);
    expect(Ist.isCurrentMonth('2026-12'), isTrue);
    expect(Ist.isCurrentMonth('2026-11'), isFalse);
    Ist.clock = saved;
  });

  // @verifies GEN-006
  test('addDays crosses month, year and leap day', () {
    for (final v in time['addDays'] as List) {
      expect(Ist.addDays(v['date'] as String, v['days'] as int), v['result']);
    }
  });

  // @verifies LOG-008, LOG-001
  test('entry id is vendor_yyyyMMdd_slot; four slots exist', () {
    for (final v in time['entryId'] as List) {
      expect(Ist.entryId(v['vendorId'] as String, v['date'] as String, SlotKeys.tryParse(v['slot'] as String)!), v['id']);
    }
    expect(Slot.values.map((s) => s.key), ['morning', 'evening', 'extra1', 'extra2']);
    expect(SlotKeys.tryParse('extra3'), isNull);
  });

  // @verifies LOG-004
  test('liters parsing follows the shared vectors', () {
    for (final v in liters['parse'] as List) {
      final r = Liters.parse(v['input'] as String);
      expect(r.ok, v['ok'], reason: jsonEncode(v));
      if (r.ok) {
        expect(r.tenths, v['tenths'], reason: jsonEncode(v));
      } else {
        expect(r.error!.name, v['error'], reason: jsonEncode(v));
      }
    }
  });

  // @verifies GEN-005
  test('liters are formatted with one decimal and "L"; sums do not drift', () {
    for (final v in liters['format'] as List) {
      expect(Liters.format(v['value'] as num), v['text']);
    }
    for (final v in liters['sum'] as List) {
      expect(Liters.sum((v['values'] as List).cast<num>()), v['total']);
    }
  });
}
