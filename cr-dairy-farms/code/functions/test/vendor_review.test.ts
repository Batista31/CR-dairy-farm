// Verifies: REG-005, REG-006, VMG-002, VMG-003, VMG-004, VMG-007
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { auditRecord, planProfileEdit, planReview } from '../src/domain/vendorReview.ts';
import type { VendorRecord, VendorStatus } from '../src/domain/types.ts';

function vendor(status: VendorStatus): VendorRecord {
  return {
    name: 'Ravi', shopName: 'Ravi Milk', address: '12 Main Road', area: '', phone: '+911111111111', status, statusReason: null,
    statusHistory: [{ status: 'pending', reason: null, atMs: 1 }], consentAtMs: 1, createdAtMs: 1, approvedAtMs: null,
  };
}

// @verifies REG-005
test('approving a pending vendor makes them active, records the time and tells them', () => {
  const p = planReview(vendor('pending'), 'approve', undefined, 5000);
  assert.ok(p.ok);
  assert.equal(p.vendor.status, 'active');
  assert.equal(p.vendor.approvedAtMs, 5000);
  assert.equal(p.notify, 'account_approved');
  assert.deepEqual(p.vendor.statusHistory.at(-1), { status: 'active', reason: null, atMs: 5000 });
});

// @verifies REG-006
test('rejecting needs a reason of at least 5 characters, which is stored and sent to the vendor', () => {
  assert.deepEqual(planReview(vendor('pending'), 'reject', undefined, 1), { ok: false, code: 'reason-required' });
  assert.deepEqual(planReview(vendor('pending'), 'reject', 'abcd', 1), { ok: false, code: 'reason-invalid' });
  const p = planReview(vendor('pending'), 'reject', '  Address unclear ', 9);
  assert.ok(p.ok);
  assert.equal(p.vendor.status, 'rejected');
  assert.equal(p.vendor.statusReason, 'Address unclear');
  assert.equal(p.notify, 'account_rejected');
  assert.equal(p.vendor.approvedAtMs, null);
});

// @verifies VMG-003
test('deactivating an active vendor works with or without a reason and keeps the history', () => {
  const a = planReview(vendor('active'), 'deactivate', '', 7);
  assert.ok(a.ok);
  assert.equal(a.vendor.status, 'deactivated');
  assert.equal(a.vendor.statusReason, null);
  const b = planReview(vendor('active'), 'deactivate', 'Unpaid bills', 7);
  assert.ok(b.ok);
  assert.equal(b.vendor.statusReason, 'Unpaid bills');
  assert.equal(b.notify, 'account_deactivated');
  assert.equal(b.vendor.statusHistory.length, 2);
  assert.deepEqual(planReview(vendor('active'), 'deactivate', 'x'.repeat(201), 7), { ok: false, code: 'reason-invalid' });
});

// @verifies VMG-004
test('reactivating a deactivated vendor makes them active again and keeps the original approval time', () => {
  const v = { ...vendor('deactivated'), approvedAtMs: 1234 };
  const p = planReview(v, 'reactivate', undefined, 99);
  assert.ok(p.ok);
  assert.equal(p.vendor.status, 'active');
  assert.equal(p.vendor.approvedAtMs, 1234);
  assert.equal(p.notify, 'account_reactivated');
});

// @verifies REG-005, VMG-003, VMG-004
test('only sensible transitions are allowed', () => {
  const bad: [VendorStatus, string][] = [
    ['active', 'approve'], ['rejected', 'approve'], ['deactivated', 'approve'], ['active', 'reject'], ['rejected', 'reject'],
    ['pending', 'deactivate'], ['deactivated', 'deactivate'], ['pending', 'reactivate'], ['active', 'reactivate'], ['rejected', 'reactivate'],
  ];
  for (const [status, action] of bad) assert.equal(planReview(vendor(status), action, 'reason here', 1).ok, false, `${status} + ${action}`);
  assert.deepEqual(planReview(vendor('pending'), 'delete', undefined, 1), { ok: false, code: 'invalid-action' });
  assert.deepEqual(planReview(vendor('pending'), 42, undefined, 1), { ok: false, code: 'invalid-action' });
});

// @verifies VMG-007
test('every review produces an audit entry with before and after', () => {
  const p = planReview(vendor('pending'), 'reject', 'Address unclear', 1);
  assert.ok(p.ok);
  assert.deepEqual(p.audit, { action: 'reject', before: { status: 'pending' }, after: { status: 'rejected', reason: 'Address unclear' } });
  const rec = auditRecord({ action: 'approve', targetType: 'vendor', targetId: 'v1', vendorId: 'v1', before: null, after: null }, 55);
  assert.equal(rec.atMs, 55);
});

// @verifies VMG-002
test('a profile edit changes name, shop, address and area but never the phone number', () => {
  const v = vendor('active');
  const r = planProfileEdit(v, { name: 'Ravi K', shopName: 'Ravi Milk', address: '12 Main Road', area: 'Kukatpally' });
  assert.equal(r.changed, true);
  assert.equal(r.vendor.name, 'Ravi K');
  assert.equal(r.vendor.area, 'Kukatpally');
  assert.equal(r.vendor.phone, '+911111111111');
  assert.equal(r.vendor.status, 'active');
  assert.deepEqual(r.before, { name: 'Ravi', shopName: 'Ravi Milk', address: '12 Main Road', area: '' });
  assert.equal(planProfileEdit(v, { name: 'Ravi', shopName: 'Ravi Milk', address: '12 Main Road', area: '' }).changed, false);
});
