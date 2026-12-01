// Verifies: LOG-001, LOG-004, LOG-005, LOG-006, LOG-008, LOG-009, PHO-001, PHO-004, PHO-006, PHO-009, OFF-003, OFF-004, OFF-005
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { CLOCK_TOLERANCE_MS, freeSlots, parseGps, photoPathFor, planCreate, type CreateContext, type CreateRequest } from '../src/domain/entries.ts';
import type { EntryRecord } from '../src/domain/types.ts';

const slots = JSON.parse(readFileSync(new URL('../../contract/vectors/slots.json', import.meta.url), 'utf8'));
const NOW = Date.parse('2026-12-10T05:00:00Z'); // 10 Dec 2026, 10:30 IST
const PHOTO = 'photos/vA/2026/12/vA_20261210_morning_r1.jpg';

const ctx = (over: Partial<CreateContext> = {}): CreateContext => ({ vendorId: 'vA', nowMs: NOW, existing: null, siblings: [], ...over });
const req = (over: CreateRequest = {}): CreateRequest => ({
  slot: 'morning', liters: 12.5, photoPath: PHOTO, capturedAtMs: NOW - 60_000, gps: { lat: 17.4, lng: 78.4, accuracy: 9 }, clientRequestId: 'req-0001-abcd', offline: false, ...over,
});
function stored(over: Partial<EntryRecord> = {}): EntryRecord {
  return {
    vendorId: 'vA', date: '2026-12-10', month: '2026-12', slot: 'morning', liters: 10, photoPath: PHOTO, capturedAtMs: NOW, receivedAtMs: NOW, gps: null,
    enteredBy: 'vendor', note: null, status: 'active', voidReason: null, voidedAtMs: null, flags: [], editFlagOpen: false, editReviewedAtMs: null,
    lastEditedAtMs: null, revision: 1, clientRequestId: 'req-0001-abcd', ...over,
  };
}

// @verifies LOG-001
test('free slots follow the shared vectors; Extra 2 opens only after Extra 1', () => {
  for (const v of slots.freeSlots) assert.deepEqual(freeSlots(v.used), v.free, JSON.stringify(v.used));
});

// @verifies PHO-006
test('photo path is photos/{vendor}/{yyyy}/{MM}/{entryId}_r{revision}.jpg (shared vectors)', () => {
  for (const v of slots.photoPath) assert.equal(photoPathFor(v.vendorId, v.date, v.slot, v.revision), v.path);
});

// @verifies LOG-006, LOG-008
test('a valid delivery becomes a complete entry with a deterministic id and a create revision', () => {
  const p = planCreate(req(), ctx());
  assert.ok(p.ok && !p.duplicate);
  assert.equal(p.entryId, 'vA_20261210_morning');
  assert.deepEqual([p.entry.vendorId, p.entry.date, p.entry.month, p.entry.slot, p.entry.liters, p.entry.photoPath], ['vA', '2026-12-10', '2026-12', 'morning', 12.5, PHOTO]);
  assert.deepEqual([p.entry.enteredBy, p.entry.status, p.entry.revision, p.entry.editFlagOpen, p.entry.flags], ['vendor', 'active', 1, false, []]);
  assert.equal(p.entry.receivedAtMs, NOW);
  assert.equal(p.entry.capturedAtMs, NOW - 60_000);
  assert.deepEqual(p.entry.gps, { lat: 17.4, lng: 78.4, accuracy: 9 });
  assert.equal(p.revision.action, 'create');
  assert.equal(p.revision.n, 1);
  assert.equal(p.revision.before, null);
  assert.equal(p.revision.byRole, 'vendor');
});

// @verifies LOG-004
test('liters must be 0.1 to 9999.9 with one decimal', () => {
  for (const bad of [0, -1, 12.25, 10000, '12', null, undefined, NaN]) {
    assert.deepEqual(planCreate(req({ liters: bad }), ctx()), { ok: false, code: 'invalid-liters' }, String(bad));
  }
});

