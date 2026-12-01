// Verifies: EDT-001, EDT-002, EDT-003, EDT-004, EDT-005, EDT-006, EDT-008, EDT-009, LOG-009, VMG-005, VMG-006, PHO-004, PHO-006
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { planAdminCreate, planEdit, planMarkReviewed, planVoid, type Actor, type EditRequest } from '../src/domain/entryChanges.ts';
import type { EntryRecord } from '../src/domain/types.ts';

const NOW = Date.parse('2026-12-15T05:00:00Z'); // 15 Dec 2026 10:30 IST
const vendor: Actor = { role: 'vendor', uid: 'vA', status: 'active' };
const admin: Actor = { role: 'admin', uid: 'adminUid' };

function entry(over: Partial<EntryRecord> = {}): EntryRecord {
  return {
    vendorId: 'vA', date: '2026-12-10', month: '2026-12', slot: 'morning', liters: 10, photoPath: 'photos/vA/2026/12/vA_20261210_morning_r1.jpg', capturedAtMs: NOW - 5 * 86_400_000,
    receivedAtMs: NOW - 5 * 86_400_000, gps: { lat: 1, lng: 2, accuracy: 5 }, enteredBy: 'vendor', note: null, status: 'active', voidReason: null, voidedAtMs: null, flags: [],
    editFlagOpen: false, editReviewedAtMs: null, lastEditedAtMs: null, revision: 1, clientRequestId: 'req-0001-abcd', ...over,
  };
}
const edit = (over: EditRequest = {}): EditRequest => ({ liters: 12, expectedRevision: 1, ...over });

// @verifies EDT-001, EDT-005, EDT-004
test('a vendor edit changes liters, adds the edited flag, opens the review and records a revision', () => {
  const p = planEdit(entry(), edit({ reason: 'Measured again' }), vendor, NOW);
  assert.ok(p.ok);
  assert.equal(p.entry.liters, 12);
  assert.deepEqual([p.entry.flags, p.entry.editFlagOpen, p.entry.revision, p.entry.lastEditedAtMs], [['edited'], true, 2, NOW]);
  assert.deepEqual([p.revision.n, p.revision.action, p.revision.byRole, p.revision.byUid, p.revision.reason, p.revision.atMs], [2, 'edit', 'vendor', 'vA', 'Measured again', NOW]);
  assert.equal(p.revision.before?.liters, 10);
  assert.equal(p.revision.after.liters, 12);
  assert.deepEqual([p.beforeLiters, p.afterLiters], [10, 12]);
  // date, slot and vendor never change
  assert.deepEqual([p.entry.date, p.entry.slot, p.entry.vendorId, p.entry.month], ['2026-12-10', 'morning', 'vA', '2026-12']);
});

// @verifies EDT-005
test('editing again while the flag is open keeps one open flag and adds another revision', () => {
  const first = planEdit(entry(), edit(), vendor, NOW);
  assert.ok(first.ok);
  const second = planEdit(first.entry, edit({ liters: 13, expectedRevision: 2 }), vendor, NOW + 1000);
  assert.ok(second.ok);
  assert.deepEqual([second.entry.flags, second.entry.editFlagOpen, second.entry.revision], [['edited'], true, 3]);
});

// @verifies EDT-002
test('a vendor cannot edit an earlier month, someone else\'s entry, a voided entry, or while not active', () => {
  assert.deepEqual(planEdit(entry({ date: '2026-11-30', month: '2026-11' }), edit(), vendor, NOW), { ok: false, code: 'month-locked' });
  assert.deepEqual(planEdit(entry({ vendorId: 'vB' }), edit(), vendor, NOW), { ok: false, code: 'not-owner' });
  assert.deepEqual(planEdit(entry({ status: 'voided' }), edit(), vendor, NOW), { ok: false, code: 'voided' });
  assert.deepEqual(planEdit(entry(), edit(), { ...vendor, status: 'deactivated' }, NOW), { ok: false, code: 'not-active-vendor' });
});

// @verifies EDT-009
test('date, slot, month and vendor can never be changed by an edit', () => {
  for (const over of [{ date: '2026-12-11' }, { slot: 'evening' }, { month: '2026-11' }, { vendorId: 'vB' }]) {
    assert.deepEqual(planEdit(entry(), edit(over), vendor, NOW), { ok: false, code: 'immutable-field' }, JSON.stringify(over));
    assert.deepEqual(planEdit(entry(), edit({ ...over, reason: 'because I say so' }), admin, NOW), { ok: false, code: 'immutable-field' }, JSON.stringify(over));
  }
});

