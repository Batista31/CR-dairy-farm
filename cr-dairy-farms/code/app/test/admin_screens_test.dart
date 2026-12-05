// Verifies: UI-020, ADB-001, UI-021, VMG-001, UI-022, VMG-002, VMG-003, VMG-004, REG-004, REG-005, REG-006, UI-023, UI-024, EDT-005, EDT-006, UI-025, ADB-004, ADB-006, UI-026, ADB-005, UI-027, NTF-003, NTF-004, NTF-008, NTF-009, UI-029, SET-001, SET-002, UI-030, VMG-005, UI-032, EDT-003, LOG-009, PHO-004, UI-028, RPT-001, RPT-005, CHT-003, CHT-004, ADB-002, ADB-007, PRC-001, PRC-004, UI-031, VMG-007, ADB-003
import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/data/models.dart';
import 'package:cr_dairy_farms/screens/admin/admin_home_screen.dart';
import 'package:cr_dairy_farms/screens/admin/admin_settings_section.dart';
import 'package:cr_dairy_farms/screens/admin/alerts_screen.dart';
import 'package:cr_dairy_farms/screens/admin/approvals_screen.dart';
import 'package:cr_dairy_farms/screens/admin/audit_screen.dart';
import 'package:cr_dairy_farms/screens/admin/daily_screen.dart';
import 'package:cr_dairy_farms/screens/admin/edits_review_screen.dart';
import 'package:cr_dairy_farms/screens/admin/log_on_behalf_screen.dart';
import 'package:cr_dairy_farms/screens/admin/missed_slots_screen.dart';
import 'package:cr_dairy_farms/screens/admin/monthly_table_screen.dart';
import 'package:cr_dairy_farms/screens/admin/rate_section.dart';
import 'package:cr_dairy_farms/screens/admin/reports_screen.dart';
import 'package:cr_dairy_farms/screens/admin/vendor_detail_screen.dart';
import 'package:cr_dairy_farms/screens/admin/vendors_screen.dart';
import 'package:cr_dairy_farms/screens/common/entry_detail_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