// @verifies LOG-001
test('only the four slots exist; Extra 2 needs Extra 1 first', () => {
  assert.deepEqual(planCreate(req({ slot: 'night' }), ctx()), { ok: false, code: 'invalid-slot' });
  const extra2 = req({ slot: 'extra2', photoPath: 'photos/vA/2026/12/vA_20261210_extra2_r1.jpg' });
  assert.deepEqual(planCreate(extra2, ctx()), { ok: false, code: 'slot-order' });
  assert.deepEqual(planCreate(extra2, ctx({ siblings: [{ slot: 'extra1', status: 'voided' }] })), { ok: false, code: 'slot-order' });
  assert.ok(planCreate(extra2, ctx({ siblings: [{ slot: 'extra1', status: 'active' }] })).ok);
});

// @verifies PHO-001
test('a vendor entry cannot be created without its photo', () => {
  for (const bad of [undefined, null, '', 7]) assert.deepEqual(planCreate(req({ photoPath: bad }), ctx()), { ok: false, code: 'photo-required' });
});

// @verifies PHO-006
test('the photo must be at the exact path for this vendor, date, slot and next revision', () => {
  assert.deepEqual(planCreate(req({ photoPath: 'photos/vB/2026/12/vA_20261210_morning_r1.jpg' }), ctx()), { ok: false, code: 'invalid-photo-path' });
  assert.deepEqual(planCreate(req({ photoPath: 'photos/vA/2026/12/vA_20261210_evening_r1.jpg' }), ctx()), { ok: false, code: 'invalid-photo-path' });
  assert.deepEqual(planCreate(req({ photoPath: 'photos/vA/2026/12/vA_20261210_morning_r2.jpg' }), ctx()), { ok: false, code: 'stale-revision', expectedRevision: 1 });
});

// @verifies LOG-005, OFF-003
test('the date comes from the capture time in IST, not from when it is uploaded', () => {
  const captured = Date.parse('2026-12-05T17:00:00Z'); // 5 Dec 22:30 IST, uploaded next morning
  const p = planCreate(req({ capturedAtMs: captured, offline: true, photoPath: 'photos/vA/2026/12/vA_20261205_morning_r1.jpg' }), ctx({ nowMs: Date.parse('2026-12-06T01:30:00Z') }));
  assert.ok(p.ok && !p.duplicate);
  assert.equal(p.entry.date, '2026-12-05');
  assert.equal(p.entryId, 'vA_20261205_morning');
  const edge = Date.parse('2026-01-31T20:00:00Z'); // 1 Feb 01:30 IST
  const q = planCreate(req({ capturedAtMs: edge, photoPath: 'photos/vA/2026/02/vA_20260201_morning_r1.jpg' }), ctx({ nowMs: edge + 1000 }));
  assert.ok(q.ok && !q.duplicate);
  assert.equal(q.entry.month, '2026-02');
});

// @verifies LOG-005
test('absurd capture times are refused', () => {
  for (const bad of [NOW - 70 * 86_400_000, NOW + 2 * 86_400_000, 'now', 1.5, null]) {
    assert.deepEqual(planCreate(req({ capturedAtMs: bad }), ctx()), { ok: false, code: 'invalid-capture-time' }, String(bad));
  }
});

// @verifies PHO-004
test('a missing GPS fix is allowed but flagged; a malformed one is refused', () => {
  const p = planCreate(req({ gps: null }), ctx());
  assert.ok(p.ok && !p.duplicate);
  assert.deepEqual(p.entry.flags, ['gps_unavailable']);
  assert.equal(p.entry.gps, null);
  assert.deepEqual(planCreate(req({ gps: { lat: 95, lng: 0, accuracy: 1 } }), ctx()), { ok: false, code: 'invalid-gps' });
  assert.deepEqual(planCreate(req({ gps: { lat: 1, lng: 2 } }), ctx()), { ok: false, code: 'invalid-gps' });
  assert.deepEqual(parseGps(undefined), { ok: true, gps: null });
});

