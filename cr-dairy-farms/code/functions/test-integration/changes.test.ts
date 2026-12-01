// Verifies: EDT-001, EDT-002, EDT-003, EDT-004, EDT-005, EDT-006, EDT-008, EDT-009, LOG-009, VMG-005, VMG-006, VMG-007, NTF-004, SEC-003, SEC-004
import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { adminCaller, adminDb, call, newVendor, photoPath, resetEmulators, todayIst, uploadPhoto, type Caller } from './harness.ts';

beforeEach(resetEmulators);

const GPS = { lat: 17.4, lng: 78.4, accuracy: 9 };
const compact = (date: string) => date.replaceAll('-', '');
const idOf = (vendor: string, slot = 'morning', date = todayIst()) => `${vendor}_${compact(date)}_${slot}`;
const alertsOf = async (type: string) => (await adminDb.collection('alerts').get()).docs.map((d) => d.data()).filter((a) => a.type === type);
const revisions = async (id: string) => (await adminDb.collection(`entries/${id}/revisions`).orderBy('n').get()).docs.map((d) => d.data());

async function logToday(v: Caller, slot = 'morning', liters = 10) {
  await uploadPhoto(photoPath(v.uid, todayIst(), slot));
  const r = await call('createEntry', { slot, liters, photoPath: photoPath(v.uid, todayIst(), slot), capturedAtMs: Date.now() - 1000, gps: GPS, clientRequestId: `req-${v.uid}-${slot}-01`, offline: false }, v);
  assert.ok(r.ok, JSON.stringify(r));
}

/** An entry in a past month, written directly (a vendor cannot create these online). */
async function oldEntry(vendor: string, date: string) {
  await adminDb.doc(`entries/${idOf(vendor, 'morning', date)}`).set({
    vendorId: vendor, date, month: date.slice(0, 7), slot: 'morning', liters: 10, photoPath: photoPath(vendor, date, 'morning'), status: 'active', enteredBy: 'vendor', flags: [],
    editFlagOpen: false, revision: 1, receivedAt: new Date(), capturedAt: new Date(), gps: null, note: null, voidReason: null, clientRequestId: 'req-old-00001',
  });
}

// @verifies EDT-001, EDT-004, EDT-005, NTF-004
test('a vendor edit changes the entry, adds a revision, opens the review flag and alerts the admin', async () => {
  await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  await logToday(v);
  const id = idOf('v1');
  const r = await call('editEntry', { entryId: id, liters: 12, reason: 'Measured again', expectedRevision: 1 }, v);
  assert.ok(r.ok, JSON.stringify(r));
  const d = (await adminDb.doc(`entries/${id}`).get()).data()!;
  assert.deepEqual([d.liters, d.revision, d.editFlagOpen, d.flags], [12, 2, true, ['edited']]);
  assert.ok(d.lastEditedAt);
  assert.deepEqual([d.date, d.slot, d.vendorId], [todayIst(), 'morning', 'v1']);
  const revs = await revisions(id);
  assert.deepEqual(revs.map((x) => [x.n, x.action]), [[1, 'create'], [2, 'edit']]);
  assert.deepEqual([revs[1].before.liters, revs[1].after.liters, revs[1].byRole, revs[1].byUid, revs[1].reason], [10, 12, 'vendor', 'v1', 'Measured again']);
  const alerts = await alertsOf('vendor_edit');
  assert.equal(alerts.length, 1);
  assert.deepEqual([alerts[0].payload.before, alerts[0].payload.after, alerts[0].entryId], [10, 12, id]);
});

// @verifies EDT-002, SEC-003
test('earlier months are locked for vendors on the server; the admin can still edit them with a reason', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  const lastMonth = new Date(Date.now() + 330 * 60_000);
  lastMonth.setUTCDate(1);
  lastMonth.setUTCMonth(lastMonth.getUTCMonth() - 1);
  const date = lastMonth.toISOString().slice(0, 10);
  await oldEntry('v1', date);
  const id = idOf('v1', 'morning', date);
  const denied = await call('editEntry', { entryId: id, liters: 99, expectedRevision: 1 }, v);
  assert.ok(!denied.ok);
  assert.equal(denied.message, 'month-locked');
  assert.equal((await adminDb.doc(`entries/${id}`).get()).data()?.liters, 10);
  const noReason = await call('editEntry', { entryId: id, liters: 11, expectedRevision: 1 }, admin);
  assert.ok(!noReason.ok);
  assert.equal(noReason.message, 'reason-required');
  const ok = await call('editEntry', { entryId: id, liters: 11, reason: 'Weighbridge correction', expectedRevision: 1 }, admin);
  assert.ok(ok.ok, JSON.stringify(ok));
  const d = (await adminDb.doc(`entries/${id}`).get()).data()!;
  assert.deepEqual([d.liters, d.editFlagOpen, d.flags], [11, false, ['edited']]);
  assert.equal((await alertsOf('vendor_edit')).length, 0, 'an admin edit does not alert the admin');
  assert.deepEqual((await adminDb.collection('auditLog').get()).docs.map((x) => x.data().action), ['edit_entry']);
});

