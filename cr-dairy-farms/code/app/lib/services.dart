// Implements: GEN-003
// The app's shared services: Firebase access, repositories and the signed-in session, created once at start-up.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'auth/phone_auth.dart';
import 'auth/session_controller.dart';
import 'data/api.dart';
import 'data/repositories.dart';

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
  });

  factory Services.live() {
    final auth = FirebaseAuth.instance;
    final db = FirebaseFirestore.instance;
    final api = Api.instance();
    final users = UserRepository(db);
    final vendors = VendorRepository(db);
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
      session: SessionController(auth: auth, api: api, vendors: vendors, users: users),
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
  final SessionController session;

  /// Number of entries saved on this phone but not uploaded yet (replaced by the sync service in the offline block, OFF-006).
  Future<int> Function() pendingEntryCount = () async => 0;
}

/// The one instance used by screens. Tests replace it with fakes.
// @req GEN-003
late Services svc;
