// Implements: LOG-006, LOG-008, AUTH-003, AUTH-007, REG-002, REG-005, REG-006, REG-007, VMG-002, VMG-003, VMG-004
// Calls to the Cloud Functions. Every change to vendors, entries and settings goes through here (see firestore.rules).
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

  /// Admin: approve | reject (reason required) | deactivate (reason optional) | reactivate (REG-005, REG-006, VMG-003, VMG-004).
  Future<void> reviewVendor({required String vendorId, required String action, String? reason}) async {
    await call('reviewVendor', {'vendorId': vendorId, 'action': action, if (reason != null) 'reason': reason});
  }

  /// Admin: change name, shop, address or area. The phone number cannot be changed (VMG-002).
  Future<void> editVendorProfile({required String vendorId, required String name, required String shopName, required String address, required String area}) async {
    await call('editVendorProfile', {'vendorId': vendorId, 'name': name, 'shopName': shopName, 'address': address, 'area': area});
  }
}
