// Verifies: REG-005, REG-006, VMG-002, VMG-003, VMG-004, VMG-007, NTF-007, AUTH-004
import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminAuth, adminCaller, adminDb, call, newVendor, resetEmulators, signIn } from './harness.ts';

beforeEach(resetEmulators);

const audit = async () => (await adminDb.collection('auditLog').get()).docs.map((d) => d.data());

// @verifies AUTH-004
test('only the admin can review vendors or edit their profile', async () => {
  await newVendor('v1', '+913333333333');
  const other = await signIn('v2', '+914444444444');
  for (const caller of [other, await signIn('v1', '+913333333333')]) {
    const r = await call('reviewVendor', { vendorId: 'v1', action: 'approve' }, caller);
    assert.ok(!r.ok);
    assert.equal(r.status, 'PERMISSION_DENIED');
    const e = await call('editVendorProfile', { vendorId: 'v1', name: 'Hacker', shopName: 'X Shop', address: 'Somewhere far' }, caller);
    assert.ok(!e.ok);
    assert.equal(e.status, 'PERMISSION_DENIED');
  }
  assert.equal((await adminDb.doc('vendors/v1').get()).data()?.status, 'pending');
});

// @verifies REG-005, VMG-007
test('approving makes the vendor active, sets the active claim, and writes an audit record', async () => {
  const admin = await adminCaller();
  await newVendor('v1', '+913333333333');
  const r = await call('reviewVendor', { vendorId: 'v1', action: 'approve' }, admin);
  assert.ok(r.ok, JSON.stringify(r));
  const doc = (await adminDb.doc('vendors/v1').get()).data()!;
  assert.equal(doc.status, 'active');
  assert.ok(doc.approvedAt);
  assert.deepEqual((await adminAuth.getUser('v1')).customClaims, { role: 'vendor', status: 'active' });
  const log = await audit();
  assert.equal(log.length, 1);
  assert.deepEqual([log[0].action, log[0].targetType, log[0].targetId, log[0].vendorId], ['approve', 'vendor', 'v1', 'v1']);
  assert.deepEqual(log[0].before, { status: 'pending' });
  assert.ok(log[0].at);
});

// @verifies REG-006
test('rejecting needs a reason; the reason is stored and kept in the history', async () => {
  const admin = await adminCaller();
  await newVendor('v1', '+913333333333');
  const none = await call('reviewVendor', { vendorId: 'v1', action: 'reject' }, admin);
  assert.ok(!none.ok);
  assert.equal(none.message, 'reason-required');
  const short = await call('reviewVendor', { vendorId: 'v1', action: 'reject', reason: 'bad' }, admin);
  assert.ok(!short.ok);
  assert.equal(short.message, 'reason-invalid');
  assert.equal((await adminDb.doc('vendors/v1').get()).data()?.status, 'pending');
  const ok = await call('reviewVendor', { vendorId: 'v1', action: 'reject', reason: 'Address unclear' }, admin);
  assert.ok(ok.ok, JSON.stringify(ok));
  const doc = (await adminDb.doc('vendors/v1').get()).data()!;
  assert.equal(doc.status, 'rejected');
  assert.equal(doc.statusReason, 'Address unclear');
  assert.equal(doc.statusHistory.at(-1).reason, 'Address unclear');
  assert.deepEqual((await adminAuth.getUser('v1')).customClaims, { role: 'vendor', status: 'rejected' });
});

// @verifies VMG-003, VMG-004
test('deactivate then reactivate; history, past data and claims follow', async () => {
  const admin = await adminCaller();
  await newVendor('v1', '+913333333333', 'active');
  await adminDb.doc('entries/v1_20261210_morning').set({ vendorId: 'v1', liters: 10, status: 'active' });
  const off = await call('reviewVendor', { vendorId: 'v1', action: 'deactivate', reason: 'Unpaid bills' }, admin);
  assert.ok(off.ok, JSON.stringify(off));
  let doc = (await adminDb.doc('vendors/v1').get()).data()!;
  assert.equal(doc.status, 'deactivated');
  assert.equal(doc.statusReason, 'Unpaid bills');
  assert.deepEqual((await adminAuth.getUser('v1')).customClaims, { role: 'vendor', status: 'deactivated' });
  assert.equal((await adminDb.doc('entries/v1_20261210_morning').get()).exists, true, 'past entries are kept');
  const on = await call('reviewVendor', { vendorId: 'v1', action: 'reactivate' }, admin);
  assert.ok(on.ok, JSON.stringify(on));
  doc = (await adminDb.doc('vendors/v1').get()).data()!;
  assert.equal(doc.status, 'active');
  assert.deepEqual(doc.statusHistory.map((h: any) => h.status).slice(-2), ['deactivated', 'active']);
  assert.deepEqual((await audit()).map((a) => a.action).sort(), ['deactivate', 'reactivate']);
});

// @verifies REG-005
test('nonsense transitions and unknown vendors are refused', async () => {
  const admin = await adminCaller();
  await newVendor('v1', '+913333333333', 'active');
  const twice = await call('reviewVendor', { vendorId: 'v1', action: 'approve' }, admin);
  assert.ok(!twice.ok);
  assert.equal(twice.status, 'FAILED_PRECONDITION');
  const ghost = await call('reviewVendor', { vendorId: 'nobody', action: 'approve' }, admin);
  assert.ok(!ghost.ok);
  assert.equal(ghost.status, 'NOT_FOUND');
  const bad = await call('reviewVendor', { vendorId: 'v1', action: 'explode' }, admin);
  assert.ok(!bad.ok);
  assert.equal(bad.message, 'invalid-action');
});

// @verifies VMG-002, VMG-007
test('profile edit changes the allowed fields, refuses a phone change, validates, and is audited', async () => {
  const admin = await adminCaller();
  await newVendor('v1', '+913333333333', 'active');
  const phone = await call('editVendorProfile', { vendorId: 'v1', name: 'Ravi K', shopName: 'Shop', address: '12 Main Road', phone: '+919999999999' }, admin);
  assert.ok(!phone.ok);
  assert.equal(phone.message, 'phone-not-editable');
  const bad = await call('editVendorProfile', { vendorId: 'v1', name: 'R', shopName: 'Shop', address: '12 Main Road' }, admin);
  assert.ok(!bad.ok);
  assert.deepEqual(bad.details.errors, { name: 'length' });
  const ok = await call('editVendorProfile', { vendorId: 'v1', name: 'Ravi K', shopName: 'Ravi Dairy', address: '12 Main Road, Kukatpally', area: 'Kukatpally' }, admin);
  assert.ok(ok.ok, JSON.stringify(ok));
  const doc = (await adminDb.doc('vendors/v1').get()).data()!;
  assert.deepEqual([doc.name, doc.shopName, doc.area, doc.phone, doc.status], ['Ravi K', 'Ravi Dairy', 'Kukatpally', '+913333333333', 'active']);
  const log = await audit();
  assert.equal(log.length, 1);
  assert.equal(log[0].action, 'edit_profile');
  assert.equal(log[0].before.name, 'Vendor v1');
  assert.equal(log[0].after.name, 'Ravi K');
  const same = await call('editVendorProfile', { vendorId: 'v1', name: 'Ravi K', shopName: 'Ravi Dairy', address: '12 Main Road, Kukatpally', area: 'Kukatpally' }, admin);
  assert.ok(same.ok && same.result.changed === false);
  assert.equal((await audit()).length, 1, 'an unchanged save is not logged');
});
