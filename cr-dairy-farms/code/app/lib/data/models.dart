// Implements: DATA-001, DATA-002, DATA-003, DATA-004, DATA-005, DATA-006, DATA-007, DATA-008, DATA-009
// Data shapes read from Firestore. TypeScript twins: functions/src/domain/types.ts.
import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/ist.dart';

// @req DATA-001
DateTime? tsToDate(Object? v) {
  if (v == null) return null;
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  return null;
}

// @req DATA-001
double numOf(Object? v) => (v as num?)?.toDouble() ?? 0;

// @req DATA-001
int intOf(Object? v) => (v as num?)?.toInt() ?? 0;

// @req DATA-001
List<String> stringList(Object? v) => (v as List?)?.map((e) => '$e').toList() ?? const [];

// @req DATA-001
class UserProfile {
  const UserProfile({required this.uid, required this.role, required this.phone, required this.language, required this.fcmTokens});

  final String uid;
  final String role;
  final String phone;
  final String language;
  final List<String> fcmTokens;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> m) => UserProfile(
        uid: uid,
        role: m['role'] as String? ?? 'vendor',
        phone: m['phone'] as String? ?? '',
        language: m['language'] as String? ?? 'en',
        fcmTokens: stringList(m['fcmTokens']),
      );
}

// @req DATA-002
class StatusChange {
  const StatusChange({required this.status, this.reason, this.at});

  final String status;
  final String? reason;
  final DateTime? at;

  factory StatusChange.fromMap(Map<String, dynamic> m) => StatusChange(status: m['status'] as String? ?? '', reason: m['reason'] as String?, at: tsToDate(m['at']));
}

// @req DATA-002
class Vendor {
  const Vendor({
    required this.uid,
    required this.name,
    required this.shopName,
    required this.address,
    required this.area,
    required this.phone,
    required this.status,
    this.statusReason,
    this.statusHistory = const [],
    this.createdAt,
    this.approvedAt,
  });

  final String uid;
  final String name;
  final String shopName;
  final String address;
  final String area;
  final String phone;
  final String status; // pending | active | rejected | deactivated
  final String? statusReason;
  final List<StatusChange> statusHistory;
  final DateTime? createdAt;
  final DateTime? approvedAt;

  bool get isActive => status == 'active';

  factory Vendor.fromMap(String uid, Map<String, dynamic> m) => Vendor(
        uid: uid,
        name: m['name'] as String? ?? '',
        shopName: m['shopName'] as String? ?? '',
        address: m['address'] as String? ?? '',
        area: m['area'] as String? ?? '',
        phone: m['phone'] as String? ?? '',
        status: m['status'] as String? ?? 'pending',
        statusReason: m['statusReason'] as String?,
        statusHistory: ((m['statusHistory'] as List?) ?? const []).map((e) => StatusChange.fromMap(Map<String, dynamic>.from(e as Map))).toList(),
        createdAt: tsToDate(m['createdAt']),
        approvedAt: tsToDate(m['approvedAt']),
      );
}

// @req DATA-003
class Gps {
  const Gps({required this.lat, required this.lng, required this.accuracy});

  final double lat;
  final double lng;
  final double accuracy;

  Map<String, double> toMap() => {'lat': lat, 'lng': lng, 'accuracy': accuracy};

  static Gps? fromMap(Object? m) {
    if (m is! Map) return null;
    return Gps(lat: numOf(m['lat']), lng: numOf(m['lng']), accuracy: numOf(m['accuracy']));
  }
}

// @req DATA-003
class Entry {
  const Entry({
    required this.id,
    required this.vendorId,
    required this.date,
    required this.month,
    required this.slot,
    required this.liters,
    this.photoPath,
    required this.capturedAt,
    this.receivedAt,
    this.gps,
    required this.enteredBy,
    this.note,
    required this.voided,
    this.voidReason,
    this.flags = const [],
    this.editFlagOpen = false,
    this.editReviewedAt,
    this.lastEditedAt,
    required this.revision,
    this.clientRequestId,
  });

