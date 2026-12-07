// Verifies: AUTH-009, AUTH-004, AUTH-007
import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { ADMIN_EMAIL, VALID_SIGNUP, adminAuth, adminDb, call, resetEmulators, signInWithEmail } from './harness.ts';

beforeEach(resetEmulators);

// @verifies AUTH-009, AUTH-004
test('the verified admin e-mail with a password becomes admin, with the claim set on the server', async () => {
  const admin = await signInWithEmail('mailAdmin', ADMIN_EMAIL, 'a-long-password-1', true);
  const r = await call('bootstrapSession', {}, admin);
  assert.ok(r.ok, JSON.stringify(r));
  assert.equal(r.result.role, 'admin');
  assert.deepEqual((await adminAuth.getUser('mailAdmin')).customClaims, { role: 'admin' });
  assert.equal((await adminDb.doc('users/mailAdmin').get()).data()?.role, 'admin');
});

// @verifies AUTH-009
test('an admin who signed in by e-mail can use admin-only functions', async () => {
  const admin = await signInWithEmail('mailAdmin', ADMIN_EMAIL, 'a-long-password-1', true);
  await call('bootstrapSession', {}, admin);
  assert.ok((await call('bootstrapSession', {}, admin)).ok);
  const r = await call('updateSettings', {}, admin);
  assert.ok(r.ok || (r.status !== 'PERMISSION_DENIED' && r.status !== 'UNAUTHENTICATED'), JSON.stringify(r));
});

// @verifies AUTH-009, AUTH-007
test('the admin e-mail is not trusted until it is verified: anyone could have registered it', async () => {
  const imposter = await signInWithEmail('imposter', ADMIN_EMAIL, 'a-long-password-1', false);
  const r = await call('bootstrapSession', {}, imposter);
  assert.equal(!r.ok && r.status, 'UNAUTHENTICATED');
  assert.equal((await adminAuth.getUser('imposter')).customClaims, undefined);
  const denied = await call('updateSettings', {}, imposter);
  assert.ok(!denied.ok && ['PERMISSION_DENIED', 'UNAUTHENTICATED'].includes(denied.status), JSON.stringify(denied));
});

// @verifies AUTH-009
test('any other e-mail account has no role and no access', async () => {
  const other = await signInWithEmail('other', 'someone@example.test', 'a-long-password-1', true);
  assert.equal((await call('bootstrapSession', {}, other)).ok, false);
  const denied = await call('updateSettings', {}, other);
  assert.ok(!denied.ok && ['PERMISSION_DENIED', 'UNAUTHENTICATED'].includes(denied.status), JSON.stringify(denied));
  assert.equal((await adminAuth.getUser('other')).customClaims, undefined);
});

// @verifies AUTH-009
test('the admin e-mail account cannot register as a vendor', async () => {
  const admin = await signInWithEmail('mailAdmin', ADMIN_EMAIL, 'a-long-password-1', true);
  const r = await call('registerVendor', VALID_SIGNUP, admin);
  assert.ok(!r.ok);
  assert.equal(r.message, 'admin-cannot-register');
  assert.equal((await adminDb.doc('vendors/mailAdmin').get()).exists, false);
});
