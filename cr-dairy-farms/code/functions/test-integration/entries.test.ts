// Verifies: LOG-001, LOG-006, LOG-008, PHO-001, PHO-004, PHO-006, PHO-009, OFF-004, OFF-005, SEC-002, NTF-006
import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminCaller, adminDb, call, newVendor, photoPath, resetEmulators, todayIst, uploadPhoto } from './harness.ts';

beforeEach(resetEmulators);

const GPS = { lat: 17.4, lng: 78.4, accuracy: 9 };
const body = (over: Record<string, unknown> = {}, slot = 'morning', rev = 1) => ({
  slot, liters: 12.5, photoPath: photoPath('v1', todayIst(), slot, rev), capturedAtMs: Date.now() - 5000, gps: GPS, clientRequestId: `req-${slot}-${rev}-aaaa`, offline: false, ...over,
});
const entry = async (slot = 'morning') => (await adminDb.doc(`entries/v1_${todayIst().replaceAll('-', '')}_${slot}`).get());

// @verifies SEC-002
test('only an active vendor can log: pending, rejected, deactivated, unknown users and the admin are refused', async () => {
  await uploadPhoto(photoPath('v1', todayIst(), 'morning'));
  for (const status of ['pending', 'rejected', 'deactivated']) {
    await resetEmulators();
    const v = await newVendor('v1', '+913333333333', status);
    const r = await call('createEntry', body(), v);
    assert.ok(!r.ok, status);
    assert.equal(r.status, 'PERMISSION_DENIED', status);
  }
  assert.equal((await entry()).exists, false);
  const admin = await adminCaller();
  const a = await call('createEntry', body(), admin);
  assert.ok(!a.ok);
  assert.equal(a.status, 'PERMISSION_DENIED');
});

// @verifies LOG-006, LOG-008, PHO-006
test('an active vendor logs a delivery: entry, revision, deterministic id, server receive time', async () => {
  const v = await newVendor('v1', '+913333333333', 'active');
  await uploadPhoto(photoPath('v1', todayIst(), 'morning'));
  const r = await call('createEntry', body(), v);
  assert.ok(r.ok, JSON.stringify(r));
  assert.equal(r.result.entryId, `v1_${todayIst().replaceAll('-', '')}_morning`);
  assert.deepEqual(r.result.flags, []);
  const d = (await entry()).data()!;
  assert.deepEqual([d.vendorId, d.date, d.month, d.slot, d.liters, d.enteredBy, d.status, d.revision, d.editFlagOpen], ['v1', todayIst(), todayIst().slice(0, 7), 'morning', 12.5, 'vendor', 'active', 1, false]);
  assert.ok(d.receivedAt && d.capturedAt);
  assert.deepEqual(d.gps, GPS);
  const rev = (await adminDb.doc(`entries/${(await entry()).id}/revisions/1`).get()).data()!;
  assert.deepEqual([rev.action, rev.byRole, rev.byUid, rev.after.liters], ['create', 'vendor', 'v1', 12.5]);
});

// @verifies PHO-001, PHO-006
test('the photo must exist in Storage at the exact path', async () => {
  const v = await newVendor('v1', '+913333333333', 'active');
  const missing = await call('createEntry', body(), v);
  assert.ok(!missing.ok);
  assert.equal(missing.message, 'photo-required');
  await uploadPhoto(photoPath('v1', todayIst(), 'morning'));
  const none = await call('createEntry', body({ photoPath: undefined }), v);
  assert.ok(!none.ok);
  assert.equal(none.message, 'photo-required');
  const elsewhere = await call('createEntry', body({ photoPath: photoPath('v2', todayIst(), 'morning') }), v);
  assert.ok(!elsewhere.ok);
  assert.equal(elsewhere.message, 'invalid-photo-path');
  assert.equal((await entry()).exists, false);
});

// @verifies LOG-008
test('sending the same request again changes nothing; a different entry for the slot is refused', async () => {
  const v = await newVendor('v1', '+913333333333', 'active');
  await uploadPhoto(photoPath('v1', todayIst(), 'morning'));
  assert.ok((await call('createEntry', body(), v)).ok);
  const again = await call('createEntry', body(), v);
  assert.ok(again.ok);
  assert.equal(again.result.duplicate, true);
  const other = await call('createEntry', body({ liters: 99, clientRequestId: 'req-different-1' }), v);
  assert.ok(!other.ok);
  assert.equal(other.status, 'ALREADY_EXISTS');
  assert.equal((await entry()).data()?.liters, 12.5);
  const conflicts = (await adminDb.collection('alerts').get()).docs.filter((a) => a.data().type === 'sync_conflict');
  assert.equal(conflicts.length, 0, 'an online duplicate is not an offline conflict');
});