  final String id;
  final String vendorId;
  final String date;
  final String month;
  final Slot slot;
  final double liters;
  final String? photoPath;
  final DateTime capturedAt;
  final DateTime? receivedAt;
  final Gps? gps;
  final String enteredBy; // vendor | admin
  final String? note;
  final bool voided;
  final String? voidReason;
  final List<String> flags;
  final bool editFlagOpen;
  final DateTime? editReviewedAt;
  final DateTime? lastEditedAt;
  final int revision;
  final String? clientRequestId;

  bool get edited => flags.contains('edited');
  bool get adminEntered => enteredBy == 'admin';

  /// Counts towards totals (EDT-008, LOG-009).
  bool get counts => !voided;

  factory Entry.fromMap(String id, Map<String, dynamic> m) => Entry(
        id: id,
        vendorId: m['vendorId'] as String? ?? '',
        date: m['date'] as String? ?? '',
        month: m['month'] as String? ?? '',
        slot: SlotKeys.tryParse(m['slot'] as String?) ?? Slot.morning,
        liters: numOf(m['liters']),
        photoPath: m['photoPath'] as String?,
        capturedAt: tsToDate(m['capturedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        receivedAt: tsToDate(m['receivedAt']),
        gps: Gps.fromMap(m['gps']),
        enteredBy: m['enteredBy'] as String? ?? 'vendor',
        note: m['note'] as String?,
        voided: (m['status'] as String?) == 'voided',
        voidReason: m['voidReason'] as String?,
        flags: stringList(m['flags']),
        editFlagOpen: m['editFlagOpen'] as bool? ?? false,
        editReviewedAt: tsToDate(m['editReviewedAt']),
        lastEditedAt: tsToDate(m['lastEditedAt']),
        revision: intOf(m['revision']),
        clientRequestId: m['clientRequestId'] as String?,
      );
}

// @req DATA-004
class Revision {
  const Revision({required this.n, required this.action, this.beforeLiters, this.afterLiters, this.beforePhotoPath, this.afterPhotoPath, this.byRole, this.byUid, this.reason, this.photoPath, this.at});

  final int n;
  final String action; // create | edit | void
  final double? beforeLiters;
  final double? afterLiters;
  final String? beforePhotoPath;
  final String? afterPhotoPath;
  final String? byRole;
  final String? byUid;
  final String? reason;
  final String? photoPath;
  final DateTime? at;

  factory Revision.fromMap(Map<String, dynamic> m) {
    final before = m['before'] as Map?;
    final after = m['after'] as Map?;
    return Revision(
      n: intOf(m['n']),
      action: m['action'] as String? ?? 'edit',
      beforeLiters: before == null ? null : numOf(before['liters']),
      afterLiters: after == null ? null : numOf(after['liters']),
      beforePhotoPath: before?['photoPath'] as String?,
      afterPhotoPath: after?['photoPath'] as String?,
      byRole: m['byRole'] as String?,
      byUid: m['byUid'] as String?,
      reason: m['reason'] as String?,
      photoPath: m['photoPath'] as String?,
      at: tsToDate(m['at']),
    );
  }
}

// @req DATA-008
class AlertItem {
  const AlertItem({required this.id, required this.type, this.vendorId, this.entryId, this.payload = const {}, required this.read, this.createdAt});

  final String id;
  final String type; // new_signup | vendor_edit | missed_digest | sync_conflict
  final String? vendorId;
  final String? entryId;
  final Map<String, dynamic> payload;
  final bool read;
  final DateTime? createdAt;

  factory AlertItem.fromMap(String id, Map<String, dynamic> m) => AlertItem(
        id: id,
        type: m['type'] as String? ?? '',
        vendorId: m['vendorId'] as String?,
        entryId: m['entryId'] as String?,
        payload: Map<String, dynamic>.from((m['payload'] as Map?) ?? const {}),
        read: m['read'] as bool? ?? false,
        createdAt: tsToDate(m['createdAt']),
      );
}

// @req DATA-009
class AuditRecord {
  const AuditRecord({required this.id, required this.action, required this.targetType, required this.targetId, this.vendorId, this.before, this.after, this.at});

  final String id;
  final String action;
  final String targetType;
  final String targetId;
  final String? vendorId;
  final Object? before;
  final Object? after;
  final DateTime? at;

  factory AuditRecord.fromMap(String id, Map<String, dynamic> m) => AuditRecord(
        id: id,
        action: m['action'] as String? ?? '',
        targetType: m['targetType'] as String? ?? '',
        targetId: m['targetId'] as String? ?? '',
        vendorId: m['vendorId'] as String?,
        before: m['before'],
        after: m['after'],
        at: tsToDate(m['at']),
      );
}

// @req DATA-007
class AppSettings {
  const AppSettings({this.morningReminder = '09:00', this.eveningReminder = '20:00', this.missedCutoff = '23:59', this.remindersEnabled = true});

  final String morningReminder;
  final String eveningReminder;
  final String missedCutoff;
  final bool remindersEnabled;

  factory AppSettings.fromMap(Map<String, dynamic>? m) => m == null
      ? const AppSettings()
      : AppSettings(
          morningReminder: m['morningReminder'] as String? ?? '09:00',
          eveningReminder: m['eveningReminder'] as String? ?? '20:00',
          missedCutoff: m['missedCutoff'] as String? ?? '23:59',
          remindersEnabled: m['remindersEnabled'] as bool? ?? true,
        );
}

// @req DATA-006
class RateRecord {
  const RateRecord({required this.id, required this.ratePerLiter, required this.effectiveFrom, this.effectiveTo});

  final String id;
  final double ratePerLiter;
  final String effectiveFrom;
  final String? effectiveTo;

  factory RateRecord.fromMap(String id, Map<String, dynamic> m) => RateRecord(
        id: id,
        ratePerLiter: numOf(m['ratePerLiter']),
        effectiveFrom: m['effectiveFrom'] as String? ?? '',
        effectiveTo: m['effectiveTo'] as String?,
      );
}

// @req DATA-005
class MonthlyTotals {
  const MonthlyTotals({
    required this.vendorId,
    required this.month,
    required this.liters,
    required this.entryCount,
    required this.daysLogged,
    this.lastEntryAt,
    this.openFlags = 0,
    this.amount,
    this.pricedEntries = 0,
    this.unpricedEntries = 0,
  });

  final String vendorId;
  final String month;
  final double liters;
  final int entryCount;
  final int daysLogged;
  final DateTime? lastEntryAt;
  final int openFlags;
  final double? amount;
  final int pricedEntries;
  final int unpricedEntries;

  /// Money is shown only when every entry of the month has a rate (PRC-003).
  bool get showAmount => amount != null;

  /// Partly priced month: the admin sees a note, the vendor sees nothing (PRC-003).
  bool get partlyPriced => pricedEntries > 0 && unpricedEntries > 0;

  factory MonthlyTotals.fromMap(Map<String, dynamic> m) => MonthlyTotals(
        vendorId: m['vendorId'] as String? ?? '',
        month: m['month'] as String? ?? '',
        liters: numOf(m['liters']),
        entryCount: intOf(m['entryCount']),
        daysLogged: intOf(m['daysLogged']),
        lastEntryAt: tsToDate(m['lastEntryAt']),
        openFlags: intOf(m['openFlags']),
        amount: (m['amount'] as num?)?.toDouble(),
        pricedEntries: intOf(m['pricedEntries']),
        unpricedEntries: intOf(m['unpricedEntries']),
      );

  static MonthlyTotals empty(String vendorId, String month) => MonthlyTotals(vendorId: vendorId, month: month, liters: 0, entryCount: 0, daysLogged: 0);
}

// @req DATA-005
class FarmDaily {
  const FarmDaily({required this.date, required this.month, required this.liters, required this.entryCount, required this.vendorsLogged});

  final String date;
  final String month;
  final double liters;
  final int entryCount;
  final int vendorsLogged;

  factory FarmDaily.fromMap(Map<String, dynamic> m) => FarmDaily(
        date: m['date'] as String? ?? '',
        month: m['month'] as String? ?? '',
        liters: numOf(m['liters']),
        entryCount: intOf(m['entryCount']),
        vendorsLogged: intOf(m['vendorsLogged']),
      );
}

// @req DATA-005
class FarmMonthly {
  const FarmMonthly({required this.month, required this.liters, required this.entryCount});

  final String month;
  final double liters;
  final int entryCount;

  factory FarmMonthly.fromMap(Map<String, dynamic> m) => FarmMonthly(month: m['month'] as String? ?? '', liters: numOf(m['liters']), entryCount: intOf(m['entryCount']));
}
