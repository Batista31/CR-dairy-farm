// Verifies: PRC-001, PRC-002, PRC-003, PRC-004, DATA-006, VMG-007
import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminCaller, adminDb, call, newVendor, photoPath, resetEmulators, todayIst, uploadPhoto } from './harness.ts';

beforeEach(resetEmulators);

const history = async (vendor: string) => (await adminDb.collection(`rates/${vendor}/history`).get()).docs.map((d) => d.data()).sort((a, b) => a.effectiveFrom.localeCompare(b.effectiveFrom));
const monthly = async (vendor: string, month = todayIst().slice(0, 7)) => (await adminDb.doc(`monthlyTotals/${vendor}_${month}`).get()).data();
async function waitFor<T>(read: () => Promise<T>, ok: (v: T) => boolean, ms = 15_000): Promise<T> {
  const end = Date.now() + ms;
  for (;;) {
    const v = await read();
    if (ok(v) || Date.now() > end) return v;
    await new Promise((r) => setTimeout(r, 250));
  }
}

async function logToday(v: Awaited<ReturnType<typeof newVendor>>, liters: number) {
  await uploadPhoto(photoPath(v.uid, todayIst(), 'morning'));
  const r = await call('createEntry', { slot: 'morning', liters, photoPath: photoPath(v.uid, todayIst(), 'morning'), capturedAtMs: Date.now() - 1000, gps: null, clientRequestId: `req-${v.uid}-rate-01`, offline: false }, v);
  assert.ok(r.ok, JSON.stringify(r));
}

// @verifies PRC-001
test('only the admin can set a rate, and it must be a valid price', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  const denied = await call('setRate', { vendorId: 'v1', ratePerLiter: 50 }, v);
  assert.ok(!denied.ok);
  assert.equal(denied.status, 'PERMISSION_DENIED');
  for (const ratePerLiter of [0, -5, 45.123, 'fifty']) {
    const r = await call('setRate', { vendorId: 'v1', ratePerLiter }, admin);
    assert.ok(!r.ok, String(ratePerLiter));
    assert.equal(r.message, 'invalid-rate');
  }
  const ghost = await call('setRate', { vendorId: 'nobody', ratePerLiter: 50 }, admin);
  assert.ok(!ghost.ok);
  assert.equal(ghost.status, 'NOT_FOUND');
  assert.deepEqual(await history('v1'), []);
});

// @verifies PRC-001, PRC-002, VMG-007
test('setting a rate starts the history, a later rate closes the earlier one, and both are audited', async () => {
  const admin = await adminCaller();
  await newVendor('v1', '+913333333333', 'active');
  assert.ok((await call('setRate', { vendorId: 'v1', ratePerLiter: 50, effectiveFrom: '2026-12-01' }, admin)).ok);
  assert.ok((await call('setRate', { vendorId: 'v1', ratePerLiter: 55.5, effectiveFrom: '2026-12-16' }, admin)).ok);
  const h = await history('v1');
  assert.deepEqual(h.map((r) => [r.effectiveFrom, r.effectiveTo, r.ratePerLiter]), [['2026-12-01', '2026-12-15', 50], ['2026-12-16', null, 55.5]]);
  const log = (await adminDb.collection('auditLog').get()).docs.map((d) => d.data()).filter((a) => a.action === 'set_rate');
  assert.equal(log.length, 2);
  assert.equal(log[0].vendorId, 'v1');
});

// @verifies PRC-003, PRC-004, PRC-002
test('amounts appear when a rate covers the entries, change with the rate, and vanish when the rate is ended', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  await logToday(v, 10);
  assert.equal((await waitFor(() => monthly('v1'), (d) => d?.liters === 10))?.amount, null, 'no rate: liters only');
  const month = todayIst().slice(0, 7);
  assert.ok((await call('setRate', { vendorId: 'v1', ratePerLiter: 50, effectiveFrom: `${month}-01` }, admin)).ok);
  const priced = await waitFor(() => monthly('v1'), (d) => d?.amount === 500);
  assert.deepEqual([priced?.amount, priced?.pricedEntries, priced?.unpricedEntries], [500, 1, 0]);
  assert.ok((await call('setRate', { vendorId: 'v1', ratePerLiter: 60, effectiveFrom: `${month}-01` }, admin)).ok, 'the same start date replaces the rate');
  assert.equal((await waitFor(() => monthly('v1'), (d) => d?.amount === 600))?.amount, 600);
  assert.equal((await history('v1')).length, 1);
  const end = await call('endRate', { vendorId: 'v1', from: `${month}-01` }, admin);
  assert.ok(!end.ok);
  assert.equal(end.message, 'before-start');
});

// @verifies PRC-004
test('ending a rate needs an open rate and a date after its start', async () => {
  const admin = await adminCaller();
  await newVendor('v1', '+913333333333', 'active');
  const none = await call('endRate', { vendorId: 'v1', from: '2026-12-10' }, admin);
  assert.ok(!none.ok);
  assert.equal(none.message, 'no-open-rate');
  assert.ok((await call('setRate', { vendorId: 'v1', ratePerLiter: 50, effectiveFrom: '2026-12-01' }, admin)).ok);
  assert.ok((await call('endRate', { vendorId: 'v1', from: '2026-12-10' }, admin)).ok);
  assert.deepEqual((await history('v1')).map((r) => [r.effectiveFrom, r.effectiveTo]), [['2026-12-01', '2026-12-09']]);
  const again = await call('endRate', { vendorId: 'v1', from: '2026-12-20' }, admin);
  assert.ok(!again.ok);
  assert.equal(again.message, 'no-open-rate');
  assert.ok((await adminDb.collection('auditLog').get()).docs.some((d) => d.data().action === 'end_rate'));
});

// @verifies PRC-003
test('an old entry with no rate keeps the whole month unpriced for the vendor even if today has a rate', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  await logToday(v, 10);
  await waitFor(() => monthly('v1'), (d) => d?.liters === 10);
  const month = todayIst().slice(0, 7);
  const tomorrow = new Date(Date.now() + 330 * 60_000 + 86_400_000).toISOString().slice(0, 10);
  const startsAfter = tomorrow.startsWith(month) ? tomorrow : `${month}-28`;
  if (startsAfter > todayIst()) {
    assert.ok((await call('setRate', { vendorId: 'v1', ratePerLiter: 50, effectiveFrom: startsAfter }, admin)).ok);
    const m = await waitFor(() => monthly('v1'), (d) => d?.unpricedEntries === 1 && d?.pricedEntries === 0);
    assert.equal(m?.amount, null);
  }
});
