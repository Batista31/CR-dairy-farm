// Implements: GEN-003, OFF-002, OFF-006, AUTH-009
// The app's shared services: Firebase access, repositories and the signed-in session, created once at start-up.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'auth/email_auth.dart';
import 'auth/phone_auth.dart';
import 'auth/session_controller.dart';
import 'data/api.dart';
import 'data/pending_store.dart';
import 'data/repositories.dart';
import 'data/submission_service.dart';
import 'data/sync_service.dart';
import 'media/location_service.dart';

/// True when the phone has some kind of connection (it may still be too weak to upload).
// @req OFF-002
Future<bool> deviceIsOnline() async {
  final r = await Connectivity().checkConnectivity();
  return r.isNotEmpty && !r.every((c) => c == ConnectivityResult.none);
}

// @req GEN-003
class Services {
  Services({
    required this.auth,
    required this.api,
    required this.users,
    required this.vendors,
    required this.entries,
    required this.totals,
    required this.rates,
    required this.settings,
    required this.alerts,
    required this.audit,
    required this.phone,
    required this.session,
    required this.pending,
    required this.submission,
    required this.sync,
    required this.location,
    EmailAuthGateway? emailAuth,
  }) : emailAuth = emailAuth ?? FirebaseEmailAuthGateway(auth);

  /// [pending] is the on-phone queue (a [FilePendingStore] in the app, so it survives restarts).
  factory Services.live({required PendingStore pending}) {
    final auth = FirebaseAuth.instance;
    final db = FirebaseFirestore.instance;
    final api = Api.instance();
    final users = UserRepository(db);
    final vendors = VendorRepository(db);
    final session = SessionController(auth: auth, api: api, vendors: vendors, users: users);
    final submission = SubmissionService(api: api, storage: FirebaseStorage.instance, pending: pending, isOnline: deviceIsOnline);
    return Services(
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
      phone: FirebasePhoneAuthGateway(auth),
      session: session,
      pending: pending,
      submission: submission,
      sync: SyncService(
        store: pending,
        attempt: submission.attempt,
        isOnline: deviceIsOnline,
        currentVendorId: () => session.phase == SessionPhase.active ? session.uid : null,
      ),
      location: LocationService(),
    );
  }

  final FirebaseAuth auth;
  final Api api;
  final UserRepository users;
  final VendorRepository vendors;
  final EntryRepository entries;
  final TotalsRepository totals;
  final RateRepository rates;
  final SettingsRepository settings;
  final AlertRepository alerts;
  final AuditRepository audit;
  final PhoneAuthGateway phone;
  final EmailAuthGateway emailAuth;
  final SessionController session;
  final PendingStore pending;
  final SubmissionService submission;
  final SyncService sync;
  final LocationService location;

  /// Deliveries of the signed-in vendor saved on this phone but not uploaded yet (OFF-006).
  Future<int> pendingEntryCount() async {
    final id = session.uid;
    if (id == null) return 0;
    return (await pending.all()).where((d) => d.vendorId == id).length;
  }

  /// Throws away everything still waiting on this phone for the signed-in vendor; done when they log out (OFF-006).
  Future<void> discardPending() async {
    final id = session.uid;
    if (id != null) await pending.clearFor(id);
  }
}

/// The one instance used by screens. Tests replace it with fakes.
// @req GEN-003
late Services svc;