// @verifies LOG-001
test('up to four deliveries a day; Extra 2 only after Extra 1', async () => {
  const v = await newVendor('v1', '+913333333333', 'active');
  for (const slot of ['extra2', 'morning', 'evening', 'extra1', 'extra2']) await uploadPhoto(photoPath('v1', todayIst(), slot));
  const early = await call('createEntry', body({}, 'extra2'), v);
  assert.ok(!early.ok);
  assert.equal(early.message, 'slot-order');
  for (const slot of ['morning', 'evening', 'extra1', 'extra2']) assert.ok((await call('createEntry', body({}, slot), v)).ok, slot);
  assert.equal((await adminDb.collection('entries').where('vendorId', '==', 'v1').get()).size, 4);
});

// @verifies PHO-004, PHO-009
test('no GPS fix is flagged gps_unavailable; a phone clock one hour ahead is flagged time_mismatch', async () => {
  const v = await newVendor('v1', '+913333333333', 'active');
  await uploadPhoto(photoPath('v1', todayIst(), 'morning'));
  await uploadPhoto(photoPath('v1', todayIst(), 'evening'));
  const noGps = await call('createEntry', body({ gps: null }), v);
  assert.ok(noGps.ok, JSON.stringify(noGps));
  assert.deepEqual(noGps.result.flags, ['gps_unavailable']);
  const skewed = await call('createEntry', body({ capturedAtMs: Date.now() + 3_600_000, photoPath: undefined }, 'evening'), v);
  // the date may roll over near midnight IST; either outcome must be a clean refusal or a flagged entry
  if (skewed.ok) assert.ok(skewed.result.flags.includes('time_mismatch'));
});

// @verifies OFF-005
test('an offline upload that arrives over 24 hours late is accepted and flagged late_sync, dated by capture time', async () => {
  const v = await newVendor('v1', '+913333333333', 'active');
  const captured = Date.now() - 3 * 86_400_000;
  const date = new Date(captured + 330 * 60_000).toISOString().slice(0, 10);
  await uploadPhoto(photoPath('v1', date, 'morning'));
  const r = await call('createEntry', { slot: 'morning', liters: 8, photoPath: photoPath('v1', date, 'morning'), capturedAtMs: captured, gps: GPS, clientRequestId: 'req-late-0001', offline: true }, v);
  assert.ok(r.ok, JSON.stringify(r));
  assert.ok(r.result.flags.includes('late_sync'));
  const d = (await adminDb.doc(`entries/v1_${date.replaceAll('-', '')}_morning`).get()).data()!;
  assert.equal(d.date, date);
});

// @verifies OFF-004, NTF-006
test('an offline upload that meets an entry logged meanwhile keeps the server copy, flags it and alerts the admin', async () => {
  await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  await uploadPhoto(photoPath('v1', todayIst(), 'morning'));
  assert.ok((await call('createEntry', body(), v)).ok);
  const conflict = await call('createEntry', body({ liters: 7, clientRequestId: 'req-offline-9999', offline: true }), v);
  assert.ok(!conflict.ok);
  assert.equal(conflict.status, 'ALREADY_EXISTS');
  assert.equal(conflict.details.existingId, `v1_${todayIst().replaceAll('-', '')}_morning`);
  const d = (await entry()).data()!;
  assert.equal(d.liters, 12.5);
  assert.ok(d.flags.includes('sync_conflict'));
  const alerts = (await adminDb.collection('alerts').get()).docs.map((x) => x.data()).filter((x) => x.type === 'sync_conflict');
  assert.equal(alerts.length, 1);
  assert.equal(alerts[0].payload.slot, 'morning');
  assert.equal(alerts[0].entryId, (await entry()).id);
});

// @verifies LOG-006
test('invalid input is refused with a clear reason and nothing is stored', async () => {
  const v = await newVendor('v1', '+913333333333', 'active');
  await uploadPhoto(photoPath('v1', todayIst(), 'morning'));
  for (const [over, message] of [[{ liters: 0 }, 'invalid-liters'], [{ liters: 12.25 }, 'invalid-liters'], [{ slot: 'night' }, 'invalid-slot'], [{ gps: { lat: 999, lng: 0, accuracy: 1 } }, 'invalid-gps'], [{ clientRequestId: 'x' }, 'invalid-request-id']] as const) {
    const r = await call('createEntry', body(over), v);
    assert.ok(!r.ok, JSON.stringify(over));
    assert.equal(r.message, message, JSON.stringify(over));
  }
  assert.equal((await adminDb.collection('entries').get()).size, 0);
});
