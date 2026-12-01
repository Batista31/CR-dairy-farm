// Implements: RPT-001, RPT-002, RPT-003, RPT-005, RPT-006, PRC-001, PRC-004, SET-001, SET-002, EDT-001, EDT-003, EDT-006, LOG-009, VMG-005, LOG-006, LOG-008, AUTH-003, AUTH-007, REG-002, REG-005, REG-006, REG-007, VMG-002, VMG-003, VMG-004
// Calls to the Cloud Functions. Every change to vendors, entries and settings goes through here (see firestore.rules).
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';

// @req AUTH-007
class ApiException implements Exception {
  const ApiException(this.code, this.message, [this.details]);

  /// Firebase error code such as `permission-denied`, `already-exists`, `invalid-argument`, `unavailable`.
  final String code;

  /// Machine-readable reason from the server such as `validation-failed` or `slot-already-logged`.
  final String message;
  final Object? details;

  bool get isNetwork => code == 'unavailable' || code == 'deadline-exceeded' || code == 'internal' && message == 'INTERNAL';

  @override
  String toString() => 'ApiException($code, $message)';
}

// @req AUTH-003
class SessionInfo {
  const SessionInfo({required this.role, this.status, this.claimsChanged = false});

  final String role; // admin | vendor | none
  final String? status; // vendor status
  final bool claimsChanged;
}

/// A finished report file (PDF or Excel) returned by the server.
// @req RPT-005
class GeneratedReport {
  const GeneratedReport({required this.fileName, required this.contentType, required this.bytes});

  final String fileName;
  final String contentType;
  final Uint8List bytes;
}

// @req LOG-006
class CreateEntryResult {
  const CreateEntryResult({required this.entryId, required this.duplicate, required this.flags});

  final String entryId;

  /// True when the server had already stored this exact submission (a repeated upload).
  final bool duplicate;
  final List<String> flags;
}

// @req AUTH-003, AUTH-007, REG-002, REG-007
class Api {
  Api(this._functions);

  factory Api.instance() => Api(FirebaseFunctions.instanceFor(region: 'asia-south1'));

  final FirebaseFunctions _functions;

  /// Calls [name] and returns the result map. Network and server errors become [ApiException].
  Future<Map<String, dynamic>> call(String name, [Map<String, dynamic> data = const {}]) async {
    try {
      final result = await _functions.httpsCallable(name, options: HttpsCallableOptions(timeout: const Duration(seconds: 60))).call<Object?>(data);
      final value = result.data;
      return value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
    } on FirebaseFunctionsException catch (e) {
      throw ApiException(e.code, e.message ?? '', e.details);
    }
  }

  /// Who am I? Creates the profile and sets role/status on the token (AUTH-003, AUTH-007).
  Future<SessionInfo> bootstrapSession({required String language}) async {
    final r = await call('bootstrapSession', {'language': language});
    return SessionInfo(role: r['role'] as String? ?? 'none', status: r['status'] as String?, claimsChanged: r['claimsChanged'] as bool? ?? false);
  }

  /// Vendor sign-up or resubmission after a rejection (REG-002, REG-007).
  Future<void> registerVendor({required String name, required String shopName, required String address, required String area, required String language}) async {
    await call('registerVendor', {'name': name, 'shopName': shopName, 'address': address, 'area': area, 'language': language, 'consent': true});
  }

  /// A vendor's delivery. The photo must already be uploaded to [photoPath]. Throws [ApiException] with `already-exists` (slot taken),
  /// `failed-precondition` / `stale-revision` (details.expectedRevision) or `invalid-argument`.
  Future<CreateEntryResult> createEntry({
    required String slot,
    required double liters,
    required String photoPath,
    required int capturedAtMs,
    required Map<String, double>? gps,
    required String clientRequestId,
    required bool offline,
  }) async {
    final r = await call('createEntry', {'slot': slot, 'liters': liters, 'photoPath': photoPath, 'capturedAtMs': capturedAtMs, 'gps': gps, 'clientRequestId': clientRequestId, 'offline': offline});
    return CreateEntryResult(entryId: r['entryId'] as String? ?? '', duplicate: r['duplicate'] as bool? ?? false, flags: ((r['flags'] as List?) ?? const []).map((e) => '$e').toList());
  }

