// Verifies: GEN-003, NFR-009
// Test harness: the real repositories run against an in-memory Firestore; the network pieces are replaced by fakes.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:cr_dairy_farms/app.dart';
import 'package:cr_dairy_farms/auth/email_auth.dart';
import 'package:cr_dairy_farms/auth/phone_auth.dart';
import 'package:cr_dairy_farms/auth/session_controller.dart';
import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/core/strings.dart';
import 'package:cr_dairy_farms/data/api.dart';
import 'package:cr_dairy_farms/data/draft_entry.dart';
import 'package:cr_dairy_farms/data/models.dart';
import 'package:cr_dairy_farms/data/pending_store.dart';
import 'package:cr_dairy_farms/data/repositories.dart';
import 'package:cr_dairy_farms/data/submission_service.dart';
import 'package:cr_dairy_farms/data/sync_service.dart';
import 'package:cr_dairy_farms/media/location_service.dart';
import 'package:cr_dairy_farms/services.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoFunctions extends Fake implements FirebaseFunctions {}

/// Records every call to the server; [handler] supplies the answer, [failWith] makes the next calls fail.
class FakeApi extends Api {
  FakeApi() : super(_NoFunctions());

  final List<({String name, Map<String, dynamic> data})> calls = [];
  Map<String, dynamic> Function(String name, Map<String, dynamic> data)? handler;
  Object? failWith;

  Iterable<Map<String, dynamic>> called(String name) => calls.where((c) => c.name == name).map((c) => c.data);

  @override
  Future<Map<String, dynamic>> call(String name, [Map<String, dynamic> data = const {}]) async {
    calls.add((name: name, data: data));
    if (failWith != null) throw failWith!;
    return handler?.call(name, data) ?? <String, dynamic>{};
  }
}

class FakeUser extends Fake implements User {
  FakeUser(this.uid, [this.phoneNumber = '+919876543210']);

  @override
  final String uid;

  @override
  final String? phoneNumber;

  @override
  Future<String> getIdToken([bool forceRefresh = false]) async => 'token';
}

class FakeAuth extends Fake implements FirebaseAuth {
  final StreamController<User?> controller = StreamController<User?>.broadcast();
  int signOuts = 0;

  void emit(User? user) => controller.add(user);

  @override
  Stream<User?> authStateChanges() => controller.stream;

  @override
  Future<void> signOut() async {
    signOuts++;
    controller.add(null);
  }
}

class FakeStorage extends Fake implements FirebaseStorage {}

/// A phone-login gateway that never touches Firebase.
class FakeGateway implements PhoneAuthGateway {
  PhoneAuthFailure? failSend;
  PhoneAuthFailure? failConfirm;
  final List<String> sentTo = [];
  final List<String> codes = [];

  @override
  Future<void> sendCode({required String phoneE164, required void Function(String) onCodeSent, required void Function(PhoneAuthFailure) onFailed, required void Function() onAutoVerified}) async {
    sentTo.add(phoneE164);
    if (failSend != null) {
      onFailed(failSend!);
      return;
    }
    onCodeSent('verification-${sentTo.length}');
  }

  @override
  Future<void> confirmCode(String verificationId, String code) async {
    codes.add(code);
    if (failConfirm != null) throw failConfirm!;
  }

  @override
  Future<void> signOut() async {}
}

/// An e-mail sign-in that never touches Firebase; [failWith] makes the next sign-ins fail.
class FakeEmailGateway implements EmailAuthGateway {
  EmailAuthFailure? failWith;
  final List<({String email, String password})> attempts = [];

  @override
  Future<void> signIn(String email, String password) async {
    attempts.add((email: email, password: password));
    if (failWith != null) throw failWith!;
  }
}

class FakeLocation extends LocationService {
  LocationAccess access = LocationAccess.granted;
  Gps? fix = const Gps(lat: 17.4, lng: 78.4, accuracy: 9);
  int openedSettings = 0;

  @override
  Future<LocationAccess> ensureAccess() async => access;

  @override
  Future<Gps?> currentFix({Duration limit = LocationService.fixTimeout}) async => fix;

  @override
  Future<void> openAppSettings() async => openedSettings++;

  @override
  Future<void> openLocationSettings() async => openedSettings++;
}

/// Records what the vendor submits instead of uploading it.
class FakeSubmission extends SubmissionService {
  FakeSubmission(PendingStore pending, Api api)
      : super(api: api, storage: FakeStorage(), pending: pending, isOnline: () async => true);

