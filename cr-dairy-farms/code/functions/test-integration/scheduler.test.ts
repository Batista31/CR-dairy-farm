// Verifies: SET-001, SET-002, SET-003, SET-005, NTF-002, NTF-005, ADB-005, DATA-014
import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminCaller, adminDb, call, newVendor, resetEmulators } from './harness.ts';

beforeEach(resetEmulators);

const ist = (iso: string) => Date.parse(`${iso}+05:30`);
const DAY = '2026-12-10';

async function entry(vendor: string, slot: string, date = DAY, status = 'active') {
  await adminDb.doc(`entries/${vendor}_${date.replaceAll('-', '')}_${slot}`).set({ vendorId: vendor, date, month: date.slice(0, 7), slot, liters: 5, status, flags: [], editFlagOpen: false, revision: 1, receivedAt: new Date() });
}
const markers = async () => (await adminDb.collection('schedulerMarkers').get()).docs.map((d) => d.id).sort();
const alerts = async (type: string) => (await adminDb.collection('alerts').get()).docs.map((d) => d.data()).filter((a) => a.type === type);

// @verifies SET-001, SET-002, SET-005
test('only the admin can change settings; they are validated, stored and audited', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  const ok = { morningReminder: '08:30', eveningReminder: '19:30', missedCutoff: '22:00', remindersEnabled: true };
  const denied = await call('updateSettings', ok, v);
  assert.ok(!denied.ok);
  assert.equal(denied.status, 'PERMISSION_DENIED');
  const bad = await call('updateSettings', { ...ok, morningReminder: '20:00' }, admin);
  assert.ok(!bad.ok);
  assert.equal(bad.message, 'invalid-order');
  assert.equal((await adminDb.doc('settings/app').get()).exists, false);
  assert.ok((await call('updateSettings', ok, admin)).ok);
  assert.deepEqual((await adminDb.doc('settings/app').get()).data(), ok);
  const log = (await adminDb.collection('auditLog').get()).docs.map((d) => d.data()).filter((a) => a.action === 'change_settings');
  assert.equal(log.length, 1);
  assert.equal(log[0].before.morningReminder, '09:00', 'the audit shows the defaults it replaced');
  assert.equal(log[0].after.morningReminder, '08:30');
  assert.equal(((await call('updateSettings', ok, admin)) as any).result.changed, false, 'saving the same values is not logged again');
  assert.equal((await adminDb.collection('auditLog').get()).docs.filter((d) => d.data().action === 'change_settings').length, 1);
});

// @verifies NTF-002, DATA-014
test('the Morning reminder is planned for vendors who have not logged, and only once per day', async () => {
  const admin = await adminCaller();
  await newVendor('a', '+911111111111', 'active');
  await newVendor('b', '+912222222222', 'active');
  await newVendor('p', '+913333333333');
  await entry('a', 'morning');
  const first = await call('runSchedulerNow', { nowMs: ist(`${DAY}T09:05:00`) }, admin);
  assert.ok(first.ok, JSON.stringify(first));
  assert.deepEqual(first.result.reminders, [{ kind: 'reminder_morning', vendors: 1 }], 'only b: a has logged, p is not active');
  assert.deepEqual(await markers(), [`${DAY}_morning_reminder`]);
  const second = await call('runSchedulerNow', { nowMs: ist(`${DAY}T09:20:00`) }, admin);
  assert.ok(second.ok);
  assert.deepEqual(second.result.reminders, [], 'the next 15-minute check sends nothing');
});

// @verifies NTF-002, SET-002
test('reminders stop when the admin switches them off, and the Evening one follows the Evening time', async () => {
  const admin = await adminCaller();
  await newVendor('a', '+911111111111', 'active');
  assert.ok((await call('updateSettings', { morningReminder: '09:00', eveningReminder: '20:00', missedCutoff: '23:59', remindersEnabled: false }, admin)).ok);
  const off = await call('runSchedulerNow', { nowMs: ist(`${DAY}T09:05:00`) }, admin);
  assert.ok(off.ok);
  assert.deepEqual(off.result.reminders, []);
  assert.deepEqual(await markers(), []);
  assert.ok((await call('updateSettings', { morningReminder: '09:00', eveningReminder: '20:00', missedCutoff: '23:59', remindersEnabled: true }, admin)).ok);
  const evening = await call('runSchedulerNow', { nowMs: ist(`${DAY}T20:05:00`) }, admin);
  assert.ok(evening.ok);
  assert.deepEqual(evening.result.reminders, [{ kind: 'reminder_evening', vendors: 1 }]);
});

// @verifies SET-003
test('a changed Evening time applies from the next check (19:00 instead of 20:00)', async () => {
  const admin = await adminCaller();
  await newVendor('a', '+911111111111', 'active');
  assert.ok((await call('updateSettings', { morningReminder: '09:00', eveningReminder: '19:00', missedCutoff: '23:59', remindersEnabled: true }, admin)).ok);
  const before = await call('runSchedulerNow', { nowMs: ist(`${DAY}T18:50:00`) }, admin);
  assert.ok(before.ok);
  assert.deepEqual(before.result.reminders, []);
  const at = await call('runSchedulerNow', { nowMs: ist(`${DAY}T19:05:00`) }, admin);
  assert.ok(at.ok);
  assert.deepEqual(at.result.reminders, [{ kind: 'reminder_evening', vendors: 1 }]);
});

// @verifies NTF-005, ADB-005
test('the missed digest goes to the admin after the cutoff, lists who missed what, and is not repeated', async () => {
  const admin = await adminCaller();
  await newVendor('a', '+911111111111', 'active');
  await newVendor('b', '+912222222222', 'active');
  await entry('a', 'morning');
  await entry('a', 'evening');
  await entry('b', 'morning');
  const early = await call('runSchedulerNow', { nowMs: ist(`${DAY}T23:50:00`) }, admin);
  assert.ok(early.ok);
  assert.deepEqual(early.result.digests, []);
  const sent = await call('runSchedulerNow', { nowMs: ist('2026-12-11T00:00:00') }, admin);
  assert.ok(sent.ok, JSON.stringify(sent));
  assert.deepEqual(sent.result.digests, [{ date: DAY, missed: 1 }]);
  const a = await alerts('missed_digest');
  assert.equal(a.length, 1);
  assert.deepEqual([a[0].payload.date, a[0].payload.count, a[0].payload.vendors], [DAY, 1, 1]);
  const again = await call('runSchedulerNow', { nowMs: ist('2026-12-11T00:15:00') }, admin);
  assert.ok(again.ok);
  assert.deepEqual(again.result.digests, []);
  assert.equal((await alerts('missed_digest')).length, 1);
});

// @verifies NTF-005
test('when nothing was missed there is no alert, but the day is still marked as done', async () => {
  const admin = await adminCaller();
  await newVendor('a', '+911111111111', 'active');
  await entry('a', 'morning');
  await entry('a', 'evening');
  const r = await call('runSchedulerNow', { nowMs: ist('2026-12-11T00:00:00') }, admin);
  assert.ok(r.ok);
  assert.deepEqual(r.result.digests, [{ date: DAY, missed: 0 }]);
  assert.equal((await alerts('missed_digest')).length, 0);
  assert.ok((await markers()).includes(`${DAY}_missed_digest`));
});

// @verifies AUTH-004
test('only the admin can run the scheduler', async () => {
  const v = await newVendor('a', '+911111111111', 'active');
  const r = await call('runSchedulerNow', {}, v);
  assert.ok(!r.ok);
  assert.equal(r.status, 'PERMISSION_DENIED');
});
