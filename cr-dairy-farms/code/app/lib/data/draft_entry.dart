// Implements: LOG-006, LOG-008, OFF-001, OFF-003, DATA-010
import '../core/ist.dart';
import '../core/slot_rules.dart';
import 'models.dart';

/// A delivery the vendor has finished entering: the stamped photo on the phone, liters, slot, capture time and GPS.
/// It is uploaded at once or, with no connection, kept on the phone until it can be (OFF-001).
// @req LOG-006, LOG-008, OFF-001, OFF-003, DATA-010
class DraftEntry {
  const DraftEntry({
    required this.clientRequestId,
    required this.vendorId,
    required this.slot,
    required this.liters,
    required this.photoFile,
    required this.capturedAt,
    required this.gps,
    required this.revision,
    this.offline = false,
  });

  /// Unique per submission; lets the server recognise a repeated upload of the same delivery (LOG-008).
  final String clientRequestId;
  final String vendorId;
  final Slot slot;
  final double liters;

  /// Path of the stamped, compressed JPEG on this phone.
  final String photoFile;

  /// When the photo was taken, by the phone's clock. The business date comes from this, never from the upload time (OFF-003).
  final DateTime capturedAt;
  final Gps? gps;

  /// Revision number this upload expects (1 for a new slot, higher when re-using a slot freed by a void).
  final int revision;

  /// True once it had to be saved on the phone first.
  final bool offline;

  String get date => Ist.dateKey(capturedAt);
  String get entryId => Ist.entryId(vendorId, date, slot);
  String get photoPath => SlotRules.photoPath(vendorId, date, slot, revision);

  DraftEntry copyWith({int? revision, bool? offline, String? photoFile, Slot? slot, String? clientRequestId}) => DraftEntry(
        clientRequestId: clientRequestId ?? this.clientRequestId,
        vendorId: vendorId,
        slot: slot ?? this.slot,
        liters: liters,
        photoFile: photoFile ?? this.photoFile,
        capturedAt: capturedAt,
        gps: gps,
        revision: revision ?? this.revision,
        offline: offline ?? this.offline,
      );

  Map<String, dynamic> toJson() => {
        'clientRequestId': clientRequestId,
        'vendorId': vendorId,
        'slot': slot.name,
        'liters': liters,
        'photoFile': photoFile,
        'capturedAtMs': capturedAt.millisecondsSinceEpoch,
        'gps': gps?.toMap(),
        'revision': revision,
        'offline': offline,
      };

  factory DraftEntry.fromJson(Map<String, dynamic> m) => DraftEntry(
        clientRequestId: m['clientRequestId'] as String,
        vendorId: m['vendorId'] as String,
        slot: SlotKeys.tryParse(m['slot'] as String?) ?? Slot.morning,
        liters: (m['liters'] as num).toDouble(),
        photoFile: m['photoFile'] as String,
        capturedAt: DateTime.fromMillisecondsSinceEpoch(m['capturedAtMs'] as int, isUtc: true),
        gps: Gps.fromMap(m['gps']),
        revision: (m['revision'] as num?)?.toInt() ?? 1,
        offline: m['offline'] as bool? ?? false,
      );
}
