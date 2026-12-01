// Verifies: SEC-003, EDT-001, EDT-002, EDT-003, EDT-009, LOG-005
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { checkAdminMayEdit, checkVendorMayEdit, dateMatchesCapture, touchesImmutableFields } from '../src/domain/editWindow.ts';
import type { EntryRecord } from '../src/domain/types.ts';

const NOW = Date.parse('2026-12-15T05:00:00Z'); // 15 Dec 2026, 10:30 IST

function entry(over: Partial<EntryRecord> = {}): EntryRecord {
  return {
    vendorId: 'vA', date: '2026-12-10', month: '2026-12', slot: 'morning', liters: 10, photoPath: 'photos/vA/2026/12/x_r1.jpg',
    capturedAtMs: NOW - 5 * 86_400_000, receivedAtMs: NOW - 5 * 86_400_000, gps: null, enteredBy: 'vendor', note: null, status: 'active',
    voidReason: null, voidedAtMs: null, flags: [], editFlagOpen: false, editReviewedAtMs: null, lastEditedAtMs: null, revision: 1, clientRequestId: 'c1',
    ...over,
  };
}

// @verifies EDT-001
test('a vendor can edit their own entry from earlier in the current month', () => {
  assert.deepEqual(checkVendorMayEdit(entry(), 'vA', 'active', NOW), { ok: true });
});

// @verifies EDT-002, SEC-003
test('entries of a previous month are locked for vendors, judged by the SERVER clock', () => {
  const november = entry({ date: '2026-11-30', month: '2026-11' });
  assert.deepEqual(checkVendorMayEdit(november, 'vA', 'active', NOW), { ok: false, code: 'month-locked' });
  // 31 Dec 18:29 UTC is still December in IST; 18:30 UTC is already January 1st.
  const dec = entry();
  assert.deepEqual(checkVendorMayEdit(dec, 'vA', 'active', Date.parse('2026-12-31T18:29:59Z')), { ok: true });
  assert.deepEqual(checkVendorMayEdit(dec, 'vA', 'active', Date.parse('2026-12-31T18:30:00Z')), { ok: false, code: 'month-locked' });
});

// @verifies EDT-001
test('a vendor cannot edit someone else\'s entry, a voided entry, or while not active', () => {
  assert.deepEqual(checkVendorMayEdit(entry({ vendorId: 'vB' }), 'vA', 'active', NOW), { ok: false, code: 'not-owner' });
  assert.deepEqual(checkVendorMayEdit(entry({ status: 'voided' }), 'vA', 'active', NOW), { ok: false, code: 'voided' });
  for (const status of ['pending', 'rejected', 'deactivated']) {
    assert.deepEqual(checkVendorMayEdit(entry(), 'vA', status, NOW), { ok: false, code: 'not-active-vendor' }, status);
  }
});

// @verifies EDT-003
test('the admin can edit any month but not a voided entry', () => {
  assert.deepEqual(checkAdminMayEdit(entry({ date: '2025-01-05', month: '2025-01' })), { ok: true });
  assert.deepEqual(checkAdminMayEdit(entry({ status: 'voided' })), { ok: false, code: 'voided' });
});

// @verifies EDT-009
test('date, slot, month and vendor can never change', () => {
  const e = entry();
  assert.equal(touchesImmutableFields({}, e), false);
  assert.equal(touchesImmutableFields({ date: '2026-12-10', slot: 'morning' }, e), false);
  assert.equal(touchesImmutableFields({ date: '2026-12-11' }, e), true);
  assert.equal(touchesImmutableFields({ slot: 'evening' }, e), true);
  assert.equal(touchesImmutableFields({ vendorId: 'vB' }, e), true);
});

// @verifies LOG-005
test('the entry date must be the IST date of the photo capture time', () => {
  const captured = Date.parse('2026-01-31T20:00:00Z'); // 1 Feb 01:30 IST
  assert.equal(dateMatchesCapture('2026-02-01', captured), true);
  assert.equal(dateMatchesCapture('2026-01-31', captured), false);
});
