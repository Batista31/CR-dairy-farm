// Implements: DATA-001, DATA-002, DATA-003, DATA-004, DATA-005, DATA-006, DATA-007, DATA-008, DATA-009, NTF-001, I18N-002
// Read access to Firestore (every write that matters goes through Cloud Functions, see api.dart).
import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';

// @req DATA-001
class Paths {
  Paths._();

  static const users = 'users';
  static const vendors = 'vendors';
  static const entries = 'entries';
  static const revisions = 'revisions';
  static const dailyTotals = 'dailyTotals';
  static const monthlyTotals = 'monthlyTotals';
  static const farmDaily = 'farmDaily';
  static const farmMonthly = 'farmMonthly';
  static const rates = 'rates';
  static const rateHistory = 'history';
  static const settings = 'settings';
  static const alerts = 'alerts';
  static const auditLog = 'auditLog';
}

// @req DATA-001, I18N-002, NTF-001
class UserRepository {
  UserRepository(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _ref(String uid) => _db.collection(Paths.users).doc(uid);

  Stream<UserProfile?> watch(String uid) => _ref(uid).snapshots().map((s) => s.exists ? UserProfile.fromMap(uid, s.data()!) : null);

  /// Allowed by the security rules: a user may change only `language` and `fcmTokens` on their own profile.
  Future<void> setLanguage(String uid, String code) => _ref(uid).update({'language': code});

  Future<void> addToken(String uid, String token) => _ref(uid).update({'fcmTokens': FieldValue.arrayUnion([token])});

  Future<void> removeToken(String uid, String token) => _ref(uid).update({'fcmTokens': FieldValue.arrayRemove([token])});
}

// @req DATA-002
class VendorRepository {
  VendorRepository(this._db);
  final FirebaseFirestore _db;

  Stream<Vendor?> watch(String uid) => _db.collection(Paths.vendors).doc(uid).snapshots().map((s) => s.exists ? Vendor.fromMap(uid, s.data()!) : null);

  Future<Vendor?> get(String uid) async {
    final s = await _db.collection(Paths.vendors).doc(uid).get();
    return s.exists ? Vendor.fromMap(uid, s.data()!) : null;
  }

  /// All vendors (at most ~200); filtering and search happen on the phone.
  Stream<List<Vendor>> watchAll() => _db.collection(Paths.vendors).snapshots().map((q) => q.docs.map((d) => Vendor.fromMap(d.id, d.data())).toList());

  /// Pending sign-ups, oldest first (REG-004).
  Stream<List<Vendor>> watchPending() => _db
      .collection(Paths.vendors)
      .where('status', isEqualTo: 'pending')
      .orderBy('createdAt')
      .snapshots()
      .map((q) => q.docs.map((d) => Vendor.fromMap(d.id, d.data())).toList());
}

// @req DATA-003, DATA-004
class EntryRepository {
  EntryRepository(this._db);
  final FirebaseFirestore _db;

  List<Entry> _list(QuerySnapshot<Map<String, dynamic>> q) => q.docs.map((d) => Entry.fromMap(d.id, d.data())).toList();

  Stream<Entry?> watch(String id) => _db.collection(Paths.entries).doc(id).snapshots().map((s) => s.exists ? Entry.fromMap(id, s.data()!) : null);

  /// One vendor's entries of one month, newest first.
  Stream<List<Entry>> watchVendorMonth(String vendorId, String month) => _db
      .collection(Paths.entries)
      .where('vendorId', isEqualTo: vendorId)
      .where('month', isEqualTo: month)
      .snapshots()
      .map((q) => _list(q)..sort((a, b) => b.date != a.date ? b.date.compareTo(a.date) : b.slot.index.compareTo(a.slot.index)));

  /// Every vendor's entries of one day (admin daily view).
  Stream<List<Entry>> watchDay(String date) => _db.collection(Paths.entries).where('date', isEqualTo: date).snapshots().map(_list);

  /// Entries whose edit flag the admin has not reviewed yet, newest first (EDT-006).
  Stream<List<Entry>> watchOpenEdits() => _db
      .collection(Paths.entries)
      .where('editFlagOpen', isEqualTo: true)
      .orderBy('receivedAt', descending: true)
      .snapshots()
      .map(_list);

