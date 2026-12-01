// Implements: ADB-005, SET-001
// Missed-slot rule shared with the server (functions/src/domain/schedule.ts); tested against code/contract/vectors/missed.json.
import '../data/models.dart';
import 'ist.dart';

// @req ADB-005
class MissedSlot {
  const MissedSlot(this.vendor, this.slot);

  final Vendor vendor;
  final Slot slot;
}

/// Active vendors whose Morning or Evening has no live entry on [date]. A slot logged later (for example by the admin) is no longer
/// missed. A vendor approved after [date] is not expected to have logged for it. Extra slots are never expected (A-08).
// @req ADB-005
List<MissedSlot> missedSlots(String date, Iterable<Vendor> vendors, Iterable<Entry> entries) {
  final logged = {for (final e in entries.where((e) => e.date == date && e.counts)) '${e.vendorId}|${e.slot.name}'};
  final out = <MissedSlot>[];
  for (final v in vendors.where((v) => v.status == 'active')) {
    final approved = v.approvedAt;
    if (approved != null && Ist.dateKey(approved).compareTo(date) > 0) continue;
    for (final slot in const [Slot.morning, Slot.evening]) {
      if (!logged.contains('${v.uid}|${slot.name}')) out.add(MissedSlot(v, slot));
    }
  }
  return out;
}

/// The same checks the server makes on the reminder settings (SET-001): morning reminder < evening reminder <= missed cutoff.
// @req SET-001
class SettingsRules {
  SettingsRules._();

  static int? minutes(String hhmm) {
    final m = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(hhmm);
    return m == null ? null : int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }

  static bool isValidOrder(String morning, String evening, String cutoff) {
    final a = minutes(morning), b = minutes(evening), c = minutes(cutoff);
    return a != null && b != null && c != null && a < b && b <= c;
  }
}
