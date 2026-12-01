// Implements: LOG-001, LOG-004, LOG-005, LOG-006, LOG-008, PHO-001, PHO-004, PHO-006, PHO-009, OFF-003, OFF-004, OFF-005
// Creating an entry: every rule the server applies to a vendor's delivery, as pure functions.
// Dart twin for slots and paths: code/app/lib/core/slot_rules.dart (tested against code/contract/vectors/slots.json).
import { SLOTS, businessDate, entryId, isSlot, monthKey, type Slot } from './time.ts';
import { isValidLitersNumber } from './liters.ts';
import type { EntryRecord, Flag, Gps, RevisionRecord } from './types.ts';

const MINUTE = 60_000;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;

/** A phone clock more than 10 minutes away from the server marks the entry (PHO-009). */
export const CLOCK_TOLERANCE_MS = 10 * MINUTE;
/** Uploaded more than 24 hours after capture, or after its month ended, counts as late (OFF-005). */
export const LATE_SYNC_AFTER_MS = 24 * HOUR;

/** Slots a vendor can still use on a day. Extra 2 opens only once Extra 1 is used (LOG-001). */
// @req LOG-001
export function freeSlots(used: readonly Slot[]): Slot[] {
  const taken = new Set(used);
  return SLOTS.filter((s) => !taken.has(s) && (s !== 'extra2' || taken.has('extra1')));
}

/** photos/{vendorId}/{yyyy}/{MM}/{entryId}_r{revision}.jpg (PHO-006). */
// @req PHO-006
export function photoPathFor(vendorId: string, date: string, slot: Slot, revision: number): string {
  const [y, m] = date.split('-');
  return `photos/${vendorId}/${y}/${m}/${entryId(vendorId, date, slot)}_r${revision}.jpg`;
}

// @req PHO-004
export function parseGps(value: unknown): { ok: true; gps: Gps | null } | { ok: false } {
  if (value === null || value === undefined) return { ok: true, gps: null };
  const g = value as Record<string, unknown>;
  const { lat, lng, accuracy } = g;
  if (typeof lat !== 'number' || typeof lng !== 'number' || typeof accuracy !== 'number') return { ok: false };
  if (!(lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180 && accuracy >= 0 && Number.isFinite(accuracy))) return { ok: false };
  return { ok: true, gps: { lat, lng, accuracy } };
}

export interface CreateRequest {
  slot?: unknown;
  liters?: unknown;
  photoPath?: unknown;
  capturedAtMs?: unknown;
  gps?: unknown;
  clientRequestId?: unknown;
  /** true when the phone had no connection and the entry was saved on the phone first (OFF-001). */
  offline?: unknown;
}

export type CreateError =
  | 'invalid-slot' | 'invalid-liters' | 'invalid-request-id' | 'invalid-capture-time' | 'invalid-gps'
  | 'photo-required' | 'invalid-photo-path' | 'stale-revision' | 'slot-order' | 'slot-taken';

export type CreatePlan =
  | { ok: true; duplicate: false; entryId: string; entry: EntryRecord; revision: RevisionRecord }
  | { ok: true; duplicate: true; entryId: string }
  | { ok: false; code: CreateError; existingId?: string; markConflict?: boolean; expectedRevision?: number };

export interface CreateContext {
  vendorId: string;
  nowMs: number;
  /** The entry already stored under this slot's id, if any. */
  existing: EntryRecord | null;
  /** Other entries of this vendor on the same date. */
  siblings: readonly Pick<EntryRecord, 'slot' | 'status'>[];
}

const REQUEST_ID = /^[A-Za-z0-9_-]{8,64}$/;
const MAX_AGE_MS = 62 * DAY;

/**
 * Validates a vendor's delivery and builds the entry plus its first revision.
 *  - the business date is the IST date of the photo capture time (LOG-005, OFF-003);
 *  - one entry per slot; the same request repeated is recognised as the same entry, a different one is a conflict (LOG-008, OFF-004);
 *  - a slot freed by a void is reused with the next revision number (LOG-009);
 *  - flags: gps_unavailable, time_mismatch (online only), late_sync (offline only) (PHO-004, PHO-009, OFF-005).
 */