  /// Revisions, newest first (EDT-007).
  Stream<List<Revision>> watchRevisions(String entryId) => _db
      .collection(Paths.entries)
      .doc(entryId)
      .collection(Paths.revisions)
      .orderBy('n', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => Revision.fromMap(d.data())).toList());
}

// @req DATA-005, NFR-001
class TotalsRepository {
  TotalsRepository(this._db);
  final FirebaseFirestore _db;

  Stream<MonthlyTotals> watchVendorMonth(String vendorId, String month) =>
      _db.collection(Paths.monthlyTotals).doc('${vendorId}_$month').snapshots().map((s) => s.exists ? MonthlyTotals.fromMap(s.data()!) : MonthlyTotals.empty(vendorId, month));

  /// All months of one vendor (the 6-month trend chart, CHT-002).
  Stream<List<MonthlyTotals>> watchVendorMonths(String vendorId) =>
      _db.collection(Paths.monthlyTotals).where('vendorId', isEqualTo: vendorId).snapshots().map((q) => q.docs.map((d) => MonthlyTotals.fromMap(d.data())).toList());

  /// Every vendor's totals for a month, highest first (ADB-002, CHT-004).
  Stream<List<MonthlyTotals>> watchAllVendorsMonth(String month) => _db
      .collection(Paths.monthlyTotals)
      .where('month', isEqualTo: month)
      .snapshots()
      .map((q) => q.docs.map((d) => MonthlyTotals.fromMap(d.data())).toList()..sort((a, b) => b.liters.compareTo(a.liters)));

  Stream<List<FarmDaily>> watchFarmDaily(String month) => _db
      .collection(Paths.farmDaily)
      .where('month', isEqualTo: month)
      .snapshots()
      .map((q) => q.docs.map((d) => FarmDaily.fromMap(d.data())).toList()..sort((a, b) => a.date.compareTo(b.date)));

  Stream<FarmMonthly> watchFarmMonth(String month) =>
      _db.collection(Paths.farmMonthly).doc(month).snapshots().map((s) => s.exists ? FarmMonthly.fromMap(s.data()!) : FarmMonthly(month: month, liters: 0, entryCount: 0));
}

// @req DATA-006
class RateRepository {
  RateRepository(this._db);
  final FirebaseFirestore _db;

  /// Newest rate first.
  Stream<List<RateRecord>> watch(String vendorId) => _db
      .collection(Paths.rates)
      .doc(vendorId)
      .collection(Paths.rateHistory)
      .orderBy('effectiveFrom', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => RateRecord.fromMap(d.id, d.data())).toList());
}

// @req DATA-007
class SettingsRepository {
  SettingsRepository(this._db);
  final FirebaseFirestore _db;

  Stream<AppSettings> watch() => _db.collection(Paths.settings).doc('app').snapshots().map((s) => AppSettings.fromMap(s.data()));
}

// @req DATA-008
class AlertRepository {
  AlertRepository(this._db);
  final FirebaseFirestore _db;

  Stream<List<AlertItem>> watch() => _db
      .collection(Paths.alerts)
      .orderBy('createdAt', descending: true)
      .limit(200)
      .snapshots()
      .map((q) => q.docs.map((d) => AlertItem.fromMap(d.id, d.data())).toList());

  Stream<int> watchUnreadCount() => _db.collection(Paths.alerts).where('read', isEqualTo: false).snapshots().map((q) => q.size);

  /// Allowed by the security rules: the admin may change only `read` on an alert.
  Future<void> markRead(String id) => _db.collection(Paths.alerts).doc(id).update({'read': true});

  Future<void> markAllRead() async {
    final unread = await _db.collection(Paths.alerts).where('read', isEqualTo: false).get();
    for (var i = 0; i < unread.docs.length; i += 400) {
      final batch = _db.batch();
      for (final d in unread.docs.skip(i).take(400)) {
        batch.update(d.reference, {'read': true});
      }
      await batch.commit();
    }
  }
}

// @req DATA-009
class AuditRepository {
  AuditRepository(this._db);
  final FirebaseFirestore _db;

  Stream<List<AuditRecord>> watch({String? vendorId}) {
    Query<Map<String, dynamic>> q = _db.collection(Paths.auditLog);
    if (vendorId != null) q = q.where('vendorId', isEqualTo: vendorId);
    return q.orderBy('at', descending: true).limit(200).snapshots().map((s) => s.docs.map((d) => AuditRecord.fromMap(d.id, d.data())).toList());
  }
}
