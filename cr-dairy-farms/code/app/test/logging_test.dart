// Verifies: LOG-001, LOG-004, LOG-008, LOG-010, PHO-003, PHO-006, OFF-001, OFF-003, DATA-010
import 'dart:convert';
import 'dart:io';

import 'package:cr_dairy_farms/core/ids.dart';
import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/core/liters.dart';
import 'package:cr_dairy_farms/core/slot_rules.dart';
import 'package:cr_dairy_farms/core/unusual_quantity.dart';
import 'package:cr_dairy_farms/data/api.dart';
import 'package:cr_dairy_farms/data/draft_entry.dart';
import 'package:cr_dairy_farms/data/models.dart';
import 'package:cr_dairy_farms/data/pending_store.dart';
import 'package:cr_dairy_farms/data/submission_service.dart';
import 'package:cr_dairy_farms/media/photo_stamper.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi extends Fake implements Api {}

class _FakeStorage extends Fake implements FirebaseStorage {}

Entry _entry(String date, double liters, {bool voided = false}) =>
    Entry(id: '$date-x', vendorId: 'vA', date: date, month: date.substring(0, 7), slot: Slot.morning, liters: liters, capturedAt: DateTime.utc(2026), enteredBy: 'vendor', voided: voided, revision: 1);

void main() {
  final vectors = jsonDecode(File('../contract/vectors/slots.json').readAsStringSync()) as Map<String, dynamic>;

  // @verifies LOG-001
  test('free slots follow the shared vectors; Extra 2 opens only after Extra 1', () {
    for (final v in vectors['freeSlots'] as List) {
      final used = (v['used'] as List).map((s) => SlotKeys.tryParse(s as String)!).toList();
      expect(SlotRules.freeSlots(used).map((s) => s.name).toList(), (v['free'] as List).cast<String>(), reason: '${v['used']}');
    }
    expect(SlotRules.canAddExtra([Slot.morning, Slot.evening]), isTrue);
    expect(SlotRules.canAddExtra(Slot.values), isFalse);
  });

  // @verifies PHO-006
  test('photo path follows the shared vectors', () {
    for (final v in vectors['photoPath'] as List) {
      expect(SlotRules.photoPath(v['vendorId'] as String, v['date'] as String, SlotKeys.tryParse(v['slot'] as String)!, v['revision'] as int), v['path']);
    }
  });

  // @verifies LOG-004
  test('the number pad builds a valid liters value: one decimal point, one decimal digit, at most 9999.9', () {
    String type(String keys) => keys.split('').fold('', (t, k) => LitersInput.press(t, k == 'b' ? 'back' : k));
    expect(type('125'), '125');
    expect(type('12.5'), '12.5');
    expect(type('12.55'), '12.5');
    expect(type('12..5'), '12.5');
    expect(type('.5'), '0.5');
    expect(type('007'), '7');
    expect(type('12345'), '1234');
    expect(type('12.5bb'), '12');
    expect(type('b'), '');
    expect(Liters.parse(type('9999.9')).ok, isTrue);
  });

  // @verifies LOG-008
  test('request ids are 24 letters and digits and differ every time', () {
    final a = newRequestId();
    final b = newRequestId();
    expect(RegExp(r'^[a-z0-9]{24}$').hasMatch(a), isTrue);
    expect(a, isNot(b));
  });

  // @verifies LOG-010
  test('more than twice the 30-day average asks for confirmation, but only with at least 5 entries to compare', () {
    const today = '2026-12-10';
    final five = [for (var i = 0; i < 5; i++) _entry('2026-12-0${i + 1}', 10)];
    expect(UnusualQuantity.average(five, today: today), 10);
    expect(UnusualQuantity.warningAverage(25, five, today: today), 10);
    expect(UnusualQuantity.warningAverage(20, five, today: today), isNull, reason: 'exactly twice is allowed');
    expect(UnusualQuantity.warningAverage(25, five.take(4), today: today), isNull, reason: 'fewer than 5 entries');
    final withVoid = [...five.take(4), _entry('2026-12-05', 500, voided: true)];
    expect(UnusualQuantity.average(withVoid, today: today), isNull, reason: 'voided entries do not count');
    final old = [...five.take(4), _entry('2026-10-01', 10)];
    expect(UnusualQuantity.average(old, today: today), isNull, reason: 'older than 30 days');
  });

  // @verifies PHO-003
  test('the stamp shows date, time in IST, slot and vendor name', () {
    final t = DateTime.utc(2026, 12, 2, 9, 5); // 14:35 IST
    expect(StampText.dateTimeLine(t), '02-12-2026  14:35 IST');
    expect(StampText.lines(capturedAt: t, slotLabel: 'Morning', vendorName: 'Ravi Kumar'), ['02-12-2026  14:35 IST', 'Morning  ·  Ravi Kumar']);
    expect(StampText.dateTimeLine(DateTime.utc(2026, 1, 31, 20)), '01-02-2026  01:30 IST');
  });

  // @verifies OFF-003, LOG-008, DATA-010
  test('a saved delivery keeps its capture time, date, id and photo path through JSON', () {
    final d = DraftEntry(
      clientRequestId: 'abc123abc123abc123abc123',
      vendorId: 'vA',
      slot: Slot.extra1,
      liters: 12.5,
      photoFile: '/data/pending_photos/abc.jpg',
      capturedAt: DateTime.utc(2026, 12, 5, 17), // 5 Dec 22:30 IST
      gps: const Gps(lat: 17.4, lng: 78.4, accuracy: 9),
      revision: 2,
    );
    expect(d.date, '2026-12-05');
    expect(d.entryId, 'vA_20261205_extra1');
    expect(d.photoPath, 'photos/vA/2026/12/vA_20261205_extra1_r2.jpg');
    final back = DraftEntry.fromJson(jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>);
    expect(back.capturedAt.millisecondsSinceEpoch, d.capturedAt.millisecondsSinceEpoch);
    expect(back.date, '2026-12-05');
    expect(back.gps!.lat, 17.4);
    expect(back.slot, Slot.extra1);
    expect(back.revision, 2);
    expect(back.copyWith(revision: 3, offline: true).photoPath, 'photos/vA/2026/12/vA_20261205_extra1_r3.jpg');
  });

  // @verifies OFF-001
  test('with no connection a delivery is kept on the phone instead of being lost', () async {
    final store = InMemoryPendingStore();
    final service = SubmissionService(api: _FakeApi(), storage: _FakeStorage(), pending: store, isOnline: () async => false);
    final draft = DraftEntry(clientRequestId: 'req-offline-0001', vendorId: 'vA', slot: Slot.morning, liters: 8, photoFile: '/tmp/x.jpg', capturedAt: DateTime.utc(2026, 12, 2, 4), gps: null, revision: 1);
    final outcome = await service.submit(draft);
    expect(outcome.status, SubmitStatus.queued);
    final waiting = await store.all();
    expect(waiting.length, 1);
    expect(waiting.single.offline, isTrue);
    expect(await store.watchCount().first, 1);
  });
}