  /// Edit liters and/or retake the photo. A vendor may edit their own entries of the current month; the admin any entry, with a reason
  /// (EDT-001, EDT-003). [photoPath] is the new photo's path (already uploaded); date and slot cannot be changed (EDT-009).
  Future<void> editEntry({required String entryId, required int expectedRevision, double? liters, String? photoPath, Map<String, double>? gps, String? reason}) async {
    await call('editEntry', {
      'entryId': entryId,
      'expectedRevision': expectedRevision,
      if (liters != null) 'liters': liters,
      if (photoPath != null) ...{'photoPath': photoPath, 'gps': gps},
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
  }

  /// Admin: cancel an entry with a reason (LOG-009).
  Future<void> voidEntry({required String entryId, required String reason}) async {
    await call('voidEntry', {'entryId': entryId, 'reason': reason});
  }

  /// Admin: close the "needs review" flag of a vendor's edit (EDT-006).
  Future<void> markEditReviewed(String entryId) async {
    await call('markEditReviewed', {'entryId': entryId});
  }

  /// Admin: log a delivery for a vendor (VMG-005). The photo is optional.
  Future<void> adminCreateEntry({required String vendorId, required String date, required String slot, required double liters, required String note, String? photoPath, Map<String, double>? gps}) async {
    await call('adminCreateEntry', {'vendorId': vendorId, 'date': date, 'slot': slot, 'liters': liters, 'note': note, if (photoPath != null) ...{'photoPath': photoPath, 'gps': gps}});
  }

  /// Admin: reminder times, missed cutoff and the reminders switch (SET-001, SET-002).
  Future<void> updateSettings({required String morningReminder, required String eveningReminder, required String missedCutoff, required bool remindersEnabled}) async {
    await call('updateSettings', {'morningReminder': morningReminder, 'eveningReminder': eveningReminder, 'missedCutoff': missedCutoff, 'remindersEnabled': remindersEnabled});
  }

  /// Admin: a monthly summary (`monthly`) or one vendor's month (`vendor`) as a PDF or Excel file, in the admin's language
  /// (RPT-001..RPT-006). The server builds the file so Telugu text is always embedded correctly.
  Future<GeneratedReport> generateReport({required String type, required String month, required String format, required String lang, String? vendorId}) async {
    final r = await call('generateReport', {'type': type, 'month': month, 'format': format, 'lang': lang, if (vendorId != null) 'vendorId': vendorId});
    return GeneratedReport(fileName: r['fileName'] as String, contentType: r['contentType'] as String, bytes: base64Decode(r['base64'] as String));
  }

  /// Admin: price per liter for a vendor from a date, default today (PRC-001).
  Future<void> setRate({required String vendorId, required double ratePerLiter, String? effectiveFrom}) async {
    await call('setRate', {'vendorId': vendorId, 'ratePerLiter': ratePerLiter, if (effectiveFrom != null) 'effectiveFrom': effectiveFrom});
  }

  /// Admin: stop pricing from a date; later entries show liters only (PRC-004).
  Future<void> endRate({required String vendorId, required String from}) async {
    await call('endRate', {'vendorId': vendorId, 'from': from});
  }

  /// Admin: approve | reject (reason required) | deactivate (reason optional) | reactivate (REG-005, REG-006, VMG-003, VMG-004).
  Future<void> reviewVendor({required String vendorId, required String action, String? reason}) async {
    await call('reviewVendor', {'vendorId': vendorId, 'action': action, if (reason != null) 'reason': reason});
  }

  /// Admin: change name, shop, address or area. The phone number cannot be changed (VMG-002).
  Future<void> editVendorProfile({required String vendorId, required String name, required String shopName, required String address, required String area}) async {
    await call('editVendorProfile', {'vendorId': vendorId, 'name': name, 'shopName': shopName, 'address': address, 'area': area});
  }
}
