// Verifies: AUTH-009, AUTH-001, AUTH-003, AUTH-004, AUTH-007, GEN-004, REG-001, REG-002, REG-006, REG-007, REG-008, VMG-002
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { claimsFor, isAdminEmail, planRegistration, resolveSession } from '../src/domain/session.ts';
import { normalizePhone, optionalText, validateProfile, validateReason, validateSignup } from '../src/domain/validation.ts';
import type { VendorRecord } from '../src/domain/types.ts';

const signup = JSON.parse(readFileSync(new URL('../../contract/vectors/signup.json', import.meta.url), 'utf8'));
const ADMIN = '+919876543210';
const input = { name: 'Ravi', shopName: 'Ravi Milk Centre', address: '12 Main Road', area: '', language: 'en' as const };

// @verifies REG-001
test('signup validation follows the shared vectors (Dart and TypeScript agree)', () => {
  for (const c of signup.cases) {
    const r = validateSignup(c.input);
    assert.deepEqual(r.ok ? {} : r.errors, c.errors, JSON.stringify(c.input).slice(0, 80));
  }
});

// @verifies REG-001
test('valid signup is trimmed and keeps Telugu text exactly as typed', () => {
  const r = validateSignup({ name: '  రవి కుమార్ ', shopName: 'రవి పాల కేంద్రం', address: '12, మెయిన్ రోడ్', area: '', language: 'te' });
  assert.ok(r.ok);
  assert.equal(r.value.name, 'రవి కుమార్');
});

// @verifies VMG-002
test('the admin profile edit uses the same name, shop, address and area rules', () => {
  assert.ok(validateProfile({ name: 'Ravi', shopName: 'Shop', address: '12 Main Road', area: '' }).ok);
  const bad = validateProfile({ name: 'R', shopName: 'Shop', address: '12 Main Road', area: '' });
  assert.deepEqual(bad.ok ? {} : bad.errors, { name: 'length' });
});

// @verifies REG-006
test('a reason needs at least 5 characters and at most 200', () => {
  assert.deepEqual(validateReason('abcd'), { ok: false, code: 'length' });
  assert.deepEqual(validateReason('   '), { ok: false, code: 'required' });
  assert.deepEqual(validateReason(undefined), { ok: false, code: 'required' });
  assert.deepEqual(validateReason(' Address unclear '), { ok: true, value: 'Address unclear' });
  assert.deepEqual(validateReason('x'.repeat(201)), { ok: false, code: 'length' });
  assert.deepEqual(optionalText(''), { ok: true, value: null });
  assert.deepEqual(optionalText('x'.repeat(201)), { ok: false });
});

// @verifies AUTH-001
test('only +91 followed by 10 digits is accepted as a phone number', () => {
  assert.equal(normalizePhone('+91 98765 43210'), '+919876543210');
  assert.equal(normalizePhone('+919876543210'), '+919876543210');
  for (const bad of ['9876543210', '+9198765432', '+9198765432101', '+449876543210', '', null, 5]) assert.equal(normalizePhone(bad), null, String(bad));
});

// @verifies AUTH-003, AUTH-004, GEN-004
test('exactly one phone number is the admin; vendors are recognised by their record; others still have to sign up', () => {
  assert.deepEqual(resolveSession(ADMIN, ADMIN, null), { role: 'admin' });
  assert.deepEqual(resolveSession('+911111111111', ADMIN, { status: 'active' }), { role: 'vendor', status: 'active' });
  assert.deepEqual(resolveSession('+911111111111', ADMIN, { status: 'pending' }), { role: 'vendor', status: 'pending' });
  assert.deepEqual(resolveSession('+911111111111', ADMIN, null), { role: 'none' });
  assert.deepEqual(resolveSession(null, ADMIN, null), { role: 'none' });
});

