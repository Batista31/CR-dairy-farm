// Verifies: NFR-001, NFR-003, ADB-008
// 200 vendors x 4 deliveries a day: totals stay correct and the dashboard reads stay fast (server side).
import { before, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminCaller, adminDb, call, resetEmulators, todayIst } from './harness.ts';

const VENDORS = 200;
const PER_VENDOR = 10 + 5 + 2.5 + 1; // liters a vendor logs in a day
const month = () => todayIst().slice(0, 7);

before(async () => {
  await resetEmulators();
  const date = todayIst();
  const slots: [string, number][] = [['morning', 10], ['evening', 5], ['extra1', 2.5], ['extra2', 1]];
  let batch = adminDb.batch();
  let n = 0;
  const flush = async () => {
    await batch.commit();
    batch = adminDb.batch();
    n = 0;
  };
  for (let i = 1; i <= VENDORS; i++) {
    const uid = `vendor${String(i).padStart(3, '0')}`;
    batch.set(adminDb.doc(`vendors/${uid}`), { name: `Vendor ${i}`, shopName: `Shop ${i}`, status: 'active', phone: `+91${String(9000000000 + i)}` });
    n++;
    for (const [slot, liters] of slots) {
      batch.set(adminDb.doc(`entries/${uid}_${date.replaceAll('-', '')}_${slot}`), {
        vendorId: uid, date, month: month(), slot, liters, status: 'active', receivedAt: new Date(), capturedAt: new Date(), flags: [], editFlagOpen: false, revision: 1,
      });
      n++;
    }
    if (n >= 400) await flush();
  }
  if (n > 0) await flush();
});

// @verifies NFR-003, ADB-008
test('200 vendors with 4 deliveries each: a full recompute finishes well inside the nightly job limit and totals are exact', async () => {
  const admin = await adminCaller();
  const started = Date.now();
  const r = await call('recomputeTotals', {}, admin);
  const seconds = (Date.now() - started) / 1000;
  assert.ok(r.ok, JSON.stringify(r));
  console.log(`recompute of ${VENDORS} vendors x 2 months took ${seconds.toFixed(1)} s`);
  assert.ok(seconds < 240, `recompute took ${seconds} s`);
  const farm = (await adminDb.doc(`farmDaily/${todayIst()}`).get()).data()!;
  assert.deepEqual([farm.liters, farm.entryCount, farm.vendorsLogged], [VENDORS * PER_VENDOR, VENDORS * 4, VENDORS]);
  const farmMonth = (await adminDb.doc(`farmMonthly/${month()}`).get()).data()!;
  assert.deepEqual([farmMonth.liters, farmMonth.entryCount], [VENDORS * PER_VENDOR, VENDORS * 4]);
});

// @verifies NFR-001
test('the admin dashboard reads (every vendor\'s month totals, the day\'s entries) return within 2 seconds', async () => {
  let t = Date.now();
  const totals = await adminDb.collection('monthlyTotals').where('month', '==', month()).get();
  const totalsMs = Date.now() - t;
  assert.equal(totals.size, VENDORS);
  t = Date.now();
  const day = await adminDb.collection('entries').where('date', '==', todayIst()).get();
  const dayMs = Date.now() - t;
  assert.equal(day.size, VENDORS * 4);
  console.log(`month totals read ${totalsMs} ms, day entries read ${dayMs} ms`);
  assert.ok(totalsMs < 2000, `totals read took ${totalsMs} ms`);
  assert.ok(dayMs < 2000, `day read took ${dayMs} ms`);
});
