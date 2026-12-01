// Verifies: EDT-001, EDT-002, EDT-003, EDT-006, LOG-009, EDT-007
import 'package:cr_dairy_farms/core/edit_rules.dart';
import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

Entry _e({String vendor = 'vA', String month = '2026-12', bool voided = false, bool open = false}) => Entry(
      id: 'x', vendorId: vendor, date: '$month-10', month: month, slot: Slot.morning, liters: 10, capturedAt: DateTime.utc(2026), enteredBy: 'vendor', voided: voided, editFlagOpen: open, revision: 1);

void main() {
  bool vendorCan(Entry e, {String status = 'active', String uid = 'vA'}) => EditRules.vendorCanEdit(e, vendorId: uid, vendorStatus: status, currentMonth: '2026-12');

  // @verifies EDT-001
  test('a vendor can edit their own entry of the current month', () {
    expect(vendorCan(_e()), isTrue);
  });

  // @verifies EDT-002
  test('previous months have no Edit button for vendors, but the admin can still edit them', () {
    final old = _e(month: '2026-11');
    expect(vendorCan(old), isFalse);
    expect(EditRules.adminCanEdit(old), isTrue);
  });

  // @verifies EDT-001
  test('no Edit for someone else\'s entry, a voided entry, or a vendor who is not active', () {
    expect(vendorCan(_e(vendor: 'vB')), isFalse);
    expect(vendorCan(_e(voided: true)), isFalse);
    for (final status in ['pending', 'rejected', 'deactivated']) {
      expect(vendorCan(_e(), status: status), isFalse, reason: status);
    }
  });

  // @verifies LOG-009, EDT-003
  test('a voided entry can be neither edited nor voided again', () {
    expect(EditRules.adminCanEdit(_e(voided: true)), isFalse);
    expect(EditRules.adminCanVoid(_e(voided: true)), isFalse);
    expect(EditRules.adminCanVoid(_e()), isTrue);
  });

  // @verifies EDT-006
  test('only an open edit flag on a live entry needs review', () {
    expect(EditRules.needsReview(_e(open: true)), isTrue);
    expect(EditRules.needsReview(_e()), isFalse);
    expect(EditRules.needsReview(_e(open: true, voided: true)), isFalse);
  });

  // @verifies EDT-007
  test('a revision keeps the photo before and after a change so old and new can be shown side by side', () {
    final r = Revision.fromMap({
      'n': 2,
      'action': 'edit',
      'byRole': 'vendor',
      'before': {'liters': 10, 'photoPath': 'photos/a_r1.jpg'},
      'after': {'liters': 12, 'photoPath': 'photos/a_r2.jpg'},
      'reason': 'Measured again',
    });
    expect([r.beforeLiters, r.afterLiters, r.beforePhotoPath, r.afterPhotoPath, r.reason], [10, 12, 'photos/a_r1.jpg', 'photos/a_r2.jpg', 'Measured again']);
  });
}
