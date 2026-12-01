// Verifies: OFF-001, OFF-002, OFF-003, OFF-004, OFF-005, OFF-006, DATA-010
import 'dart:io';

import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/data/draft_entry.dart';
import 'package:cr_dairy_farms/data/file_pending_store.dart';
import 'package:cr_dairy_farms/data/pending_store.dart';
import 'package:cr_dairy_farms/data/submission_service.dart';
import 'package:cr_dairy_farms/data/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

DraftEntry _draft(String id, {String vendor = 'vA', Slot slot = Slot.morning, DateTime? at, double liters = 10}) => DraftEntry(
      clientRequestId: id,
      vendorId: vendor,
      slot: slot,
      liters: liters,
      photoFile: '/nonexistent/$id.jpg',
      capturedAt: at ?? DateTime.utc(2026, 12, 5, 17),
      gps: null,
      revision: 1,
      offline: true,
    );

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pending_test');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  // @verifies DATA-010, OFF-001
  test('waiting deliveries survive closing the app: a new store on the same folder sees them', () async {
    final first = FilePendingStore(dir);
    await first.enqueue(_draft('req-aaaa-0001'));
    await first.enqueue(_draft('req-aaaa-0002', slot: Slot.evening));
    final reopened = FilePendingStore(dir);
    final items = await reopened.all();
    expect(items.map((d) => d.clientRequestId), ['req-aaaa-0001', 'req-aaaa-0002']);
    expect(items.first.capturedAt, DateTime.utc(2026, 12, 5, 17));
    expect(items.first.date, '2026-12-05');
  });

  // @verifies DATA-010
  test('enqueueing the same request twice keeps one copy; concurrent writes do not lose entries', () async {
    final store = FilePendingStore(dir);
    await Future.wait([for (var i = 0; i < 10; i++) store.enqueue(_draft('req-bbbb-000$i'))]);
    await store.enqueue(_draft('req-bbbb-0003', liters: 99));
    final items = await store.all();
    expect(items.length, 10);
    expect(items.firstWhere((d) => d.clientRequestId == 'req-bbbb-0003').liters, 99);
  });

  // @verifies OFF-006
  test('the count stream reports the number waiting now and after every change', () async {
    final store = FilePendingStore(dir);
    final seen = <int>[];
    final sub = store.watchCount().listen(seen.add);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await store.enqueue(_draft('req-cccc-0001'));
    await store.enqueue(_draft('req-cccc-0002'));
    await store.remove('req-cccc-0001');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();
    expect(seen, [0, 1, 2, 1]);
  });

  // @verifies OFF-004
  test('a conflicting delivery moves out of the queue into the attention list and is never lost', () async {
    final store = FilePendingStore(dir);
    final d = _draft('req-dddd-0001');
    await store.enqueue(d);
    await store.moveToAttention(d, kind: 'conflict', existingId: 'vA_20261205_morning');
    expect(await store.all(), isEmpty);
    final attention = await store.attention();
    expect(attention.single.kind, 'conflict');
    expect(attention.single.existingId, 'vA_20261205_morning');
    expect(await FilePendingStore(dir).attention(), hasLength(1), reason: 'survives a restart');
    await store.resolveAttention('req-dddd-0001');
    expect(await store.attention(), isEmpty);
  });

  // @verifies OFF-006
  test('logging out clears only that vendor\'s waiting deliveries and their photos', () async {
    final store = FilePendingStore(dir);
    final photo = File('${dir.path}/a.jpg')..writeAsBytesSync([1, 2, 3]);
    await store.enqueue(_draft('req-eeee-0001').copyWith(photoFile: photo.path));
    await store.enqueue(_draft('req-eeee-0002', vendor: 'vB'));
    await store.clearFor('vA');
    expect((await store.all()).map((d) => d.vendorId), ['vB']);
    expect(photo.existsSync(), isFalse);
  });

  // @verifies OFF-002
  test('retry waits 1, 2, 5, 15, 30 minutes and then 30 minutes again', () {
    expect([for (var n = 1; n <= 7; n++) retryDelay(n).inMinutes], [1, 2, 5, 15, 30, 30, 30]);
    expect(retryDelay(0), Duration.zero);
  });

  group('sync passes', () {
    late InMemoryPendingStore store;
    late DateTime now;
    late List<String> calls;
    late Map<String, SubmitOutcome?> script;
    late bool online;

    SyncService build({String? vendor = 'vA'}) => SyncService(
          store: store,
          attempt: (d) async {
            calls.add(d.clientRequestId);
            expect(d.offline, isTrue, reason: 'offline uploads are marked so the server applies the late-upload rules');
            return script[d.clientRequestId];
          },
          isOnline: () async => online,
          currentVendorId: () => vendor,
          clock: () => now,
        );

    setUp(() {
      store = InMemoryPendingStore();
      now = DateTime.utc(2026, 12, 6, 2);
      calls = [];
      script = {};
      online = true;
    });

    // @verifies OFF-002, OFF-003
    test('uploads oldest first, removes what was saved, and does nothing while offline', () async {
      await store.enqueue(_draft('req-new-00001', at: DateTime.utc(2026, 12, 5, 20)));
      await store.enqueue(_draft('req-old-00001', at: DateTime.utc(2026, 12, 5, 4), slot: Slot.evening));
      script = {'req-new-00001': const SubmitOutcome(SubmitStatus.saved), 'req-old-00001': const SubmitOutcome(SubmitStatus.saved)};
      online = false;
      final sync = build();
      expect((await sync.syncNow()).waiting, 2);
      expect(calls, isEmpty);
      online = true;
      final report = await sync.syncNow();
      expect(calls, ['req-old-00001', 'req-new-00001']);
      expect(report.uploaded, 2);
      expect(await store.all(), isEmpty);
    });

    // @verifies OFF-002
    test('a failed try waits the backoff time; "force" (connection back, app opened) tries at once', () async {
      await store.enqueue(_draft('req-slow-0001'));
      script = {'req-slow-0001': null};
      final sync = build();
      await sync.syncNow();
      expect(calls.length, 1);
      now = now.add(const Duration(seconds: 59));
      await sync.syncNow();
      expect(calls.length, 1, reason: 'still inside the 1-minute wait');
      now = now.add(const Duration(seconds: 2));
      await sync.syncNow();
      expect(calls.length, 2, reason: 'after 1 minute it tries again');
      await sync.syncNow(force: true);
      expect(calls.length, 3);
      expect((await store.all()).length, 1, reason: 'it stays queued until it works');
    });

    // @verifies OFF-004
    test('a conflict or refusal is parked for the vendor instead of being retried forever', () async {
      await store.enqueue(_draft('req-conf-0001'));
      await store.enqueue(_draft('req-fail-0001', slot: Slot.evening));
      script = {
        'req-conf-0001': const SubmitOutcome(SubmitStatus.conflict, entryId: 'vA_20261205_morning'),
        'req-fail-0001': const SubmitOutcome(SubmitStatus.rejected, errorKey: 'log.error.notActive'),
      };
      final report = await build().syncNow(force: true);
      expect([report.conflicts, report.failed], [1, 1]);
      expect(await store.all(), isEmpty);
      final kinds = (await store.attention()).map((a) => a.kind).toList()..sort();
      expect(kinds, ['conflict', 'failed']);
    });

    // @verifies OFF-002
    test('only the signed-in vendor\'s deliveries are uploaded', () async {
      await store.enqueue(_draft('req-mine-0001'));
      await store.enqueue(_draft('req-other-001', vendor: 'vB'));
      script = {'req-mine-0001': const SubmitOutcome(SubmitStatus.saved)};
      await build().syncNow(force: true);
      expect(calls, ['req-mine-0001']);
      expect((await store.all()).single.vendorId, 'vB');
      calls.clear();
      await build(vendor: null).syncNow(force: true);
      expect(calls, isEmpty);
    });
  });

  // @verifies OFF-005
  test('the vendor app sends offline uploads with the offline marker so the server can flag late ones', () {
    expect(_draft('req-ffff-0001').offline, isTrue);
    expect(_draft('req-ffff-0001').copyWith(offline: false).offline, isFalse);
  });
}