// @verifies PHO-009
test('an online entry whose phone clock is more than 10 minutes off is flagged time_mismatch', () => {
  const hourAhead = planCreate(req({ capturedAtMs: NOW + 3_600_000 }), ctx());
  assert.ok(hourAhead.ok && !hourAhead.duplicate);
  assert.deepEqual(hourAhead.entry.flags, ['time_mismatch']);
  const withinTolerance = planCreate(req({ capturedAtMs: NOW - CLOCK_TOLERANCE_MS + 1000 }), ctx());
  assert.ok(withinTolerance.ok && !withinTolerance.duplicate);
  assert.deepEqual(withinTolerance.entry.flags, []);
});

// @verifies OFF-005, PHO-009
test('offline entries are never clock-checked; those uploaded late (over 24 h or after month end) are flagged late_sync', () => {
  const sixHours = planCreate(req({ offline: true, capturedAtMs: NOW - 6 * 3_600_000 }), ctx());
  assert.ok(sixHours.ok && !sixHours.duplicate);
  assert.deepEqual(sixHours.entry.flags, []);
  const twoDays = planCreate(req({ offline: true, capturedAtMs: NOW - 2 * 86_400_000, photoPath: 'photos/vA/2026/12/vA_20261208_morning_r1.jpg' }), ctx());
  assert.ok(twoDays.ok && !twoDays.duplicate);
  assert.deepEqual(twoDays.entry.flags, ['late_sync']);
  const prevMonth = planCreate(
    req({ offline: true, capturedAtMs: Date.parse('2026-11-30T17:00:00Z'), photoPath: 'photos/vA/2026/11/vA_20261130_morning_r1.jpg' }),
    ctx({ nowMs: Date.parse('2026-11-30T19:00:00Z') }), // 1 Dec 00:30 IST, only 2 h later but a new month
  );
  assert.ok(prevMonth.ok && !prevMonth.duplicate);
  assert.deepEqual(prevMonth.entry.flags, ['late_sync']);
});

// @verifies LOG-008, OFF-004
test('the same request uploaded again is a duplicate, not a conflict; a different request for a taken slot is a conflict', () => {
  const again = planCreate(req(), ctx({ existing: stored() }));
  assert.deepEqual(again, { ok: true, duplicate: true, entryId: 'vA_20261210_morning' });
  const other = planCreate(req({ clientRequestId: 'req-9999-zzzz', offline: false }), ctx({ existing: stored() }));
  assert.deepEqual(other, { ok: false, code: 'slot-taken', existingId: 'vA_20261210_morning', markConflict: false });
  const offlineOther = planCreate(req({ clientRequestId: 'req-9999-zzzz', offline: true }), ctx({ existing: stored() }));
  assert.deepEqual(offlineOther, { ok: false, code: 'slot-taken', existingId: 'vA_20261210_morning', markConflict: true });
});

// @verifies LOG-009
test('a slot freed by a void is reused with the next revision, keeping the history', () => {
  const voided = stored({ status: 'voided', voidReason: 'Wrong slot', revision: 2, liters: 8 });
  const wrongPath = planCreate(req({ clientRequestId: 'req-7777-aaaa' }), ctx({ existing: voided }));
  assert.deepEqual(wrongPath, { ok: false, code: 'stale-revision', expectedRevision: 3 });
  const p = planCreate(req({ clientRequestId: 'req-7777-aaaa', photoPath: 'photos/vA/2026/12/vA_20261210_morning_r3.jpg' }), ctx({ existing: voided }));
  assert.ok(p.ok && !p.duplicate);
  assert.equal(p.entry.revision, 3);
  assert.equal(p.entry.status, 'active');
  assert.equal(p.entry.voidReason, null);
  assert.equal(p.revision.before?.status, 'voided');
  assert.equal(p.revision.n, 3);
});

// @verifies LOG-008
test('request ids must look like generated ids', () => {
  for (const bad of ['', 'short', 'has spaces here', 'x'.repeat(65), 12, null]) assert.deepEqual(planCreate(req({ clientRequestId: bad }), ctx()), { ok: false, code: 'invalid-request-id' }, String(bad));
});
