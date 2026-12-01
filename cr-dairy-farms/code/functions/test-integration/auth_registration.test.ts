// Verifies: AUTH-003, AUTH-004, AUTH-007, GEN-004, REG-001, REG-002, REG-007, REG-008, SEC-008
import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { ADMIN_PHONE, VALID_SIGNUP, adminAuth, adminDb, call, resetEmulators, signIn } from './harness.ts';

beforeEach(resetEmulators);

// @verifies AUTH-007
test('calls without a signed-in user are refused', async () => {
  const r = await call('bootstrapSession', {});
  assert.equal(r.ok, false);
  assert.equal(!r.ok && r.status, 'UNAUTHENTICATED');
});

// @verifies AUTH-003
test('a phone number with no account is told it has no role yet', async () => {
  const vendor = await signIn('newbie', '+911111111111');
  const r = await call('bootstrapSession', {}, vendor);
  assert.ok(r.ok);
  assert.equal(r.result.role, 'none');
});

// @verifies AUTH-004, GEN-004, AUTH-007
test('only the configured phone number becomes admin, and the admin claim is set on the server', async () => {
  const admin = await signIn('adminUid', ADMIN_PHONE);
  const r = await call('bootstrapSession', {}, admin);
  assert.ok(r.ok);
  assert.equal(r.result.role, 'admin');
  assert.deepEqual((await adminAuth.getUser('adminUid')).customClaims, { role: 'admin' });
  assert.equal((await adminDb.doc('users/adminUid').get()).data()?.role, 'admin');
  // a second phone number cannot become admin by asking
  const other = await signIn('other', '+912222222222');
  assert.equal((await call('bootstrapSession', { role: 'admin' }, other) as any).result.role, 'none');
  assert.equal((await adminAuth.getUser('other')).customClaims, undefined);
});

// @verifies REG-001
test('sign-up needs valid details and consent', async () => {
  const v = await signIn('v1', '+913333333333');
  const bad = await call('registerVendor', { ...VALID_SIGNUP, name: 'R', address: '' }, v);
  assert.ok(!bad.ok);
  assert.equal(bad.status, 'INVALID_ARGUMENT');
  assert.deepEqual(bad.details.errors, { name: 'length', address: 'required' });
  const noConsent = await call('registerVendor', { ...VALID_SIGNUP, consent: false }, v);
  assert.ok(!noConsent.ok);
  assert.equal(noConsent.message, 'consent-required');
  assert.equal((await adminDb.doc('vendors/v1').get()).exists, false);
});

// @verifies REG-002, SEC-008, AUTH-007
test('sign-up creates a pending vendor, sets the pending claim, records consent and alerts the admin', async () => {
  await call('bootstrapSession', {}, await signIn('adminUid', ADMIN_PHONE));
  const v = await signIn('v1', '+913333333333');
  const r = await call('registerVendor', VALID_SIGNUP, v);
  assert.ok(r.ok, JSON.stringify(r));
  assert.equal(r.result.status, 'pending');
  const doc = (await adminDb.doc('vendors/v1').get()).data()!;
  assert.equal(doc.status, 'pending');
  assert.equal(doc.phone, '+913333333333');
  assert.ok(doc.consentAt && doc.createdAt);
  assert.deepEqual((await adminAuth.getUser('v1')).customClaims, { role: 'vendor', status: 'pending' });
  const alerts = await adminDb.collection('alerts').get();
  assert.equal(alerts.size, 1);
  assert.equal(alerts.docs[0].data().type, 'new_signup');
  assert.equal(alerts.docs[0].data().read, false);
  assert.equal(alerts.docs[0].data().payload.name, 'Ravi Kumar');
  const session = await call('bootstrapSession', {}, v);
  assert.deepEqual([session.ok && session.result.role, session.ok && session.result.status], ['vendor', 'pending']);
});

// @verifies REG-008
test('a second sign-up for the same phone number is refused', async () => {
  const v = await signIn('v1', '+913333333333');
  assert.ok((await call('registerVendor', VALID_SIGNUP, v)).ok);
  const again = await call('registerVendor', { ...VALID_SIGNUP, name: 'Someone Else' }, v);
  assert.ok(!again.ok);
  assert.equal(again.status, 'ALREADY_EXISTS');
  assert.equal((await adminDb.doc('vendors/v1').get()).data()?.name, 'Ravi Kumar');
});

// @verifies REG-007
test('a rejected vendor can resubmit and the earlier rejection stays in the history', async () => {
  const v = await signIn('v1', '+913333333333');
  assert.ok((await call('registerVendor', VALID_SIGNUP, v)).ok);
  await adminDb.doc('vendors/v1').update({
    status: 'rejected', statusReason: 'Address unclear',
    statusHistory: [{ status: 'pending', reason: null, at: new Date() }, { status: 'rejected', reason: 'Address unclear', at: new Date() }],
  });
  const r = await call('registerVendor', { ...VALID_SIGNUP, address: '12 Main Road, Kukatpally, Hyderabad' }, v);
  assert.ok(r.ok, JSON.stringify(r));
  assert.equal(r.result.kind, 'resubmitted');
  const doc = (await adminDb.doc('vendors/v1').get()).data()!;
  assert.equal(doc.status, 'pending');
  assert.deepEqual(doc.statusHistory.map((h: any) => h.status), ['pending', 'rejected', 'pending']);
  assert.equal(doc.statusHistory[1].reason, 'Address unclear');
});

// @verifies AUTH-004
test('the admin phone number cannot sign up as a vendor', async () => {
  const admin = await signIn('adminUid', ADMIN_PHONE);
  const r = await call('registerVendor', VALID_SIGNUP, admin);
  assert.ok(!r.ok);
  assert.equal(r.status, 'FAILED_PRECONDITION');
});