// @verifies EDT-001
test('edit validation: liters, no-change, stale revision, reason length', () => {
  assert.deepEqual(planEdit(entry(), edit({ liters: 12.25 }), vendor, NOW), { ok: false, code: 'invalid-liters' });
  assert.deepEqual(planEdit(entry(), edit({ liters: 10 }), vendor, NOW), { ok: false, code: 'no-change' });
  assert.deepEqual(planEdit(entry(), edit({ expectedRevision: 5 }), vendor, NOW), { ok: false, code: 'stale-revision', expectedRevision: 1 });
  assert.deepEqual(planEdit(entry(), edit({ reason: 'x'.repeat(201) }), vendor, NOW), { ok: false, code: 'reason-invalid' });
  assert.ok(planEdit(entry(), edit({ reason: '' }), vendor, NOW).ok, 'a vendor reason is optional');
});

// @verifies EDT-001, PHO-004, PHO-006
test('a retaken photo goes to the next revision path; GPS follows the new photo', () => {
  const path = 'photos/vA/2026/12/vA_20261210_morning_r2.jpg';
  const p = planEdit(entry(), { photoPath: path, gps: { lat: 5, lng: 6, accuracy: 3 }, expectedRevision: 1 }, vendor, NOW);
  assert.ok(p.ok);
  assert.equal(p.entry.photoPath, path);
  assert.deepEqual(p.entry.gps, { lat: 5, lng: 6, accuracy: 3 });
  assert.equal(p.beforeLiters, p.afterLiters);
  const noGps = planEdit(entry(), { photoPath: path, gps: null, expectedRevision: 1 }, vendor, NOW);
  assert.ok(noGps.ok);
  assert.deepEqual([...noGps.entry.flags].sort(), ['edited', 'gps_unavailable']);
  const regained = planEdit(entry({ flags: ['gps_unavailable'], gps: null }), { photoPath: path, gps: { lat: 5, lng: 6, accuracy: 3 }, expectedRevision: 1 }, vendor, NOW);
  assert.ok(regained.ok);
  assert.deepEqual(regained.entry.flags, ['edited']);
  assert.deepEqual(planEdit(entry(), { photoPath: 'photos/vA/2026/12/vA_20261210_morning_r1.jpg', expectedRevision: 1 }, vendor, NOW), { ok: false, code: 'invalid-photo-path' });
  assert.deepEqual(planEdit(entry(), { photoPath: path, gps: { lat: 500, lng: 6, accuracy: 3 }, expectedRevision: 1 }, vendor, NOW), { ok: false, code: 'invalid-gps' });
});

// @verifies EDT-003
test('an admin edit works in any month but needs a reason of at least 5 characters, and does not open a review', () => {
  const old = entry({ date: '2025-03-04', month: '2025-03' });
  assert.deepEqual(planEdit(old, edit(), admin, NOW), { ok: false, code: 'reason-required' });
  assert.deepEqual(planEdit(old, edit({ reason: 'abc' }), admin, NOW), { ok: false, code: 'reason-invalid' });
  const p = planEdit(old, edit({ reason: 'Weighbridge correction' }), admin, NOW);
  assert.ok(p.ok);
  assert.deepEqual([p.entry.liters, p.entry.flags, p.entry.editFlagOpen, p.revision.byRole, p.revision.reason], [12, ['edited'], false, 'admin', 'Weighbridge correction']);
  assert.deepEqual(planEdit(entry({ status: 'voided' }), edit({ reason: 'Weighbridge correction' }), admin, NOW), { ok: false, code: 'voided' });
});

// @verifies LOG-009, EDT-004
test('voiding needs a reason, closes any review, keeps the data and frees the slot', () => {
  assert.deepEqual(planVoid(entry(), undefined, 'adminUid', NOW), { ok: false, code: 'reason-required' });
  assert.deepEqual(planVoid(entry(), 'no', 'adminUid', NOW), { ok: false, code: 'reason-invalid' });
  assert.deepEqual(planVoid(entry({ status: 'voided' }), 'Wrong vendor', 'adminUid', NOW), { ok: false, code: 'already-voided' });
  const p = planVoid(entry({ editFlagOpen: true, flags: ['edited'] }), 'Entered by mistake', 'adminUid', NOW);
  assert.ok(p.ok);
  assert.deepEqual([p.entry.status, p.entry.voidReason, p.entry.voidedAtMs, p.entry.editFlagOpen, p.entry.liters, p.entry.revision], ['voided', 'Entered by mistake', NOW, false, 10, 2]);
  assert.deepEqual([p.revision.action, p.revision.before?.status, p.revision.after.status, p.revision.byRole], ['void', 'active', 'voided', 'admin']);
});

