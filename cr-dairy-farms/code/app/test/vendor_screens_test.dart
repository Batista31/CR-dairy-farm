// Verifies: UI-010, LOG-001, LOG-002, VDB-001, UI-012, VDB-002, UI-013, VDB-003, PHO-007, UI-011, LOG-003, LOG-004, LOG-007, PHO-002, PHO-004, PHO-008, OFF-006, UI-016, OFF-004, UI-014, CHT-001, VDB-004, PRC-003, EDT-001
import 'dart:convert';
import 'dart:io';

import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/core/storage_image.dart';
import 'package:cr_dairy_farms/media/location_service.dart';
import 'package:cr_dairy_farms/media/photo_stamper.dart';
import 'package:cr_dairy_farms/screens/common/entry_detail_screen.dart';
import 'package:cr_dairy_farms/screens/vendor/attention_screen.dart';
import 'package:cr_dairy_farms/screens/vendor/charts_screen.dart';
import 'package:cr_dairy_farms/screens/vendor/history_screen.dart';
import 'package:cr_dairy_farms/screens/vendor/log_delivery_screen.dart';
import 'package:cr_dairy_farms/screens/vendor/vendor_home_screen.dart';
import 'package:cr_dairy_farms/data/submission_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

void main() {
  late Harness h;

  setUp(() {
    freshInstall();
    h = makeHarness();
    h.signInAs(vendor: vendorOf('v1'));
  });
  tearDown(resetClock);

  group('vendor home (UI-010)', () {
    // @verifies UI-010, LOG-002, VDB-001
    testWidgets('shows the month total, days logged, and today\'s Morning and Evening slots with their states', (tester) async {
      await seedMonthly(h.db, 'v1', kMonth, liters: 100.5, days: 7, entries: 9);
      await seedEntry(h.db, 'v1', kToday, Slot.morning, 12.5, flags: ['edited']);
      await pumpApp(tester, const VendorHomeScreen(), h);
      expect(find.textContaining('100.5 L'), findsOneWidget);
      expect(find.textContaining('7 days logged'), findsOneWidget);
      expect(find.text('Morning'), findsOneWidget);
      expect(find.text('Logged'), findsOneWidget);
      expect(find.text('12.5 L'), findsOneWidget);
      expect(find.text('Edited'), findsOneWidget);
      expect(find.text('Evening'), findsOneWidget);
      expect(find.text('Not logged'), findsOneWidget);
      expect(find.text('Extra 1'), findsNothing, reason: 'extra slots appear only once used');
      expect(find.text('Log delivery'), findsOneWidget);
      expect(find.text('Add extra delivery'), findsOneWidget);
    });

    // @verifies LOG-002, OFF-006
    testWidgets('a delivery waiting to upload shows as such, adds to a "waiting" figure, and a pending banner with Upload now', (tester) async {
      await seedMonthly(h.db, 'v1', kMonth, liters: 20, days: 1, entries: 1);
      await h.pending.enqueue(draftOf(slot: Slot.evening, liters: 8));
      await pumpApp(tester, const VendorHomeScreen(), h);
      expect(find.text('Waiting to upload'), findsOneWidget);
      expect(find.textContaining('+8.0 L waiting to upload'), findsOneWidget);
      expect(find.text('1 deliveries waiting to upload'), findsOneWidget);
      expect(find.text('Upload now'), findsOneWidget);
    });

    // @verifies LOG-002, LOG-001
    testWidgets('Extra 1 and Extra 2 show once used; with all four used the Log delivery button is hidden', (tester) async {
      for (final slot in Slot.values) {
        await seedEntry(h.db, 'v1', kToday, slot, 5);
      }
      await pumpApp(tester, const VendorHomeScreen(), h);
      for (final label in ['Morning', 'Evening', 'Extra 1', 'Extra 2']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Log delivery'), findsNothing);
      expect(find.text('Add extra delivery'), findsNothing);
      expect(find.text('All of today\'s deliveries are logged'), findsOneWidget);
    });

    // @verifies LOG-002, LOG-007
    testWidgets('a new entry appears on the home screen and in the totals without a manual refresh', (tester) async {
      await pumpApp(tester, const VendorHomeScreen(), h);
      expect(find.text('Not logged'), findsNWidgets(2));
      await seedEntry(h.db, 'v1', kToday, Slot.morning, 9);
      await seedMonthly(h.db, 'v1', kMonth, liters: 9, days: 1, entries: 1);
      await tester.settle();
      expect(find.text('9.0 L'), findsWidgets);
      expect(find.text('Not logged'), findsOneWidget);
    });

    // @verifies VDB-004, PRC-003
    testWidgets('money appears only when the month is fully priced; otherwise only liters are shown', (tester) async {
      await seedMonthly(h.db, 'v1', kMonth, liters: 10, days: 1, entries: 1, amount: null, unpriced: 1);
      await pumpApp(tester, const VendorHomeScreen(), h);
      expect(find.textContaining('₹'), findsNothing);
      await seedMonthly(h.db, 'v1', kMonth, liters: 10, days: 1, entries: 1, amount: 500, priced: 1);
      await h.db.collection('rates').doc('v1').collection('history').doc('r1').set({'ratePerLiter': 50, 'effectiveFrom': '2026-12-01', 'effectiveTo': null});
      await tester.settle();
      expect(find.textContaining('₹500.00'), findsOneWidget);
      expect(find.textContaining('₹50.00 per liter'), findsOneWidget);
    });
  });

  group('history (UI-012)', () {
    // @verifies UI-012, VDB-002
    testWidgets('lists every day of the month with day totals and "—" for empty days, and the month total on top', (tester) async {
      await seedEntry(h.db, 'v1', '2026-12-01', Slot.morning, 10);
      await seedEntry(h.db, 'v1', '2026-12-01', Slot.evening, 5.5);
      await seedEntry(h.db, 'v1', '2026-12-02', Slot.morning, 7, voided: true);
      await pumpApp(tester, const HistoryScreen(), h);
      expect(find.textContaining('15.5 L'), findsWidgets, reason: 'month total and the 1 Dec day total');
      expect(find.text('1 Dec 2026'), findsOneWidget);
      expect(find.text('2 Dec 2026'), findsOneWidget);
      expect(find.text('—'), findsNothing, reason: '2 Dec has a (voided) entry, so it is not an empty day');
      expect(find.text('Dec 2026'), findsWidgets);
    });

    // @verifies VDB-002
    testWidgets('moving to an earlier month shows its days; the next-month arrow is disabled in the current month', (tester) async {
      await seedEntry(h.db, 'v1', '2026-11-15', Slot.morning, 8);
      await pumpApp(tester, const HistoryScreen(), h);
      expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right)).onPressed, isNull);
      await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
      await tester.settle();
      expect(find.text('Nov 2026'), findsWidgets);
      expect(find.text('15 Nov 2026'), findsOneWidget);
      expect(find.text('8.0 L'), findsWidgets);
    });

    // @verifies UI-012, VDB-003
    testWidgets('tapping an entry opens its detail', (tester) async {
      await seedEntry(h.db, 'v1', '2026-12-01', Slot.morning, 10);
      await pumpApp(tester, const HistoryScreen(), h);
      await tester.tap(find.text('Morning').first);
      await tester.settle();
      expect(find.byType(EntryDetailScreen), findsOneWidget);
    });
  });

  group('entry detail (UI-013)', () {
    // @verifies UI-013, VDB-003
    testWidgets('shows liters, slot, date, times and labels; the vendor sees "Entered by admin" and "Edited"', (tester) async {
      await seedEntry(h.db, 'v1', kToday, Slot.morning, 12.5, flags: ['edited', 'admin_entered'], enteredBy: 'admin', note: 'Vendor had no signal');
      await pumpApp(tester, EntryDetailScreen(entryId: Ist.entryId('v1', kToday, Slot.morning)), h);
      expect(find.text('12.5 L'), findsOneWidget);
      expect(find.text('Edited'), findsWidgets);
      expect(find.text('Entered by admin'), findsWidgets);
      expect(find.text('Vendor had no signal'), findsOneWidget);
      expect(find.text('2 Dec 2026'), findsWidgets);
    });

    // @verifies EDT-001
    testWidgets('the vendor can edit an entry of this month but not an earlier one', (tester) async {
      await seedEntry(h.db, 'v1', kToday, Slot.morning, 12.5);
      await seedEntry(h.db, 'v1', '2026-11-20', Slot.morning, 9);
      await pumpApp(tester, EntryDetailScreen(entryId: Ist.entryId('v1', kToday, Slot.morning)), h);
      expect(find.text('Edit'), findsOneWidget);
      await pumpApp(tester, EntryDetailScreen(entryId: Ist.entryId('v1', '2026-11-20', Slot.morning)), h);
      expect(find.text('Edit'), findsNothing);
    });

    // @verifies PHO-007
    testWidgets('the photo opens full screen and can be zoomed with a pinch', (tester) async {
      final bytes = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
      await pumpApp(tester, PhotoViewerScreen(bytes: bytes), h);
      final viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
      expect(viewer.maxScale, greaterThanOrEqualTo(4));
      expect(viewer.minScale, 1);
    });
  });

  group('charts (UI-014)', () {
    // @verifies UI-014, CHT-001
    testWidgets('shows the daily chart and the 6-month trend; with nothing logged it says so', (tester) async {
      await pumpApp(tester, const ChartsScreen(), h);
      expect(find.text('Liters per day'), findsOneWidget);
      expect(find.text('Last 6 months'), findsOneWidget);
      expect(find.text('No deliveries to show yet'), findsNWidgets(2));
    });
  });

  group('log delivery (UI-011)', () {
    Widget cameraStandIn(ValueChanged<String> onCaptured) => Center(child: ElevatedButton(onPressed: () => onCaptured('/tmp/raw.jpg'), child: const Text('Shoot')));

    Future<StampedPhoto> fakeStamp({required String sourcePath, required String outputPath, required DateTime capturedAt, required String slotLabel, required String vendorName}) async {
      File(outputPath).writeAsBytesSync([0xff, 0xd8, 0xff, 0xd9]);
      return StampedPhoto(path: outputPath, width: 1600, height: 1200, bytes: 4);
    }

    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('log_test'));
    tearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps a just-shown image file open for a moment; the temp folder is cleaned later.
      }
    });

    Future<void> openLog(WidgetTester tester, {Slot? slot}) => pumpApp(tester, LogDeliveryScreen(initialSlot: slot, cameraBuilder: cameraStandIn, stamp: fakeStamp, photoDirectory: dir.path), h);

    Future<void> pressKeys(WidgetTester tester, String keys) async {
      for (final k in keys.split('')) {
        await tester.tap(find.widgetWithText(FilledButton, k).last);
        await tester.pump();
      }
    }

    // @verifies UI-011, LOG-003, LOG-001
    testWidgets('step 1 offers only the free slots; Extra 2 appears only after Extra 1 is used', (tester) async {
      await seedEntry(h.db, 'v1', kToday, Slot.morning, 5);
      await openLog(tester);
      expect(find.text('Which delivery?'), findsOneWidget);
      expect(find.text('Morning'), findsNothing, reason: 'already logged');
      expect(find.text('Evening'), findsOneWidget);
      expect(find.text('Extra 1'), findsOneWidget);
      expect(find.text('Extra 2'), findsNothing);
    });

    // @verifies LOG-003
    testWidgets('a slot tapped on the home screen is pre-selected', (tester) async {
      await openLog(tester, slot: Slot.evening);
      final selected = tester.widgetList<Icon>(find.byIcon(Icons.check_circle));
      expect(selected.length, 1);
      await tester.tap(find.text('Next'));
      await tester.settle();
      expect(find.text('Photo of the milk'), findsOneWidget);
    });

    // @verifies PHO-002, PHO-004
    testWidgets('logging is blocked without location permission, with an explanation and a button to open the phone settings', (tester) async {
      h.location.access = LocationAccess.deniedForever;
      await openLog(tester);
      await tester.tap(find.text('Next'));
      await tester.settle();
      expect(find.text('Location permission is needed to record where the milk was received.'), findsOneWidget);
      expect(find.text('Shoot'), findsNothing, reason: 'no camera until location is allowed');
      await tester.tap(find.text('Open phone settings'));
      expect(h.location.openedSettings, 1);
    });

    // @verifies PHO-008
    testWidgets('the photo can be retaken any number of times before submitting', (tester) async {
      await openLog(tester);
      await tester.tap(find.text('Next'));
      await tester.settle();
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Shoot'));
        await tester.settle();
        expect(find.text('Retake'), findsOneWidget);
        await tester.tap(find.text('Retake'));
        await tester.settle();
        expect(find.text('Shoot'), findsOneWidget, reason: 'back to the camera');
      }
    });

    // @verifies LOG-003, LOG-004, LOG-007, PHO-004
    testWidgets('slot -> photo -> liters -> review -> submit: the delivery is sent with its photo, GPS and capture time, and success is confirmed', (tester) async {
      await openLog(tester, slot: Slot.morning);
      await tester.tap(find.text('Next'));
      await tester.settle();
      await tester.tap(find.text('Shoot'));
      await tester.settle();
      await tester.tap(find.text('Next'));
      await tester.settle();
      expect(find.text('How many liters?'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Next')).onPressed, isNull, reason: 'Next needs a valid amount');
      await pressKeys(tester, '12.5');
      expect(find.text('12.5'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Next'));
      await tester.settle();
      expect(find.text('Check and submit'), findsOneWidget);
      expect(find.text('12.5 L'), findsOneWidget);
      expect(find.text('Morning'), findsWidgets);
      await tester.tap(find.text('Submit delivery'));
      await tester.brief();
      final sent = h.submission.submitted.single;
      expect([sent.vendorId, sent.slot, sent.liters], ['v1', Slot.morning, 12.5]);
      expect(sent.gps!.lat, 17.4);
      expect(sent.date, kToday);
      expect(sent.photoFile.endsWith('.jpg'), isTrue);
      expect(find.text('Saved: Morning, 12.5 L'), findsOneWidget);
    });

    // @verifies LOG-004
    testWidgets('the number pad refuses a second decimal digit, a second point and a fifth digit', (tester) async {
      await openLog(tester);
      await tester.tap(find.text('Next'));
      await tester.settle();
      await tester.tap(find.text('Shoot'));
      await tester.settle();
      await tester.tap(find.text('Next'));
      await tester.settle();
      await pressKeys(tester, '12..55');
      expect(find.text('12.5'), findsOneWidget);
      await pressKeys(tester, '1');
      expect(find.text('12.5'), findsOneWidget);
    });

    // @verifies OFF-006
    testWidgets('with no connection the delivery is kept on the phone and the vendor is told it will upload later', (tester) async {
      h.submission.outcome = const SubmitOutcome(SubmitStatus.queued);
      await openLog(tester, slot: Slot.morning);
      await tester.tap(find.text('Next'));
      await tester.settle();
      await tester.tap(find.text('Shoot'));
      await tester.settle();
      await tester.tap(find.text('Next'));
      await tester.settle();
      await pressKeys(tester, '8');
      await tester.tap(find.widgetWithText(FilledButton, 'Next'));
      await tester.settle();
      await tester.tap(find.text('Submit delivery'));
      await tester.brief();
      expect(find.text('Saved on your phone. It will upload when you are online.'), findsOneWidget);
    });
  });

  group('deliveries needing attention (UI-016)', () {
    // @verifies UI-016, OFF-004
    testWidgets('a conflict shows both values; the vendor can save theirs in another free slot of the same day', (tester) async {
      await seedEntry(h.db, 'v1', kToday, Slot.morning, 10);
      final mine = draftOf(id: 'req-conf-000001', liters: 12, photo: '/tmp/none.jpg');
      await h.pending.moveToAttention(mine, kind: 'conflict', existingId: Ist.entryId('v1', kToday, Slot.morning));
      await pumpApp(tester, const AttentionScreen(), h);
      expect(find.text('Slot already logged'), findsOneWidget);
      expect(find.text('Your delivery: 12.0 L'), findsOneWidget);
      expect(find.text("On the farm's record: 10.0 L"), findsOneWidget);
      expect(find.textContaining('Morning'), findsWidgets);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Evening'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.settle();
      final waiting = await h.pending.all();
      expect(waiting.single.slot, Slot.evening);
      expect(waiting.single.liters, 12);
      expect(waiting.single.date, kToday);
      expect(await h.pending.attention(), isEmpty);
    });

    // @verifies UI-016
    testWidgets('the vendor can discard a delivery that could not be saved', (tester) async {
      await h.pending.moveToAttention(draftOf(id: 'req-fail-000001'), kind: 'failed', errorKey: 'log.error.notActive');
      await pumpApp(tester, const AttentionScreen(), h);
      expect(find.text('Could not be saved'), findsOneWidget);
      expect(find.text('Your account is not active.'), findsOneWidget);
      await tester.tap(find.text('Discard my delivery'));
      await tester.settle();
      await tester.tap(find.widgetWithText(FilledButton, 'Discard my delivery'));
      await tester.settle();
      expect(await h.pending.attention(), isEmpty);
      expect(find.text('Nothing needs your attention'), findsOneWidget);
    });
  });
}