void main() {
  late Harness h;

  setUp(() {
    freshInstall();
    h = makeHarness();
    h.signInAs(uid: 'adminUid', admin: true, phone: '+919000000001');
  });
  tearDown(resetClock);

  Future<void> seedFarm() async {
    await seedVendor(h.db, 'a', name: 'Anita Rao', shop: 'Anita Dairy');
    await seedVendor(h.db, 'r', name: 'Ravi Kumar', shop: 'Ravi Milk Centre');
    await seedVendor(h.db, 'p', name: 'Pending Person', shop: 'New Shop', status: 'pending', createdAt: DateTime.utc(2026, 12, 1, 8));
    await seedVendor(h.db, 'd', name: 'Suresh Old', shop: 'Sai Tea Stall', status: 'deactivated');
  }

  group('admin home (UI-020)', () {
    // @verifies UI-020, ADB-001
    testWidgets('shows today\'s total, month to date, active vendors, Morning+Evening logged out of expected, and the approvals badge', (tester) async {
      await seedFarm();
      await h.db.collection('farmDaily').doc(kToday).set({'date': kToday, 'month': kMonth, 'liters': 480.5, 'entryCount': 3, 'vendorsLogged': 2});
      await h.db.collection('farmMonthly').doc(kMonth).set({'month': kMonth, 'liters': 1250.5, 'entryCount': 40});
      await seedEntry(h.db, 'a', kToday, Slot.morning, 100);
      await seedEntry(h.db, 'r', kToday, Slot.morning, 50);
      await seedEntry(h.db, 'r', kToday, Slot.extra1, 5);
      await pumpApp(tester, const AdminHomeScreen(), h);
      expect(find.text('480.5 L'), findsOneWidget);
      expect(find.text('1250.5 L'), findsOneWidget);
      expect(find.text('2'), findsWidgets, reason: 'two active vendors');
      expect(find.text('2 / 4'), findsOneWidget, reason: '2 of 4 expected Morning+Evening deliveries; the extra slot and the deactivated vendor do not count');
      expect(find.text('Sign-up approvals'), findsOneWidget);
      expect(find.byType(Badge), findsWidgets);
    });

    // @verifies ADB-001
    testWidgets('the tiles open the lists they stand for', (tester) async {
      await seedFarm();
      await pumpApp(tester, const AdminHomeScreen(), h);
      await tester.tap(find.text('Sign-up approvals'));
      await tester.settle();
      expect(find.byType(ApprovalsScreen), findsOneWidget);
    });

    // @verifies CHT-003, CHT-004
    testWidgets('shows the farm per-day chart and the vendor comparison, highest first, in liters', (tester) async {
      await seedFarm();
      await seedMonthly(h.db, 'a', kMonth, liters: 300, days: 5, entries: 10);
      await seedMonthly(h.db, 'r', kMonth, liters: 120, days: 3, entries: 6);
      await pumpApp(tester, const AdminHomeScreen(), h);
      await tester.scrollUntilVisible(find.text('Liters per vendor this month'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Farm total per day'), findsOneWidget);
      expect(find.text('300.0 L'), findsWidgets);
      expect(tester.getTopLeft(find.text('Anita Rao')).dy, lessThan(tester.getTopLeft(find.text('Ravi Kumar')).dy));
      expect(find.textContaining('₹'), findsNothing);
    });
  });

  group('vendors (UI-021)', () {
    // @verifies UI-021, VMG-001
    testWidgets('lists every vendor with status and this month\'s liters; filters and search narrow the list', (tester) async {
      await seedFarm();
      await seedMonthly(h.db, 'a', kMonth, liters: 99.5, days: 2, entries: 4);
      await pumpApp(tester, const VendorsScreen(), h);
      expect(find.text('Anita Rao'), findsOneWidget);
      expect(find.text('99.5 L'), findsOneWidget);
      expect(find.text('Pending Person'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
      await tester.settle();
      expect(find.text('Pending Person'), findsOneWidget);
      expect(find.text('Anita Rao'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.enterText(find.byType(TextField), 'tea stall');
      await tester.settle();
      expect(find.text('Suresh Old'), findsOneWidget);
      expect(find.text('Anita Rao'), findsNothing);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.settle();
      expect(find.text('No vendors found'), findsOneWidget);
    });
  });

  group('vendor page (UI-022)', () {
    // @verifies UI-022, ADB-003
    testWidgets('shows the profile, status history with earlier rejection reasons, and a day-by-day grid for the month', (tester) async {
      await seedVendor(h.db, 'r', history: [
        {'status': 'pending', 'reason': null, 'at': Timestamp.fromDate(DateTime.utc(2026, 1, 1))},
        {'status': 'rejected', 'reason': 'Address unclear', 'at': Timestamp.fromDate(DateTime.utc(2026, 1, 2))},
        {'status': 'pending', 'reason': null, 'at': Timestamp.fromDate(DateTime.utc(2026, 1, 3))},
        {'status': 'active', 'reason': null, 'at': Timestamp.fromDate(DateTime.utc(2026, 1, 4))},
      ]);
      await seedEntry(h.db, 'r', '2026-12-01', Slot.morning, 10);
      await seedEntry(h.db, 'r', '2026-12-01', Slot.evening, 5.5);
      await pumpApp(tester, const VendorDetailScreen(vendorId: 'r'), h);
      expect(find.text('Ravi Kumar'), findsWidgets);
      expect(find.text('+91r'), findsOneWidget);
      await tester.scrollUntilVisible(find.textContaining('Address unclear'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.textContaining('Address unclear'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('10.0'), -300, scrollable: find.byType(Scrollable).first);
      expect(find.text('15.5'), findsWidgets);
    });

    // @verifies VMG-003
    testWidgets('deactivating asks for confirmation, takes an optional reason and calls the server', (tester) async {
      await seedVendor(h.db, 'r');
      await pumpApp(tester, const VendorDetailScreen(vendorId: 'r'), h);
      await tester.scrollUntilVisible(find.text('Deactivate vendor'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Deactivate vendor'));
      await tester.settle();
      expect(find.text('Deactivate Ravi Kumar?'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Unpaid bills');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Deactivate vendor'));
      await tester.settle();
      final call = h.api.called('reviewVendor').single;
      expect([call['vendorId'], call['action'], call['reason']], ['r', 'deactivate', 'Unpaid bills']);
    });

    // @verifies VMG-004
    testWidgets('a deactivated vendor can be reactivated', (tester) async {
      await seedVendor(h.db, 'd', status: 'deactivated');
      await pumpApp(tester, const VendorDetailScreen(vendorId: 'd'), h);
      await tester.scrollUntilVisible(find.text('Reactivate vendor'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Reactivate vendor'));
      await tester.settle();
      expect(h.api.called('reviewVendor').single['action'], 'reactivate');
    });

    // @verifies VMG-002
    testWidgets('editing the profile checks the lengths and never offers to change the phone number', (tester) async {
      await seedVendor(h.db, 'r');
      await pumpApp(tester, const VendorDetailScreen(vendorId: 'r'), h);
      await tester.tap(find.text('Edit profile'));
      await tester.settle();
      expect(tester.widget<TextField>(find.widgetWithText(TextField, '+91r')).enabled, isFalse);
      expect(find.text("The phone number is the vendor's login and cannot be changed."), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Your full name'), 'R');
      await tester.tap(find.text('Save'));
      await tester.settle();
      expect(find.text('Enter 2 to 60 characters'), findsOneWidget);
      expect(h.api.called('editVendorProfile'), isEmpty);
      await tester.enterText(find.widgetWithText(TextField, 'Your full name'), 'Ravi K');
      await tester.tap(find.text('Save'));
      await tester.settle();
      final sent = h.api.called('editVendorProfile').single;
      expect([sent['vendorId'], sent['name']], ['r', 'Ravi K']);
      expect(sent.containsKey('phone'), isFalse);
    });

    // @verifies VMG-005
    testWidgets('the admin can log a delivery for the vendor from their page', (tester) async {
      await seedVendor(h.db, 'r');
      await pumpApp(tester, const VendorDetailScreen(vendorId: 'r'), h);
      await tester.scrollUntilVisible(find.text('Log for a vendor'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Log for a vendor'));
      await tester.settle();
      expect(find.byType(LogOnBehalfScreen), findsOneWidget);
    });

    // @verifies PRC-001, PRC-004
    testWidgets('the rate section shows the price history and offers Set price and Stop pricing', (tester) async {
      await seedVendor(h.db, 'r');
      await h.db.collection('rates').doc('r').collection('history').doc('x1').set({'ratePerLiter': 50.0, 'effectiveFrom': '2026-11-01', 'effectiveTo': '2026-11-30'});
      await h.db.collection('rates').doc('r').collection('history').doc('x2').set({'ratePerLiter': 55.5, 'effectiveFrom': '2026-12-01', 'effectiveTo': null});
      await pumpApp(tester, Scaffold(body: SingleChildScrollView(child: RateSection(vendor: vendorOf('r')))), h);
      expect(find.text('₹55.50 per liter'), findsOneWidget);
      expect(find.text('₹50.00 per liter'), findsOneWidget);
      expect(find.text('Set price'), findsOneWidget);
      expect(find.text('Stop pricing'), findsOneWidget);
      await tester.tap(find.text('Set price'));
      await tester.settle();
      await tester.enterText(find.byType(TextField), '45.123');
      await tester.pump();
      expect(find.text('Enter a price above 0 with at most 2 decimals'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '60');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.settle();
      final sent = h.api.called('setRate').single;
      expect([sent['vendorId'], sent['ratePerLiter'], sent['effectiveFrom']], ['r', 60.0, kToday]);
    });
  });

  group('approvals (UI-023)', () {
    // @verifies UI-023, REG-004
    testWidgets('pending sign-ups are listed oldest first with their details', (tester) async {
      await seedVendor(h.db, 'p1', name: 'Second Person', status: 'pending', createdAt: DateTime.utc(2026, 12, 1, 12));
      await seedVendor(h.db, 'p2', name: 'First Person', status: 'pending', createdAt: DateTime.utc(2026, 12, 1, 8));
      await seedVendor(h.db, 'ok', name: 'Already Active');
      await pumpApp(tester, const ApprovalsScreen(), h);
      expect(find.text('Already Active'), findsNothing);
      expect(tester.getTopLeft(find.text('First Person')).dy, lessThan(tester.getTopLeft(find.text('Second Person')).dy));
      expect(find.text('12 Main Road, Hyderabad'), findsNWidgets(2));
      expect(find.textContaining('Signed up 1 Dec 2026'), findsNWidgets(2));
    });

    // @verifies REG-005
    testWidgets('Approve calls the server for that vendor', (tester) async {
      await seedVendor(h.db, 'p1', name: 'First Person', status: 'pending');
      await pumpApp(tester, const ApprovalsScreen(), h);
      await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
      await tester.settle();
      final sent = h.api.called('reviewVendor').single;
      expect([sent['vendorId'], sent['action']], ['p1', 'approve']);
    });

    // @verifies REG-006
    testWidgets('Reject stays disabled until a reason of at least 5 characters is typed, then sends it', (tester) async {
      await seedVendor(h.db, 'p1', name: 'First Person', status: 'pending');
      await pumpApp(tester, const ApprovalsScreen(), h);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Reject'));
      await tester.settle();
      FilledButton rejectButton() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Reject'));
      expect(rejectButton().onPressed, isNull);
      await tester.enterText(find.byType(TextField).last, 'bad');
      await tester.pump();
      expect(rejectButton().onPressed, isNull);
      await tester.enterText(find.byType(TextField).last, 'Address unclear');
      await tester.pump();
      expect(rejectButton().onPressed, isNotNull);
      await tester.tap(find.widgetWithText(FilledButton, 'Reject'));
      await tester.settle();
      final sent = h.api.called('reviewVendor').single;
      expect([sent['action'], sent['reason']], ['reject', 'Address unclear']);
    });

    // @verifies REG-004
    testWidgets('with nobody waiting it says so', (tester) async {
      await pumpApp(tester, const ApprovalsScreen(), h);
      expect(find.text('No sign-ups waiting'), findsOneWidget);
    });
  });

  group('edits to review (UI-024)', () {
    Future<void> seedEdit() async {
      await seedEntry(h.db, 'r', kToday, Slot.morning, 12, flags: ['edited'], open: true, revision: 2);
      await h.db.collection('entries').doc(Ist.entryId('r', kToday, Slot.morning)).collection('revisions').doc('2').set({
        'n': 2,
        'action': 'edit',
        'byRole': 'vendor',
        'before': {'liters': 10, 'photoPath': null},
        'after': {'liters': 12, 'photoPath': null},
        'reason': 'Measured again',
        'at': Timestamp.fromDate(DateTime.utc(2026, 12, 2, 3)),
      });
    }

    // @verifies UI-024, EDT-005
    testWidgets('shows the old and the new liters and the vendor\'s reason', (tester) async {
      await seedVendor(h.db, 'r');
      await seedEdit();
      await pumpApp(tester, const EditsReviewScreen(), h);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('10.0 L'), findsOneWidget);
      expect(find.text('12.0 L'), findsOneWidget);
      expect(find.text('Reason: Measured again'), findsOneWidget);
    });

    // @verifies EDT-006
    testWidgets('Mark reviewed calls the server; an entry with no open flag is not listed', (tester) async {
      await seedVendor(h.db, 'r');
      await seedEdit();
      await seedEntry(h.db, 'r', kToday, Slot.evening, 4, flags: ['edited'], open: false);
      await pumpApp(tester, const EditsReviewScreen(), h);
      expect(find.text('Mark reviewed'), findsOneWidget);
      await tester.tap(find.text('Mark reviewed'));
      await tester.settle();
      expect(h.api.called('markEditReviewed').single['entryId'], Ist.entryId('r', kToday, Slot.morning));
    });

    // @verifies EDT-006
    testWidgets('with nothing to review it says so', (tester) async {
      await pumpApp(tester, const EditsReviewScreen(), h);
      expect(find.text('No edits waiting for review'), findsOneWidget);
    });
  });

  group('daily view (UI-025)', () {
    // @verifies UI-025, ADB-004
    testWidgets('shows every vendor with per-slot liters, the day total, and "—" for vendors without entries', (tester) async {
      await seedFarm();
      await seedEntry(h.db, 'a', kToday, Slot.morning, 10);
      await seedEntry(h.db, 'a', kToday, Slot.evening, 5.5);
      await pumpApp(tester, const DailyScreen(), h);
      expect(find.text('Anita Rao'), findsOneWidget);
      expect(find.text('15.5 L'), findsWidgets);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('—'), findsWidgets);
      expect(find.text('Suresh Old'), findsNothing, reason: 'deactivated and nothing that day');
      expect(find.text('Pending Person'), findsNothing);
    });

    // @verifies ADB-006
    testWidgets('filtering by a flag keeps only vendors with such an entry', (tester) async {
      await seedFarm();
      await seedEntry(h.db, 'a', kToday, Slot.morning, 10, flags: ['gps_unavailable']);
      await seedEntry(h.db, 'r', kToday, Slot.morning, 7);
      await pumpApp(tester, const DailyScreen(), h);
      await tester.tap(find.widgetWithText(ChoiceChip, 'GPS unavailable'));
      await tester.settle();
      expect(find.text('Anita Rao'), findsOneWidget);
      expect(find.text('Ravi Kumar'), findsNothing);
    });

    // @verifies UI-025
    testWidgets('the arrows move to the previous day; there is no later day than today', (tester) async {
      await seedFarm();
      await seedEntry(h.db, 'a', '2026-12-01', Slot.morning, 3);
      await pumpApp(tester, const DailyScreen(), h);
      expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right)).onPressed, isNull);
      await tester.tap(find.widgetWithIcon(IconButton, Icons.chevron_left));
      await tester.settle();
      expect(find.text('1 Dec 2026'), findsOneWidget);
      expect(find.text('3.0 L'), findsWidgets);
    });
  });

  group('monthly table (ADB-002)', () {
    // @verifies ADB-002, ADB-007, PRC-003
    testWidgets('lists vendors with totals, days, entries, last entry and flags; money only for fully priced vendors; a grand total', (tester) async {
      await seedFarm();
      await seedMonthly(h.db, 'a', kMonth, liters: 200, days: 10, entries: 20, amount: 10000, priced: 20);
      await seedMonthly(h.db, 'r', kMonth, liters: 100.5, days: 5, entries: 8, priced: 4, unpriced: 4);
      await pumpApp(tester, const MonthlyTableScreen(), h);
      expect(find.text('200.0 L'), findsOneWidget);
      expect(find.text('₹10000.00'), findsOneWidget);
      expect(find.text('100.5 L'), findsOneWidget);
      expect(find.textContaining('10 days'), findsOneWidget);
      expect(find.textContaining('20 entries'), findsOneWidget);
      expect(find.textContaining('Rate missing for some days'), findsOneWidget);
      expect(find.text('300.5 L'), findsOneWidget, reason: 'grand total');
      expect(tester.getTopLeft(find.text('Anita Rao')).dy, lessThan(tester.getTopLeft(find.text('Ravi Kumar')).dy), reason: 'highest liters first');
    });
  });

  group('missed deliveries (UI-026)', () {
    // @verifies UI-026, ADB-005
    testWidgets('lists active vendors with a missing Morning or Evening; a slot logged later drops off the list', (tester) async {
      await seedFarm();
      await seedEntry(h.db, 'a', kToday, Slot.morning, 10);
      await seedEntry(h.db, 'a', kToday, Slot.evening, 5);
      await pumpApp(tester, const MissedSlotsScreen(), h);
      expect(find.text('Anita Rao'), findsNothing);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.textContaining('Morning, Evening'), findsOneWidget);
      await seedEntry(h.db, 'r', kToday, Slot.morning, 4);
      await tester.settle();
      expect(find.textContaining('Morning, Evening'), findsNothing);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('Suresh Old'), findsNothing);
    });

    // @verifies ADB-005
    testWidgets('can switch to yesterday, and "Log for vendor" opens the form for that vendor and day', (tester) async {
      await seedFarm();
      await pumpApp(tester, const MissedSlotsScreen(), h);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Yesterday'));
      await tester.settle();
      expect(find.text('Anita Rao'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Log for vendor').first);
      await tester.settle();
      expect(find.byType(LogOnBehalfScreen), findsOneWidget);
      expect(find.text('1 Dec 2026'), findsOneWidget);
    });

    // @verifies ADB-005
    testWidgets('with nothing missed it says so', (tester) async {
      await pumpApp(tester, const MissedSlotsScreen(), h);
      expect(find.text('Nothing missed'), findsOneWidget);
    });
  });

  group('alert centre (UI-027)', () {
    Future<void> seedAlerts() async {
      await h.db.collection('alerts').add({'type': 'new_signup', 'payload': {'name': 'Ravi Kumar', 'shop': 'Ravi Milk Centre'}, 'read': false, 'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 2, 3))});
      await h.db.collection('alerts').add({'type': 'vendor_edit', 'entryId': 'r_20261202_morning', 'payload': {'name': 'Ravi Kumar', 'date': kToday, 'slot': 'morning', 'before': 10, 'after': 12}, 'read': true, 'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 2, 2))});
      await h.db.collection('alerts').add({'type': 'missed_digest', 'payload': {'date': '2026-12-01', 'count': 3, 'vendors': 2}, 'read': false, 'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 2, 1))});
      await h.db.collection('alerts').add({'type': 'sync_conflict', 'entryId': 'r_20261202_morning', 'payload': {'name': 'Ravi Kumar', 'date': kToday, 'slot': 'morning'}, 'read': false, 'createdAt': Timestamp.fromDate(DateTime.utc(2026, 12, 2))});
    }

    // @verifies UI-027, NTF-003, NTF-004, NTF-005, NTF-006, NTF-008
    testWidgets('every kind of alert is shown in plain words, newest first', (tester) async {
      await seedAlerts();
      await pumpApp(tester, const AlertsScreen(), h);
      expect(find.text('New vendor sign-up'), findsOneWidget);
      expect(find.textContaining('Ravi Kumar (Ravi Milk Centre) is waiting for approval.'), findsOneWidget);
      expect(find.text('Vendor edited an entry'), findsOneWidget);
      expect(find.textContaining('2 Dec 2026 Morning changed from 10.0 L to 12.0 L'), findsOneWidget);
      expect(find.text('Missed deliveries'), findsOneWidget);
      expect(find.textContaining('3 not logged on 1 Dec 2026 (2 vendors)'), findsOneWidget);
      expect(find.text('Upload conflict'), findsOneWidget);
      expect(tester.getTopLeft(find.text('New vendor sign-up')).dy, lessThan(tester.getTopLeft(find.text('Vendor edited an entry')).dy));
    });

    // @verifies NTF-008
    testWidgets('tapping an alert marks it read; "Mark all read" clears the rest', (tester) async {
      await seedAlerts();
      await pumpApp(tester, const AlertsScreen(), h);
      expect(await h.services.alerts.watchUnreadCount().first, 3);
      await tester.tap(find.text('New vendor sign-up'));
      await tester.settle();
      expect(await h.services.alerts.watchUnreadCount().first, 2);
      await tester.pageBack(); // the alert opened the screen it is about
      await tester.settle();
      await tester.tap(find.text('Mark all read'));
      await tester.settle();
      expect(await h.services.alerts.watchUnreadCount().first, 0);
    });

    // @verifies NTF-009
    testWidgets('each alert leads to the screen it is about', (tester) async {
      await seedAlerts();
      await pumpApp(tester, const AlertsScreen(), h);
      expect(alertRoute(AlertItemFor('new_signup')), 'admin/approvals');
      expect(alertRoute(AlertItemFor('vendor_edit', entryId: 'x_1')), 'admin/entry/x_1');
      expect(alertRoute(AlertItemFor('sync_conflict', entryId: 'x_2')), 'admin/entry/x_2');
      expect(alertRoute(AlertItemFor('missed_digest')), 'admin/missed');
    });

    // @verifies NTF-008
    testWidgets('with no alerts it says so', (tester) async {
      await pumpApp(tester, const AlertsScreen(), h);
      expect(find.text('No alerts yet'), findsOneWidget);
    });
  });

  group('admin settings (UI-029)', () {
    Widget section() => const Scaffold(body: SingleChildScrollView(child: AdminSettingsSection()));

    // @verifies UI-029, SET-001
    testWidgets('shows the defaults 09:00, 20:00 and 23:59 (IST) and saves what the admin sets', (tester) async {
      await pumpApp(tester, section(), h);
      expect(find.text('09:00 IST'), findsOneWidget);
      expect(find.text('20:00 IST'), findsOneWidget);
      expect(find.text('23:59 IST'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.settle();
      final sent = h.api.called('updateSettings').single;
      expect([sent['morningReminder'], sent['eveningReminder'], sent['missedCutoff'], sent['remindersEnabled']], ['09:00', '20:00', '23:59', true]);
    });

    // @verifies SET-002
    testWidgets('one switch turns all vendor reminders off', (tester) async {
      await pumpApp(tester, section(), h);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.settle();
      expect(h.api.called('updateSettings').single['remindersEnabled'], isFalse);
    });

    // @verifies SET-001
    testWidgets('saved settings are shown again on the next visit', (tester) async {
      await h.db.collection('settings').doc('app').set({'morningReminder': '08:30', 'eveningReminder': '19:30', 'missedCutoff': '22:00', 'remindersEnabled': false});
      await pumpApp(tester, section(), h);
      expect(find.text('08:30 IST'), findsOneWidget);
      expect(find.text('22:00 IST'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
    });
  });

  group('log for a vendor (UI-030)', () {
    // @verifies UI-030, VMG-005
    testWidgets('needs a slot, valid liters and a note of at least 5 characters, then sends everything to the server', (tester) async {
      await seedVendor(h.db, 'r');
      await pumpApp(tester, LogOnBehalfScreen(vendor: vendorOf('r')), h);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).onPressed, isNull, reason: 'no slot chosen yet');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Evening'));
      await tester.pump();
      await tester.enterText(find.widgetWithText(TextField, 'Liters received'), '7.5');
      await tester.enterText(find.widgetWithText(TextField, 'Why are you logging this? (required)'), 'abc');
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.settle();
      expect(h.api.called('adminCreateEntry'), isEmpty);
      await tester.enterText(find.widgetWithText(TextField, 'Why are you logging this? (required)'), 'Vendor had no signal');
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.settle();
      final sent = h.api.called('adminCreateEntry').single;
      expect([sent['vendorId'], sent['date'], sent['slot'], sent['liters'], sent['note']], ['r', kToday, 'evening', 7.5, 'Vendor had no signal']);
      expect(sent.containsKey('photoPath'), isFalse, reason: 'the photo is optional');
    });

    // @verifies VMG-005
    testWidgets('a slot already logged that day cannot be chosen', (tester) async {
      await seedVendor(h.db, 'r');
      await seedEntry(h.db, 'r', kToday, Slot.morning, 5);
      await pumpApp(tester, LogOnBehalfScreen(vendor: vendorOf('r')), h);
      expect(find.widgetWithText(ChoiceChip, 'Morning'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Evening'), findsOneWidget);
    });
  });

  group('entry page for the admin (UI-032)', () {
    // @verifies UI-032, PHO-004
    testWidgets('shows the GPS position with a map link, the flags, and the actions Edit and Void', (tester) async {
      await seedEntry(h.db, 'r', kToday, Slot.morning, 12.5, flags: ['gps_unavailable', 'late_sync'], gps: {'lat': 17.40012, 'lng': 78.40034, 'accuracy': 8});
      await pumpApp(tester, EntryDetailScreen(entryId: Ist.entryId('r', kToday, Slot.morning)), h);
      expect(find.text('17.40012, 78.40034  (±8 m)'), findsOneWidget);
      expect(find.text('View on map'), findsOneWidget);
      expect(find.text('GPS unavailable'), findsOneWidget);
      expect(find.text('Late upload'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Cancel (void) this entry'), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Edit'), findsOneWidget);
    });

    // @verifies LOG-009, EDT-003
    testWidgets('voiding needs a reason of at least 5 characters and calls the server', (tester) async {
      await seedEntry(h.db, 'r', kToday, Slot.morning, 12.5);
      await pumpApp(tester, EntryDetailScreen(entryId: Ist.entryId('r', kToday, Slot.morning)), h);
      await tester.scrollUntilVisible(find.text('Cancel (void) this entry'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Cancel (void) this entry'));
      await tester.settle();
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Cancel (void) this entry')).onPressed, isNull);
      await tester.enterText(find.byType(TextField).last, 'Entered by mistake');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Cancel (void) this entry'));
      await tester.settle();
      final sent = h.api.called('voidEntry').single;
      expect([sent['entryId'], sent['reason']], [Ist.entryId('r', kToday, Slot.morning), 'Entered by mistake']);
    });

    // @verifies EDT-006
    testWidgets('an entry waiting for review offers "Mark reviewed"', (tester) async {
      await seedEntry(h.db, 'r', kToday, Slot.morning, 12.5, flags: ['edited'], open: true);
      await pumpApp(tester, EntryDetailScreen(entryId: Ist.entryId('r', kToday, Slot.morning)), h);
      expect(find.text('Edited – needs review'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Mark reviewed'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Mark reviewed'));
      await tester.settle();
      expect(h.api.called('markEditReviewed'), hasLength(1));
    });
  });

  group('audit log (UI-031)', () {
    // @verifies UI-031, VMG-007
    testWidgets('lists the admin\'s actions newest first, with what changed', (tester) async {
      await h.db.collection('auditLog').add({'action': 'edit_profile', 'targetType': 'vendor', 'targetId': 'r', 'vendorId': 'r', 'before': {'name': 'Ravi'}, 'after': {'name': 'Ravi K'}, 'at': Timestamp.fromDate(DateTime.utc(2026, 12, 2, 3))});
      await h.db.collection('auditLog').add({'action': 'approve', 'targetType': 'vendor', 'targetId': 'r', 'vendorId': 'r', 'before': {'status': 'pending'}, 'after': {'status': 'active'}, 'at': Timestamp.fromDate(DateTime.utc(2026, 12, 1, 3))});
      await h.db.collection('auditLog').add({'action': 'approve', 'targetType': 'vendor', 'targetId': 'other', 'vendorId': 'other', 'at': Timestamp.fromDate(DateTime.utc(2026, 11, 1))});
      await pumpApp(tester, const AuditScreen(vendorId: 'r'), h);
      expect(find.text('Edited profile'), findsOneWidget);
      expect(find.textContaining('name: Ravi → Ravi K'), findsOneWidget);
      expect(find.text('Approved sign-up'), findsOneWidget);
      expect(find.textContaining('status: pending → active'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Edited profile')).dy, lessThan(tester.getTopLeft(find.text('Approved sign-up')).dy));
    });
  });

  group('reports (UI-028)', () {
    // @verifies UI-028, RPT-001
    testWidgets('a monthly summary is requested for the chosen month, as PDF, in the current language', (tester) async {
      h.api.handler = (name, data) => {'fileName': 'CRDairy_Monthly_2026-12.pdf', 'contentType': 'application/pdf', 'base64': 'JVBERi0='};
      await pumpApp(tester, const ReportsScreen(), h);
      await tester.tap(find.text('Create and share'));
      await tester.settle();
      final sent = h.api.called('generateReport').single;
      expect([sent['type'], sent['month'], sent['format'], sent['lang']], ['monthly', kMonth, 'pdf', 'en']);
    });

    // @verifies RPT-005
    testWidgets('the vendor report needs a vendor first, and Excel can be chosen', (tester) async {
      await seedFarm();
      await pumpApp(tester, const ReportsScreen(), h);
      await tester.tap(find.text('One vendor, day by day'));
      await tester.settle();
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Create and share')).onPressed, isNull);
      await tester.tap(find.text('Excel file'));
      await tester.pump();
      await tester.tap(find.byWidgetPredicate((w) => w is DropdownButtonFormField));
      await tester.settle();
      await tester.tap(find.textContaining('Anita Rao').last);
      await tester.settle();
      await tester.scrollUntilVisible(find.text('Create and share'), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Create and share'));
      await tester.settle();
      final sent = h.api.called('generateReport').single;
      expect([sent['type'], sent['format'], sent['vendorId']], ['vendor', 'xlsx', 'a']);
    });
  });
}

/// An alert with only the fields the route depends on.
// ignore: non_constant_identifier_names
AlertItem AlertItemFor(String type, {String? entryId}) => AlertItem(id: 'x', type: type, entryId: entryId, read: false);