// @verifies AUTH-004
test('with no admin number configured, nobody can become admin', () => {
  assert.deepEqual(resolveSession('', '', null), { role: 'none' });
  assert.deepEqual(resolveSession(ADMIN, '', null), { role: 'none' });
});

// @verifies AUTH-007
test('role and status are carried as custom claims; people without an account get none', () => {
  assert.deepEqual(claimsFor({ role: 'admin' }), { role: 'admin' });
  assert.deepEqual(claimsFor({ role: 'vendor', status: 'deactivated' }), { role: 'vendor', status: 'deactivated' });
  assert.equal(claimsFor({ role: 'none' }), null);
});

// @verifies REG-002
test('a new phone number becomes a pending vendor with consent time and history', () => {
  const plan = planRegistration(null, input, '+911111111111', 1000);
  assert.ok(plan.ok);
  assert.equal(plan.kind, 'created');
  assert.equal(plan.vendor.status, 'pending');
  assert.equal(plan.vendor.consentAtMs, 1000);
  assert.deepEqual(plan.vendor.statusHistory, [{ status: 'pending', reason: null, atMs: 1000 }]);
  assert.equal(plan.vendor.approvedAtMs, null);
});

// @verifies REG-007
test('a rejected vendor can resubmit; the rejection reason stays in the history', () => {
  const rejected: VendorRecord = {
    ...(planRegistration(null, input, '+911111111111', 1000) as { vendor: VendorRecord }).vendor,
    status: 'rejected', statusReason: 'Address unclear',
    statusHistory: [{ status: 'pending', reason: null, atMs: 1000 }, { status: 'rejected', reason: 'Address unclear', atMs: 2000 }],
  };
  const plan = planRegistration(rejected, { ...input, address: '12 Main Road, Kukatpally' }, '+911111111111', 3000);
  assert.ok(plan.ok);
  assert.equal(plan.kind, 'resubmitted');
  assert.equal(plan.vendor.status, 'pending');
  assert.equal(plan.vendor.statusReason, null);
  assert.equal(plan.vendor.address, '12 Main Road, Kukatpally');
  assert.deepEqual(plan.vendor.statusHistory.map((h) => [h.status, h.reason]), [['pending', null], ['rejected', 'Address unclear'], ['pending', null]]);
});

// @verifies REG-008
test('an existing pending, active or deactivated account is never overwritten by a second signup', () => {
  const base = (planRegistration(null, input, '+911111111111', 1000) as { vendor: VendorRecord }).vendor;
  for (const status of ['pending', 'active', 'deactivated'] as const) {
    assert.deepEqual(planRegistration({ ...base, status }, input, '+911111111111', 2000), { ok: false, code: 'already-exists', status });
  }
});

const emailToken = (over: Record<string, unknown> = {}) => ({ email: 'Admin@Farm.test', email_verified: true, firebase: { sign_in_provider: 'password' }, ...over });

// @verifies AUTH-009
test('the admin e-mail counts only when verified, signed in with a password, and equal to the configured address', () => {
  assert.equal(isAdminEmail(emailToken(), 'admin@farm.test'), true, 'case and spaces do not matter');
  assert.equal(isAdminEmail(emailToken({ email_verified: false }), 'admin@farm.test'), false);
  assert.equal(isAdminEmail(emailToken({ firebase: { sign_in_provider: 'phone' } }), 'admin@farm.test'), false);
  assert.equal(isAdminEmail(emailToken({ email: 'other@farm.test' }), 'admin@farm.test'), false);
  assert.equal(isAdminEmail(emailToken(), ''), false, 'nothing configured: nobody is admin by e-mail');
  assert.equal(isAdminEmail(undefined, 'admin@farm.test'), false);
});

// @verifies AUTH-009, AUTH-004
test('admin by e-mail resolves to admin with no phone number at all', () => {
  assert.deepEqual(resolveSession(null, ADMIN, null, true), { role: 'admin' });
  assert.deepEqual(resolveSession(null, ADMIN, null, false), { role: 'none' });
});