  final List<DraftEntry> submitted = [];
  SubmitOutcome outcome = const SubmitOutcome(SubmitStatus.saved);

  @override
  Future<SubmitOutcome> submit(DraftEntry draft) async {
    submitted.add(draft);
    return outcome;
  }
}

/// A session whose state a test can set directly.
class TestSession extends SessionController {
  TestSession({required super.auth, required super.api, required super.vendors, required super.users});

  void become(SessionPhase next, {User? as, Vendor? vendor}) {
    user = as;
    this.vendor = vendor;
    phase = next;
    notifyListeners();
  }
}

class Harness {
  Harness._(this.db, this.api, this.auth, this.session, this.pending, this.submission, this.location, this.gateway, this.emailGateway, this.services);

  final FakeFirebaseFirestore db;
  final FakeApi api;
  final FakeAuth auth;
  final TestSession session;
  final InMemoryPendingStore pending;
  final FakeSubmission submission;
  final FakeLocation location;
  final FakeGateway gateway;
  final FakeEmailGateway emailGateway;
  final Services services;

  /// Signs in as a vendor ([vendor]) or the admin ([admin]) with the given phone number.
  void signInAs({String uid = 'v1', bool admin = false, SessionPhase phase = SessionPhase.active, Vendor? vendor, String phone = '+919876543210'}) {
    session.become(admin ? SessionPhase.admin : phase, as: FakeUser(uid, phone), vendor: vendor);
  }
}

Harness makeHarness() {
  final db = FakeFirebaseFirestore();
  final api = FakeApi();
  final auth = FakeAuth();
  final users = UserRepository(db);
  final vendors = VendorRepository(db);
  final session = TestSession(auth: auth, api: api, vendors: vendors, users: users);
  final pending = InMemoryPendingStore();
  final submission = FakeSubmission(pending, api);
  final location = FakeLocation();
  final gateway = FakeGateway();
  final emailGateway = FakeEmailGateway();
  final services = Services(
    auth: auth,
    api: api,
    users: users,
    vendors: vendors,
    entries: EntryRepository(db),
    totals: TotalsRepository(db),
    rates: RateRepository(db),
    settings: SettingsRepository(db),
    alerts: AlertRepository(db),
    audit: AuditRepository(db),
    phone: gateway,
    session: session,
    pending: pending,
    submission: submission,
    sync: SyncService(store: pending, attempt: (d) async => null, isOnline: () async => true, currentVendorId: () => session.uid),
    location: location,
    emailAuth: emailGateway,
  );
  return Harness._(db, api, auth, session, pending, submission, location, gateway, emailGateway, services);
}

/// Today in these tests: Wednesday 2 December 2026, 09:30 IST.
final DateTime kNow = DateTime.utc(2026, 12, 2, 4, 0);
const String kToday = '2026-12-02';
const String kMonth = '2026-12';

/// Starts a test from a fresh install with a fixed clock; call from setUp.
void freshInstall({String? language}) {
  SharedPreferences.setMockInitialValues(language == null ? {} : {'language': language});
  localeController.resetForTest();
  Ist.clock = () => kNow;
}

void resetClock() => Ist.clock = () => DateTime.now().toUtc();

/// Shows [screen] in the real app shell (theme, English/Telugu strings) using [h] as the app's services.
Future<void> pumpApp(WidgetTester tester, Widget screen, Harness h, {String? language}) async {
  svc = h.services;
  // A tall phone screen so whole lists are built (lazy lists only build what fits).
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(language == null ? {} : {'language': language});
  localeController.resetForTest();
  await localeController.restore();
  // Asset reads are real I/O: do them outside the test's fake clock so the app's strings are ready when it first builds.
  await tester.runAsync(() async {
    await AppStrings.load(const Locale('en'));
    await AppStrings.load(const Locale('te'));
  });
  await tester.pumpWidget(CrDairyApp(home: screen));
  await tester.settle();
  addTearDown(() async => tester.pumpWidget(const SizedBox.shrink()));
}

// ---- data helpers ---------------------------------------------------------------------------------------------------