// @verifies EDT-006
test('marking an edit reviewed closes the flag once and records when', () => {
  assert.deepEqual(planMarkReviewed(entry(), NOW), { ok: false, code: 'not-open' });
  const p = planMarkReviewed(entry({ editFlagOpen: true, flags: ['edited'] }), NOW);
  assert.ok(p.ok);
  assert.deepEqual([p.entry.editFlagOpen, p.entry.editReviewedAtMs, p.entry.flags], [false, NOW, ['edited']]);
});

const create = (over: Record<string, unknown> = {}) => ({ vendorId: 'vA', date: '2026-12-12', slot: 'morning', liters: 8.5, note: 'Vendor had no signal', ...over });
const ctx = (over: Partial<Parameters<typeof planAdminCreate>[1]> = {}) => ({ vendorStatus: 'active', nowMs: NOW, adminUid: 'adminUid', existing: null, siblings: [], ...over });

// @verifies VMG-005, VMG-006
test('the admin logs a delivery for a vendor: marked as admin-entered, with the note, no photo needed', () => {
  const p = planAdminCreate(create(), ctx());
  assert.ok(p.ok);
  assert.equal(p.entryId, 'vA_20261212_morning');
  assert.deepEqual([p.entry.enteredBy, p.entry.flags, p.entry.note, p.entry.photoPath, p.entry.date, p.entry.month, p.entry.revision, p.entry.status], ['admin', ['admin_entered'], 'Vendor had no signal', null, '2026-12-12', '2026-12', 1, 'active']);
  assert.deepEqual([p.revision.action, p.revision.byRole, p.revision.byUid], ['create', 'admin', 'adminUid']);
  assert.ok(planAdminCreate(create(), ctx({ vendorStatus: 'deactivated' })).ok, 'a deactivated vendor can still be logged for');
});

// @verifies VMG-005
test('the admin cannot log for a pending/rejected vendor, a future date, a taken slot, or without a note', () => {
  for (const status of ['pending', 'rejected']) assert.deepEqual(planAdminCreate(create(), ctx({ vendorStatus: status })), { ok: false, code: 'vendor-not-eligible' });
  assert.deepEqual(planAdminCreate(create({ date: '2026-12-16' }), ctx()), { ok: false, code: 'future-date' });
  assert.ok(planAdminCreate(create({ date: '2026-12-15' }), ctx()).ok, 'today is allowed');
  for (const date of ['2026-02-30', '12-12-2026', 7, undefined]) assert.deepEqual(planAdminCreate(create({ date }), ctx()), { ok: false, code: 'invalid-date' }, String(date));
  assert.deepEqual(planAdminCreate(create({ note: undefined }), ctx()), { ok: false, code: 'note-required' });
  assert.deepEqual(planAdminCreate(create({ note: 'abc' }), ctx()), { ok: false, code: 'note-invalid' });
  assert.deepEqual(planAdminCreate(create({ liters: 0 }), ctx()), { ok: false, code: 'invalid-liters' });
  assert.deepEqual(planAdminCreate(create({ slot: 'night' }), ctx()), { ok: false, code: 'invalid-slot' });
  const taken = entry({ date: '2026-12-12' });
  assert.deepEqual(planAdminCreate(create(), ctx({ existing: taken })), { ok: false, code: 'slot-taken' });
  assert.deepEqual(planAdminCreate(create({ slot: 'extra2' }), ctx()), { ok: false, code: 'slot-order' });
});

// @verifies VMG-005, LOG-009
test('a slot freed by a void can be logged again with the next revision; an optional photo must be at that revision\'s path', () => {
  const voided = entry({ date: '2026-12-12', status: 'voided', revision: 2 });
  const withPhoto = planAdminCreate(create({ photoPath: 'photos/vA/2026/12/vA_20261212_morning_r3.jpg', gps: null }), ctx({ existing: voided }));
  assert.ok(withPhoto.ok);
  assert.equal(withPhoto.entry.revision, 3);
  assert.equal(withPhoto.revision.before?.status, 'voided');
  assert.deepEqual(planAdminCreate(create({ photoPath: 'photos/vA/2026/12/vA_20261212_morning_r1.jpg' }), ctx({ existing: voided })), { ok: false, code: 'invalid-photo-path', expectedRevision: 3 });
});
