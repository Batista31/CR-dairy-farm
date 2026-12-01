// Implements: EDT-001, EDT-002, EDT-003, LOG-009
import '../data/models.dart';

/// Which entries show an Edit button. The server decides again with its own clock (SEC-003); this only hides buttons that would fail.
// @req EDT-001, EDT-002, EDT-003, LOG-009
class EditRules {
  EditRules._();

  /// A vendor may change their own, non-voided entry of the current month (EDT-001, EDT-002).
  static bool vendorCanEdit(Entry entry, {required String vendorId, required String vendorStatus, required String currentMonth}) =>
      vendorStatus == 'active' && entry.vendorId == vendorId && !entry.voided && entry.month == currentMonth;

  /// The admin may change any entry that is not voided, in any month (EDT-003).
  static bool adminCanEdit(Entry entry) => !entry.voided;

  /// Only an active entry can be voided (LOG-009).
  static bool adminCanVoid(Entry entry) => !entry.voided;

  /// A vendor edit waits for the admin to mark it reviewed (EDT-005, EDT-006).
  static bool needsReview(Entry entry) => entry.editFlagOpen && !entry.voided;
}
