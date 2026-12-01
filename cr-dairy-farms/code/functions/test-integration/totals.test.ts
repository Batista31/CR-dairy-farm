// Verifies: ADB-008, DATA-005, EDT-008, LOG-009, PRC-002, PRC-003, AUTH-004
import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminCaller, adminDb, call, newVendor, photoPath, resetEmulators, todayIst, uploadPhoto } from './harness.ts';

beforeEach(resetEmulators);

const month = () => todayIst().slice(0, 7);
const GPS = { lat: 17.4, lng: 78.4, accuracy: 9 };

async function waitFor<T>(read: () => Promise<T>, ok: (v: T) => boolean, ms = 15_000): Promise<T> {
  const end = Date.now() + ms;
  for (;;) {
    const v = await read();
    if (ok(v) || Date.now() > end) return v;
    await new Promise((r) => setTimeout(r, 250));
  }
}
const monthly = async (vendor: string) => (await adminDb.doc(`monthlyTotals/${vendor}_${month()}`).get()).data();

async function log(caller: Awaited<ReturnType<typeof newVendor>>, slot: string, liters: number) {
  await uploadPhoto(photoPath(caller.uid, todayIst(), slot));
  const r = await call('createEntry', { slot, liters, photoPath: photoPath(caller.uid, todayIst(), slot), capturedAtMs: Date.now() - 1000, gps: GPS, clientRequestId: `req-${caller.uid}-${slot}-01`, offline: false }, caller);
  assert.ok(r.ok, JSON.stringify(r));
}

// @verifies ADB-008, DATA-005
test('totals appear within seconds of an entry: vendor day and month, farm day and month', async () => {
  const v1 = await newVendor('v1', '+913333333333', 'active');
  const v2 = await newVendor('v2', '+914444444444', 'active');
  await log(v1, 'morning', 12.5);
  await log(v1, 'evening', 10);
  await log(v2, 'morning', 5.5);
  const m = await waitFor(() => monthly('v1'), (d) => d?.liters === 22.5);
  assert.deepEqual([m?.liters, m?.entryCount, m?.daysLogged, m?.amount, m?.unpricedEntries], [22.5, 2, 1, null, 2]);
  const day = (await adminDb.doc(`dailyTotals/v1_${todayIst()}`).get()).data();
  assert.deepEqual([day?.liters, day?.entryCount, day?.month], [22.5, 2, month()]);
  const farm = await waitFor(async () => (await adminDb.doc(`farmDaily/${todayIst()}`).get()).data(), (d) => d?.liters === 28);
  assert.deepEqual([farm?.liters, farm?.entryCount, farm?.vendorsLogged], [28, 3, 2]);
  const farmMonth = await waitFor(async () => (await adminDb.doc(`farmMonthly/${month()}`).get()).data(), (d) => d?.liters === 28);
  assert.deepEqual([farmMonth?.liters, farmMonth?.entryCount], [28, 3]);
});

// @verifies LOG-009, EDT-008
test('voiding an entry or changing its liters changes every total', async () => {
  const v1 = await newVendor('v1', '+913333333333', 'active');
  await log(v1, 'morning', 12.5);
  await log(v1, 'evening', 10);
  await waitFor(() => monthly('v1'), (d) => d?.liters === 22.5);
  const id = (slot: string) => `v1_${todayIst().replaceAll('-', '')}_${slot}`;
  await adminDb.doc(`entries/${id('evening')}`).update({ liters: 12 });
  assert.equal((await waitFor(() => monthly('v1'), (d) => d?.liters === 24.5))?.liters, 24.5);
  await adminDb.doc(`entries/${id('evening')}`).update({ status: 'voided' });
  const after = await waitFor(() => monthly('v1'), (d) => d?.liters === 12.5);
  assert.deepEqual([after?.liters, after?.entryCount], [12.5, 1]);
  assert.equal((await waitFor(async () => (await adminDb.doc(`farmMonthly/${month()}`).get()).data(), (d) => d?.liters === 12.5))?.liters, 12.5);
});

// @verifies PRC-002, PRC-003
test('the month amount is computed only when every entry has a rate', async () => {
  const v1 = await newVendor('v1', '+913333333333', 'active');
  await log(v1, 'morning', 10);
  await waitFor(() => monthly('v1'), (d) => d?.liters === 10);
  await adminDb.doc('rates/v1/history/r1').set({ ratePerLiter: 50, effectiveFrom: '2020-01-01', effectiveTo: null, setAt: new Date() });
  const admin = await adminCaller();
  assert.ok((await call('recomputeTotals', {}, admin)).ok);
  const priced = await waitFor(() => monthly('v1'), (d) => d?.amount === 500);
  assert.deepEqual([priced?.amount, priced?.pricedEntries, priced?.unpricedEntries], [500, 1, 0]);
  await adminDb.doc('rates/v1/history/r1').update({ effectiveFrom: '2099-01-01' });
  assert.ok((await call('recomputeTotals', {}, admin)).ok);
  assert.equal((await waitFor(() => monthly('v1'), (d) => d?.amount === null))?.amount, null);
});

// @verifies ADB-008
test('the repair job corrects totals that drifted, and only the admin can run it', async () => {
  const v1 = await newVendor('v1', '+913333333333', 'active');
  await log(v1, 'morning', 10);
  await waitFor(() => monthly('v1'), (d) => d?.liters === 10);
  await adminDb.doc(`monthlyTotals/v1_${month()}`).update({ liters: 9999 });
  const refused = await call('recomputeTotals', {}, v1);
  assert.ok(!refused.ok);
  assert.equal(refused.status, 'PERMISSION_DENIED');
  const admin = await adminCaller();
  const bad = await call('recomputeTotals', { months: ['soon'] }, admin);
  assert.ok(!bad.ok);
  const r = await call('recomputeTotals', {}, admin);
  assert.ok(r.ok);
  assert.equal((await monthly('v1'))?.liters, 10);
});
