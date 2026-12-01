// Implements: EDT-001, EDT-002, EDT-003, EDT-004, EDT-005, EDT-009, LOG-009, VMG-005, VMG-006, PHO-004, PHO-006
// Changing an entry after it was created: a vendor edit, an admin edit, a void, and an entry the admin logs for a vendor.
// Every change makes the next immutable revision and leaves the entry's date, slot and vendor untouched.
import { checkAdminMayEdit, checkVendorMayEdit, touchesImmutableFields } from './editWindow.ts';
import { parseGps, photoPathFor } from './entries.ts';
import { isValidLitersNumber } from './liters.ts';
import { businessDate, entryId, isRealDate, isSlot, type Slot } from './time.ts';
import type { EntryRecord, EntrySnapshot, Flag, RevisionRecord, Role } from './types.ts';
import { optionalText, validateReason } from './validation.ts';

export type Actor = { role: 'vendor'; uid: string; status: string } | { role: 'admin'; uid: string };

export interface EditRequest {
  liters?: unknown;
  photoPath?: unknown;
  gps?: unknown;
  reason?: unknown;
  expectedRevision?: unknown;
  date?: unknown;
  slot?: unknown;
  month?: unknown;
  vendorId?: unknown;
}

export type ChangeError =
  | 'invalid-liters' | 'reason-required' | 'reason-invalid' | 'immutable-field' | 'no-change' | 'invalid-gps' | 'invalid-photo-path'
  | 'stale-revision' | 'not-owner' | 'voided' | 'month-locked' | 'not-active-vendor' | 'already-voided';

export type ChangePlan =
  | { ok: true; entry: EntryRecord; revision: RevisionRecord; beforeLiters: number; afterLiters: number }
  | { ok: false; code: ChangeError; expectedRevision?: number };

// @req EDT-004
const snap = (e: Pick<EntryRecord, 'liters' | 'photoPath' | 'status' | 'gps'>): EntrySnapshot => ({ liters: e.liters, photoPath: e.photoPath, status: e.status, gps: e.gps });

/**
 * A vendor edit (liters and/or a retaken photo, current month only) or an admin edit (any month, reason required).
 * A vendor edit adds the `edited` flag and opens it for the admin's review (EDT-005); an admin edit adds the `edited` label only.
 */
// @req EDT-001, EDT-002, EDT-003, EDT-004, EDT-005, EDT-009, PHO-004, PHO-006
export function planEdit(entry: EntryRecord, req: EditRequest, actor: Actor, nowMs: number): ChangePlan {
  const allowed = actor.role === 'vendor' ? checkVendorMayEdit(entry, actor.uid, actor.status, nowMs) : checkAdminMayEdit(entry);
  if (!allowed.ok) return { ok: false, code: allowed.code };
  if (touchesImmutableFields(req, entry)) return { ok: false, code: 'immutable-field' };
  if (req.expectedRevision !== entry.revision) return { ok: false, code: 'stale-revision', expectedRevision: entry.revision };

  let reason: string | null = null;
  if (actor.role === 'admin') {
    const r = validateReason(req.reason, 5);
    if (!r.ok) return { ok: false, code: r.code === 'required' ? 'reason-required' : 'reason-invalid' };
    reason = r.value;
  } else {
    const r = optionalText(req.reason);
    if (!r.ok) return { ok: false, code: 'reason-invalid' };
    reason = r.value;
  }

  let liters = entry.liters;
  if (req.liters !== undefined) {
    if (!isValidLitersNumber(req.liters)) return { ok: false, code: 'invalid-liters' };
    liters = req.liters;
  }

  const nextRevision = entry.revision + 1;
  let photoPath = entry.photoPath;
  let gps = entry.gps;
  const flags: Flag[] = [...entry.flags];
  if (req.photoPath !== undefined && req.photoPath !== null) {
    const expected = photoPathFor(entry.vendorId, entry.date, entry.slot, nextRevision);
    if (req.photoPath !== expected) return { ok: false, code: 'invalid-photo-path' };
    const g = parseGps(req.gps);
    if (!g.ok) return { ok: false, code: 'invalid-gps' };
    photoPath = expected;
    gps = g.gps;
    const hasFlag = flags.includes('gps_unavailable');
    if (gps === null && !hasFlag) flags.push('gps_unavailable');
    if (gps !== null && hasFlag) flags.splice(flags.indexOf('gps_unavailable'), 1);
  }
  if (liters === entry.liters && photoPath === entry.photoPath) return { ok: false, code: 'no-change' };

  if (!flags.includes('edited')) flags.push('edited');
  const next: EntryRecord = {
    ...entry, liters, photoPath, gps, flags, revision: nextRevision, lastEditedAtMs: nowMs,
    ...(actor.role === 'vendor' ? { editFlagOpen: true, editReviewedAtMs: null } : {}),
  };
  const revision: RevisionRecord = {
    n: nextRevision, action: 'edit', before: snap(entry), after: snap(next), byRole: actor.role as Role, byUid: actor.uid, reason, photoPath, atMs: nowMs,
  };
  return { ok: true, entry: next, revision, beforeLiters: entry.liters, afterLiters: liters };
}

