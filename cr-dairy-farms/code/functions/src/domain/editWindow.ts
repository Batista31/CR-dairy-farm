// Implements: SEC-003, EDT-001, EDT-002, EDT-009, LOG-005
// Server-side checks for who may change an entry and when. They use the SERVER clock, never the phone's (SEC-003).
import { businessDate, isCurrentMonth, monthKey } from './time.ts';
import type { EntryRecord } from './types.ts';

export type EditDenied = 'not-owner' | 'voided' | 'month-locked' | 'not-active-vendor';

export type EditCheck = { ok: true } | { ok: false; code: EditDenied };

/**
 * A vendor may change only their own, non-voided entry of the CURRENT IST month (D-08, D-09).
 * Earlier months are final so monthly totals and reports stay stable.
 */
// @req EDT-001, EDT-002, SEC-003
export function checkVendorMayEdit(entry: EntryRecord, vendorUid: string, vendorStatus: string, serverNowMs: number): EditCheck {
  if (vendorStatus !== 'active') return { ok: false, code: 'not-active-vendor' };
  if (entry.vendorId !== vendorUid) return { ok: false, code: 'not-owner' };
  if (entry.status === 'voided') return { ok: false, code: 'voided' };
  if (!isCurrentMonth(entry.month, serverNowMs)) return { ok: false, code: 'month-locked' };
  return { ok: true };
}

/** The admin may change any non-voided entry in any month (EDT-003). */
// @req EDT-003
export function checkAdminMayEdit(entry: EntryRecord): EditCheck {
  return entry.status === 'voided' ? { ok: false, code: 'voided' } : { ok: true };
}

/** Date and slot never change after creation (A-11). */
// @req EDT-009, SEC-003
export function touchesImmutableFields(request: { date?: unknown; slot?: unknown; month?: unknown; vendorId?: unknown }, entry: EntryRecord): boolean {
  return (
    (request.date !== undefined && request.date !== entry.date) ||
    (request.slot !== undefined && request.slot !== entry.slot) ||
    (request.month !== undefined && request.month !== entry.month) ||
    (request.vendorId !== undefined && request.vendorId !== entry.vendorId)
  );
}

/** A vendor-created entry must carry the date of the moment the photo was taken (LOG-005). */
// @req LOG-005
export function dateMatchesCapture(date: string, capturedAtMs: number): boolean {
  return date === businessDate(capturedAtMs) && date.slice(0, 7) === monthKey(capturedAtMs);
}