// @verifies EDT-001, EDT-009
test('only the owner can edit; date and slot cannot be changed; stale or empty edits are refused', async () => {
  const v1 = await newVendor('v1', '+913333333333', 'active');
  const v2 = await newVendor('v2', '+914444444444', 'active');
  await logToday(v1);
  const id = idOf('v1');
  const other = await call('editEntry', { entryId: id, liters: 99, expectedRevision: 1 }, v2);
  assert.ok(!other.ok);
  assert.equal(other.message, 'not-owner');
  for (const extra of [{ date: '2026-01-01' }, { slot: 'evening' }, { vendorId: 'v2' }]) {
    const r = await call('editEntry', { entryId: id, liters: 12, expectedRevision: 1, ...extra }, v1);
    assert.ok(!r.ok, JSON.stringify(extra));
    assert.equal(r.message, 'immutable-field');
  }
  const stale = await call('editEntry', { entryId: id, liters: 12, expectedRevision: 7 }, v1);
  assert.ok(!stale.ok);
  assert.equal(stale.details.expectedRevision, 1);
  const same = await call('editEntry', { entryId: id, liters: 10, expectedRevision: 1 }, v1);
  assert.ok(!same.ok);
  assert.equal(same.message, 'no-change');
  assert.equal((await adminDb.doc(`entries/${id}`).get()).data()?.revision, 1);
});

// @verifies EDT-001, PHO-006
test('a vendor can retake the photo: it is stored at the next revision path and the old photo is kept', async () => {
  const v = await newVendor('v1', '+913333333333', 'active');
  await logToday(v);
  const id = idOf('v1');
  const newPath = photoPath('v1', todayIst(), 'morning', 2);
  const missing = await call('editEntry', { entryId: id, photoPath: newPath, gps: GPS, expectedRevision: 1 }, v);
  assert.ok(!missing.ok);
  await uploadPhoto(newPath);
  const ok = await call('editEntry', { entryId: id, photoPath: newPath, gps: GPS, expectedRevision: 1 }, v);
  assert.ok(ok.ok, JSON.stringify(ok));
  assert.equal((await adminDb.doc(`entries/${id}`).get()).data()?.photoPath, newPath);
  const revs = await revisions(id);
  assert.equal(revs[0].photoPath, photoPath('v1', todayIst(), 'morning', 1));
  assert.equal(revs[1].photoPath, newPath);
});

// @verifies EDT-006
test('the admin marks an edit reviewed once; a second time it is refused', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  await logToday(v);
  const id = idOf('v1');
  assert.ok((await call('editEntry', { entryId: id, liters: 12, expectedRevision: 1 }, v)).ok);
  const notAdmin = await call('markEditReviewed', { entryId: id }, v);
  assert.ok(!notAdmin.ok);
  assert.equal(notAdmin.status, 'PERMISSION_DENIED');
  assert.ok((await call('markEditReviewed', { entryId: id }, admin)).ok);
  const d = (await adminDb.doc(`entries/${id}`).get()).data()!;
  assert.deepEqual([d.editFlagOpen, d.flags], [false, ['edited']]);
  assert.ok(d.editReviewedAt);
  const again = await call('markEditReviewed', { entryId: id }, admin);
  assert.ok(!again.ok);
  assert.equal(again.message, 'not-open');
});