/** Admin cancels an entry with a reason: it stops counting, stays visible, and its slot becomes free again (LOG-009). */
// @req LOG-009, EDT-004
export function planVoid(entry: EntryRecord, reasonInput: unknown, adminUid: string, nowMs: number): ChangePlan {
  if (entry.status === 'voided') return { ok: false, code: 'already-voided' };
  const r = validateReason(reasonInput, 5);
  if (!r.ok) return { ok: false, code: r.code === 'required' ? 'reason-required' : 'reason-invalid' };
  const nextRevision = entry.revision + 1;
  const next: EntryRecord = { ...entry, status: 'voided', voidReason: r.value, voidedAtMs: nowMs, editFlagOpen: false, revision: nextRevision, lastEditedAtMs: nowMs };
  const revision: RevisionRecord = { n: nextRevision, action: 'void', before: snap(entry), after: snap(next), byRole: 'admin', byUid: adminUid, reason: r.value, photoPath: entry.photoPath, atMs: nowMs };
  return { ok: true, entry: next, revision, beforeLiters: entry.liters, afterLiters: entry.liters };
}

/** Admin closes the review flag of a vendor edit (EDT-006). */
// @req EDT-006
export function planMarkReviewed(entry: EntryRecord, nowMs: number): { ok: true; entry: EntryRecord } | { ok: false; code: 'not-open' } {
  if (!entry.editFlagOpen) return { ok: false, code: 'not-open' };
  return { ok: true, entry: { ...entry, editFlagOpen: false, editReviewedAtMs: nowMs } };
}

export interface AdminCreateRequest {
  vendorId?: unknown;
  date?: unknown;
  slot?: unknown;
  liters?: unknown;
  note?: unknown;
  photoPath?: unknown;
  gps?: unknown;
}

export type AdminCreateError =
  | 'invalid-date' | 'future-date' | 'invalid-slot' | 'invalid-liters' | 'note-required' | 'note-invalid' | 'invalid-photo-path' | 'invalid-gps'
  | 'vendor-not-eligible' | 'slot-taken' | 'slot-order' | 'stale-revision';

export type AdminCreatePlan =
  | { ok: true; entryId: string; entry: EntryRecord; revision: RevisionRecord }
  | { ok: false; code: AdminCreateError; expectedRevision?: number };

/**
 * The admin logs a delivery for a vendor who could not: any date up to today, any free slot, a note of at least 5 characters, an
 * optional photo (taken with the camera). The entry is marked as entered by the admin (VMG-005).
 */
// @req VMG-005, VMG-006, EDT-004
export function planAdminCreate(
  req: AdminCreateRequest,
  ctx: { vendorStatus: string; nowMs: number; adminUid: string; existing: EntryRecord | null; siblings: readonly Pick<EntryRecord, 'slot' | 'status'>[] },
): AdminCreatePlan {
  if (typeof req.vendorId !== 'string' || req.vendorId === '' || (ctx.vendorStatus !== 'active' && ctx.vendorStatus !== 'deactivated')) return { ok: false, code: 'vendor-not-eligible' };
  const vendorId = req.vendorId;
  if (!isRealDate(req.date) || req.date < '2020-01-01') return { ok: false, code: 'invalid-date' };
  if (req.date > businessDate(ctx.nowMs)) return { ok: false, code: 'future-date' };
  if (!isSlot(req.slot)) return { ok: false, code: 'invalid-slot' };
  const slot: Slot = req.slot;
  if (!isValidLitersNumber(req.liters)) return { ok: false, code: 'invalid-liters' };
  const note = validateReason(req.note, 5);
  if (!note.ok) return { ok: false, code: note.code === 'required' ? 'note-required' : 'note-invalid' };
  const id = entryId(vendorId, req.date, slot);

  if (ctx.existing && ctx.existing.status === 'active') return { ok: false, code: 'slot-taken' };
  if (slot === 'extra2' && !ctx.siblings.some((s) => s.slot === 'extra1' && s.status === 'active')) return { ok: false, code: 'slot-order' };

  const revisionNo = (ctx.existing?.revision ?? 0) + 1;
  let photoPath: string | null = null;
  let gps = null;
  if (req.photoPath !== undefined && req.photoPath !== null) {
    const expected = photoPathFor(vendorId, req.date, slot, revisionNo);
    if (req.photoPath !== expected) return { ok: false, code: 'invalid-photo-path', expectedRevision: revisionNo };
    photoPath = expected;
    const g = parseGps(req.gps);
    if (!g.ok) return { ok: false, code: 'invalid-gps' };
    gps = g.gps;
  }

  const entry: EntryRecord = {
    vendorId, date: req.date, month: req.date.slice(0, 7), slot, liters: req.liters, photoPath, capturedAtMs: ctx.nowMs, receivedAtMs: ctx.nowMs, gps,
    enteredBy: 'admin', note: note.value, status: 'active', voidReason: null, voidedAtMs: null, flags: ['admin_entered'], editFlagOpen: false,
    editReviewedAtMs: null, lastEditedAtMs: null, revision: revisionNo, clientRequestId: null,
  };
  const revision: RevisionRecord = {
    n: revisionNo, action: 'create', before: ctx.existing ? snap(ctx.existing) : null, after: snap(entry), byRole: 'admin', byUid: ctx.adminUid, reason: note.value, photoPath, atMs: ctx.nowMs,
  };
  return { ok: true, entryId: id, entry, revision };
}