Future<void> seedVendor(FakeFirebaseFirestore db, String uid, {String name = 'Ravi Kumar', String shop = 'Ravi Milk Centre', String status = 'active', String? reason, DateTime? createdAt, List<Map<String, dynamic>>? history}) {
  return db.collection('vendors').doc(uid).set({
    'name': name,
    'shopName': shop,
    'address': '12 Main Road, Hyderabad',
    'area': 'Kukatpally',
    'phone': '+91$uid',
    'status': status,
    'statusReason': reason,
    'statusHistory': history ?? [{'status': 'pending', 'reason': null, 'at': Timestamp.fromDate(createdAt ?? DateTime.utc(2026, 1, 1))}],
    'createdAt': Timestamp.fromDate(createdAt ?? DateTime.utc(2026, 1, 1)),
    'approvedAt': status == 'pending' ? null : Timestamp.fromDate(DateTime.utc(2026, 1, 2)),
  });
}

Vendor vendorOf(String uid, {String name = 'Ravi Kumar', String status = 'active', DateTime? createdAt, String? reason}) =>
    Vendor(uid: uid, name: name, shopName: '$name shop', address: '12 Main Road', area: 'Kukatpally', phone: '+91$uid', status: status, statusReason: reason, createdAt: createdAt ?? DateTime.utc(2026, 1, 1));

Future<void> seedEntry(FakeFirebaseFirestore db, String vendorId, String date, Slot slot, double liters,
    {bool voided = false, List<String> flags = const [], bool open = false, String enteredBy = 'vendor', int revision = 1, Map<String, double>? gps, String? note, String? photoPath = 'photos/x.jpg'}) {
  return db.collection('entries').doc(Ist.entryId(vendorId, date, slot)).set({
    'vendorId': vendorId,
    'date': date,
    'month': date.substring(0, 7),
    'slot': slot.name,
    'liters': liters,
    'photoPath': photoPath,
    'capturedAt': Timestamp.fromDate(DateTime.utc(2026, 12, 1, 4)),
    'receivedAt': Timestamp.fromDate(DateTime.utc(2026, 12, 1, 4, 1)),
    'gps': gps,
    'enteredBy': enteredBy,
    'note': note,
    'status': voided ? 'voided' : 'active',
    'voidReason': voided ? 'Entered by mistake' : null,
    'flags': flags,
    'editFlagOpen': open,
    'revision': revision,
  });
}

Future<void> seedMonthly(FakeFirebaseFirestore db, String vendorId, String month, {double liters = 0, int days = 0, int entries = 0, double? amount, int priced = 0, int unpriced = 0}) {
  return db.collection('monthlyTotals').doc('${vendorId}_$month').set({
    'vendorId': vendorId,
    'month': month,
    'liters': liters,
    'entryCount': entries,
    'daysLogged': days,
    'openFlags': 0,
    'amount': amount,
    'pricedEntries': priced,
    'unpricedEntries': unpriced,
  });
}

DraftEntry draftOf({String id = 'req-test-000001', String vendor = 'v1', Slot slot = Slot.morning, double liters = 12, String date = kToday, String photo = '/tmp/none.jpg'}) => DraftEntry(
      clientRequestId: id,
      vendorId: vendor,
      slot: slot,
      liters: liters,
      photoFile: photo,
      capturedAt: DateTime.parse('${date}T04:00:00Z'),
      gps: null,
      revision: 1,
    );

extension RealSettle on WidgetTester {
  /// pumpAndSettle that also lets real I/O (asset reads, in-memory Firestore streams) finish between frames.
  Future<void> settle() async {
    for (var i = 0; i < 3; i++) {
      await runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      try {
        await pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));
      } catch (_) {
        // Something keeps animating (a spinner or a camera preview): the screen is as settled as it will get.
      }
    }
  }

  /// Lets pending real I/O finish and shows the first frames only, so a short-lived message (a snack bar) is still on screen.
  Future<void> brief() async {
    await runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await pump();
    await pump(const Duration(milliseconds: 400));
  }

  /// pumpWidget for tests that build the app without the harness: reads the translation files first (real I/O).
  Future<void> pumpFresh(Widget widget) async {
    await runAsync(() async {
      await AppStrings.load(const Locale('en'));
      await AppStrings.load(const Locale('te'));
    });
    await pumpWidget(widget);
  }
}

/// The connectivity plugin has no phone under test: answer "on Wi-Fi" and accept stream subscriptions.
void mockConnectivity() {
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/connectivity'), (call) async => call.method == 'check' ? <String>['wifi'] : null);
  messenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/connectivity_status'), (call) async => null);
}