// @verifies LOG-009, EDT-004, VMG-007
test('voiding needs a reason, keeps the entry visible, frees the slot, and a vendor cannot do it', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  await logToday(v);
  const id = idOf('v1');
  const byVendor = await call('voidEntry', { entryId: id, reason: 'I want this gone' }, v);
  assert.ok(!byVendor.ok);
  assert.equal(byVendor.status, 'PERMISSION_DENIED');
  const none = await call('voidEntry', { entryId: id }, admin);
  assert.ok(!none.ok);
  assert.equal(none.message, 'reason-required');
  assert.ok((await call('voidEntry', { entryId: id, reason: 'Entered in the wrong slot' }, admin)).ok);
  const d = (await adminDb.doc(`entries/${id}`).get()).data()!;
  assert.deepEqual([d.status, d.voidReason, d.revision, d.liters], ['voided', 'Entered in the wrong slot', 2, 10]);
  assert.deepEqual((await revisions(id)).map((x) => x.action), ['create', 'void']);
  assert.equal((await call('voidEntry', { entryId: id, reason: 'again please' }, admin) as any).message, 'already-voided');
  assert.ok((await adminDb.collection('auditLog').get()).docs.some((x) => x.data().action === 'void_entry'));
  // the slot is free again: the vendor logs it anew at revision 3
  await uploadPhoto(photoPath('v1', todayIst(), 'morning', 3));
  const again = await call('createEntry', { slot: 'morning', liters: 9, photoPath: photoPath('v1', todayIst(), 'morning', 3), capturedAtMs: Date.now() - 500, gps: GPS, clientRequestId: 'req-v1-second-01', offline: false }, v);
  assert.ok(again.ok, JSON.stringify(again));
  const fresh = (await adminDb.doc(`entries/${id}`).get()).data()!;
  assert.deepEqual([fresh.status, fresh.liters, fresh.revision, fresh.voidReason], ['active', 9, 3, null]);
  assert.deepEqual((await revisions(id)).map((x) => x.action), ['create', 'void', 'create']);
});

// @verifies VMG-005, VMG-006, VMG-007
test('the admin logs for a vendor on any past date: marked as admin-entered, with note, audited, no duplicates', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  const body = { vendorId: 'v1', date: '2026-01-10', slot: 'evening', liters: 7.5, note: 'Vendor had no signal' };
  const byVendor = await call('adminCreateEntry', body, v);
  assert.ok(!byVendor.ok);
  assert.equal(byVendor.status, 'PERMISSION_DENIED');
  const future = await call('adminCreateEntry', { ...body, date: '2999-01-01' }, admin);
  assert.ok(!future.ok);
  assert.equal(future.message, 'future-date');
  const noNote = await call('adminCreateEntry', { ...body, note: '' }, admin);
  assert.ok(!noNote.ok);
  assert.equal(noNote.message, 'note-required');
  const bad = await call('adminCreateEntry', { ...body, date: '2026-02-30' }, admin);
  assert.ok(!bad.ok);
  assert.equal(bad.message, 'invalid-date');
  const ok = await call('adminCreateEntry', body, admin);
  assert.ok(ok.ok, JSON.stringify(ok));
  const id = idOf('v1', 'evening', '2026-01-10');
  const d = (await adminDb.doc(`entries/${id}`).get()).data()!;
  assert.deepEqual([d.enteredBy, d.flags, d.note, d.photoPath, d.date, d.month, d.liters, d.status], ['admin', ['admin_entered'], 'Vendor had no signal', null, '2026-01-10', '2026-01', 7.5, 'active']);
  assert.deepEqual((await revisions(id)).map((x) => [x.action, x.byRole]), [['create', 'admin']]);
  const twice = await call('adminCreateEntry', body, admin);
  assert.ok(!twice.ok);
  assert.equal(twice.message, 'slot-taken');
  assert.ok((await adminDb.collection('auditLog').get()).docs.some((x) => x.data().action === 'log_on_behalf'));
  const pending = await newVendor('v3', '+915555555555');
  const toPending = await call('adminCreateEntry', { ...body, vendorId: 'v3' }, admin);
  assert.ok(!toPending.ok);
  assert.equal(toPending.message, 'vendor-not-eligible');
  void pending;
});

// @verifies EDT-008
test('totals follow every change: edit up, void, and admin-added entries all reach the month total', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  await logToday(v, 'morning', 10);
  await logToday(v, 'evening', 5);
  const month = todayIst().slice(0, 7);
  const total = async (want: number) => {
    const end = Date.now() + 15_000;
    for (;;) {
      const t = (await adminDb.doc(`monthlyTotals/v1_${month}`).get()).data();
      if (t?.liters === want || Date.now() > end) return t?.liters;
      await new Promise((r) => setTimeout(r, 250));
    }
  };
  assert.equal(await total(15), 15);
  assert.ok((await call('editEntry', { entryId: idOf('v1'), liters: 12, expectedRevision: 1 }, v)).ok);
  assert.equal(await total(17), 17, '10.0 L edited to 12.0 L adds 2.0 L');
  assert.ok((await call('voidEntry', { entryId: idOf('v1', 'evening'), reason: 'Entered by mistake' }, admin)).ok);
  assert.equal(await total(12), 12);
  assert.ok((await call('adminCreateEntry', { vendorId: 'v1', date: todayIst(), slot: 'evening', liters: 3, note: 'Entered by the admin' }, admin)).ok);
  assert.equal(await total(15), 15);
});