// @req LOG-001, LOG-004, LOG-005, LOG-006, LOG-008, PHO-001, PHO-004, PHO-006, PHO-009, OFF-003, OFF-004, OFF-005
export function planCreate(req: CreateRequest, ctx: CreateContext): CreatePlan {
  if (!isSlot(req.slot)) return { ok: false, code: 'invalid-slot' };
  const slot = req.slot;
  if (!isValidLitersNumber(req.liters)) return { ok: false, code: 'invalid-liters' };
  if (typeof req.clientRequestId !== 'string' || !REQUEST_ID.test(req.clientRequestId)) return { ok: false, code: 'invalid-request-id' };
  const capturedAtMs = req.capturedAtMs;
  if (typeof capturedAtMs !== 'number' || !Number.isInteger(capturedAtMs) || capturedAtMs < ctx.nowMs - MAX_AGE_MS || capturedAtMs > ctx.nowMs + DAY) {
    return { ok: false, code: 'invalid-capture-time' };
  }
  const gps = parseGps(req.gps);
  if (!gps.ok) return { ok: false, code: 'invalid-gps' };
  if (typeof req.photoPath !== 'string' || req.photoPath === '') return { ok: false, code: 'photo-required' };

  const date = businessDate(capturedAtMs);
  const id = entryId(ctx.vendorId, date, slot);
  const offline = req.offline === true;

  const existing = ctx.existing;
  if (existing && existing.status === 'active') {
    if (existing.clientRequestId === req.clientRequestId) return { ok: true, duplicate: true, entryId: id };
    return { ok: false, code: 'slot-taken', existingId: id, markConflict: offline };
  }

  if (slot === 'extra2' && !ctx.siblings.some((s) => s.slot === 'extra1' && s.status === 'active')) return { ok: false, code: 'slot-order' };

  const revisionNo = (existing?.revision ?? 0) + 1;
  const expectedPath = photoPathFor(ctx.vendorId, date, slot, revisionNo);
  if (req.photoPath !== expectedPath) {
    // Same file name pattern but another revision: the phone had an out-of-date view of this slot.
    const sameSlot = req.photoPath.startsWith(expectedPath.slice(0, expectedPath.lastIndexOf('_r') + 2));
    return sameSlot ? { ok: false, code: 'stale-revision', expectedRevision: revisionNo } : { ok: false, code: 'invalid-photo-path' };
  }

  const flags: Flag[] = [];
  if (gps.gps === null) flags.push('gps_unavailable');
  if (!offline && Math.abs(capturedAtMs - ctx.nowMs) > CLOCK_TOLERANCE_MS) flags.push('time_mismatch');
  if (offline && (ctx.nowMs - capturedAtMs > LATE_SYNC_AFTER_MS || monthKey(capturedAtMs) !== monthKey(ctx.nowMs))) flags.push('late_sync');

  const liters = req.liters;
  const entry: EntryRecord = {
    vendorId: ctx.vendorId, date, month: date.slice(0, 7), slot, liters, photoPath: req.photoPath,
    capturedAtMs, receivedAtMs: ctx.nowMs, gps: gps.gps, enteredBy: 'vendor', note: null, status: 'active', voidReason: null, voidedAtMs: null,
    flags, editFlagOpen: false, editReviewedAtMs: null, lastEditedAtMs: null, revision: revisionNo, clientRequestId: req.clientRequestId,
  };
  const revision: RevisionRecord = {
    n: revisionNo, action: 'create',
    before: existing ? { liters: existing.liters, photoPath: existing.photoPath, status: existing.status, gps: existing.gps } : null,
    after: { liters, photoPath: req.photoPath, status: 'active', gps: gps.gps },
    byRole: 'vendor', byUid: ctx.vendorId, reason: null, photoPath: req.photoPath, atMs: ctx.nowMs,
  };
  return { ok: true, duplicate: false, entryId: id, entry, revision };
}
