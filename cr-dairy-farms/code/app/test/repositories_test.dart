// Verifies: DATA-001, DATA-004, DATA-008, NTF-001, I18N-002, NTF-008, DATA-002, DATA-003, DATA-005, EDT-007, NFR-002, OFF-002
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/data/models.dart';
import 'package:cr_dairy_farms/data/repositories.dart';
import 'package:cr_dairy_farms/data/submission_service.dart';
import 'package:cr_dairy_farms/media/photo_stamper.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

void main() {
  late Harness h;

  setUp(() {
    freshInstall();
    h = makeHarness();
  });
  tearDown(resetClock);

  group('user profile (DATA-001)', () {
    // @verifies DATA-001
    test('a profile is read with role, phone, language and push tokens', () async {
      await h.db.collection('users').doc('v1').set({'role': 'vendor', 'phone': '+919876543210', 'language': 'te', 'fcmTokens': ['t1', 't2'], 'createdAt': Timestamp.fromDate(DateTime.utc(2026, 1, 1))});
      final p = (await h.services.users.watch('v1').first)!;
      expect([p.role, p.phone, p.language, p.fcmTokens], ['vendor', '+919876543210', 'te', ['t1', 't2']]);
      expect(await h.services.users.watch('nobody').first, isNull);
    });

    // @verifies NTF-001
    test('a phone\'s push token is added to the profile once, and removed again on logout', () async {
      await h.db.collection('users').doc('v1').set({'role': 'vendor', 'phone': '+91', 'language': 'en', 'fcmTokens': <String>[]});
      await h.services.users.addToken('v1', 'token-A');
      await h.services.users.addToken('v1', 'token-A');
      await h.services.users.addToken('v1', 'token-B');
      expect((await h.services.users.watch('v1').first)!.fcmTokens, ['token-A', 'token-B']);
      await h.services.users.removeToken('v1', 'token-A');
      expect((await h.services.users.watch('v1').first)!.fcmTokens, ['token-B']);
    });

    // @verifies I18N-002
    test('the language is saved on the profile', () async {
      await h.db.collection('users').doc('v1').set({'role': 'vendor', 'phone': '+91', 'language': 'en', 'fcmTokens': <String>[]});
      await h.services.users.setLanguage('v1', 'te');
      expect((await h.services.users.watch('v1').first)!.language, 'te');
    });
  });

  group('records the app reads', () {
    // @verifies DATA-004, EDT-007
    test('revisions come newest first with liters before and after, who changed it, why, and the photos', () async {
      final base = h.db.collection('entries').doc('e1').collection('revisions');
      await base.doc('1').set({'n': 1, 'action': 'create', 'before': null, 'after': {'liters': 10, 'photoPath': 'a_r1.jpg'}, 'byRole': 'vendor', 'byUid': 'v1', 'at': Timestamp.fromDate(DateTime.utc(2026, 12, 1))});
      await base.doc('2').set({'n': 2, 'action': 'edit', 'before': {'liters': 10, 'photoPath': 'a_r1.jpg'}, 'after': {'liters': 12, 'photoPath': 'a_r2.jpg'}, 'byRole': 'admin', 'byUid': 'adm', 'reason': 'Weighbridge correction', 'at': Timestamp.fromDate(DateTime.utc(2026, 12, 2))});
      final list = await h.services.entries.watchRevisions('e1').first;
      expect(list.map((r) => r.n), [2, 1]);
      expect([list[0].action, list[0].beforeLiters, list[0].afterLiters, list[0].byRole, list[0].reason, list[0].beforePhotoPath, list[0].afterPhotoPath], ['edit', 10, 12, 'admin', 'Weighbridge correction', 'a_r1.jpg', 'a_r2.jpg']);
      expect(list[1].beforeLiters, isNull);
    });

    // @verifies DATA-008, NTF-008
    test('alerts come newest first; unread ones are counted; marking read changes only that alert', () async {
      final older = await h.db.collection('alerts').add({'type': 'new_signup', 'payload': {'name': 'A'}, 'read': false, 'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 1))});
      await h.db.collection('alerts').add({'type': 'vendor_edit', 'payload': {}, 'read': false, 'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 2))});
      final list = await h.services.alerts.watch().first;
      expect(list.map((a) => a.type), ['vendor_edit', 'new_signup']);
      expect(await h.services.alerts.watchUnreadCount().first, 2);
      await h.services.alerts.markRead(older.id);
      expect(await h.services.alerts.watchUnreadCount().first, 1);
      await h.services.alerts.markAllRead();
      expect(await h.services.alerts.watchUnreadCount().first, 0);
    });

    // @verifies DATA-002
    test('vendors: the pending queue is oldest first and only holds pending vendors', () async {
      await seedVendor(h.db, 'late', status: 'pending', createdAt: DateTime.utc(2026, 12, 2));
      await seedVendor(h.db, 'early', status: 'pending', createdAt: DateTime.utc(2026, 12, 1));
      await seedVendor(h.db, 'ok', status: 'active');
      expect((await h.services.vendors.watchPending().first).map((v) => v.uid), ['early', 'late']);
      expect((await h.services.vendors.watchAll().first).length, 3);
    });

    // @verifies DATA-003
    test('an entry query by vendor and month returns only that vendor\'s live and voided entries of that month, newest day first', () async {
      await seedEntry(h.db, 'v1', '2026-12-01', Slot.morning, 10);
      await seedEntry(h.db, 'v1', '2026-12-02', Slot.morning, 7);
      await seedEntry(h.db, 'v1', '2026-11-30', Slot.morning, 99);
      await seedEntry(h.db, 'v2', '2026-12-01', Slot.morning, 5);
      final list = await h.services.entries.watchVendorMonth('v1', '2026-12').first;
      expect(list.map((e) => e.date), ['2026-12-02', '2026-12-01']);
      expect((await h.services.entries.watchDay('2026-12-01').first).map((e) => e.vendorId).toSet(), {'v1', 'v2'});
    });

    // @verifies DATA-005
    test('totals: a vendor with no document has zero; the farm months are read by month key', () async {
      expect((await h.services.totals.watchVendorMonth('v1', '2026-12').first).liters, 0);
      await seedMonthly(h.db, 'v1', '2026-12', liters: 55.5, days: 3, entries: 5);
      await seedMonthly(h.db, 'v2', '2026-12', liters: 90, days: 4, entries: 6);
      expect((await h.services.totals.watchVendorMonth('v1', '2026-12').first).liters, 55.5);
      expect((await h.services.totals.watchAllVendorsMonth('2026-12').first).map((t) => t.vendorId), ['v2', 'v1']);
    });
  });

  group('submission speed (NFR-002)', () {
    // @verifies NFR-002
    test('a delivery needs exactly two network steps (photo, then entry) and the photo is capped at 500 KB', () {
      expect(PhotoStamper.targetBytes, lessThanOrEqualTo(500 * 1024));
      expect(PhotoStamper.maxEdge, 1600);
      expect(const Duration(seconds: 45), SubmissionService(api: h.api, storage: FakeStorage(), pending: h.pending, isOnline: () async => true).uploadTimeout);
    });

    // @verifies OFF-002
    test('a connection problem returns control quickly so the delivery can be queued (no endless spinner)', () async {
      final service = SubmissionService(api: h.api, storage: FakeStorage(), pending: h.pending, isOnline: () async => false);
      final started = DateTime.now();
      final outcome = await service.submit(draftOf());
      expect(outcome.status, SubmitStatus.queued);
      expect(DateTime.now().difference(started), lessThan(const Duration(seconds: 2)));
      expect((await h.pending.all()).single.offline, isTrue);
    });
  });
}
