// Implements: LOG-001, PHO-006
// Which delivery slots are still free, and where a delivery's photo is stored.
// TypeScript twin: functions/src/domain/entries.ts (both are tested against code/contract/vectors/slots.json).
import 'ist.dart';

// @req LOG-001, PHO-006
class SlotRules {
  SlotRules._();

  /// Morning, Evening, Extra 1 and Extra 2 in that order, minus the used ones. Extra 2 opens only once Extra 1 is used (LOG-001).
  static List<Slot> freeSlots(Iterable<Slot> used) {
    final taken = used.toSet();
    return Slot.values.where((s) => !taken.contains(s) && (s != Slot.extra2 || taken.contains(Slot.extra1))).toList();
  }

  /// Extra slots that can still be added today (drives the "Add extra delivery" button).
  static bool canAddExtra(Iterable<Slot> used) => freeSlots(used).any((s) => s.isExtra);

  /// photos/{vendorId}/{yyyy}/{MM}/{entryId}_r{revision}.jpg (PHO-006).
  static String photoPath(String vendorId, String date, Slot slot, int revision) {
    final parts = date.split('-');
    return 'photos/$vendorId/${parts[0]}/${parts[1]}/${Ist.entryId(vendorId, date, slot)}_r$revision.jpg';
  }
}
