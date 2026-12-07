// Implements: EDT-001, EDT-002, EDT-003, EDT-004, EDT-005, EDT-006, EDT-008, EDT-009, LOG-009, VMG-005, VMG-006, VMG-007, NTF-004, NTF-007, SEC-003, SEC-004
import { HttpsError, onCall, type CallableRequest } from 'firebase-functions/v2/https';
import { db } from '../firebase.ts';
import { planAdminCreate, planEdit, planMarkReviewed, planVoid, type Actor, type AdminCreateError, type ChangeError } from '../domain/entryChanges.ts';
import { formatDate, formatLitersText, slotName } from '../domain/messages.ts';
import { resolveSession } from '../domain/session.ts';
import { entryId, isRealDate, isSlot } from '../domain/time.ts';
import type { EntryRecord } from '../domain/types.ts';
import { adminPhone, invalid, isAdminByEmail, requireAdmin, requirePhone } from '../guards.ts';
import { writeAudit } from '../audit.ts';
import { alertAdmin, pushToUser } from '../notify.ts';
import { entryFromDoc, entryToDoc, revisionToDoc, vendorFromDoc } from '../store/mappers.ts';
import { photoExists } from './entries.ts';

// @req EDT-001, EDT-002, EDT-003
function failure(code: ChangeError | AdminCreateError, expectedRevision?: number): HttpsError {
  switch (code) {
    case 'not-owner':
    case 'not-active-vendor':
    case 'vendor-not-eligible':
      return new HttpsError('permission-denied', code);
    case 'voided':
    case 'month-locked':
    case 'already-voided':
    case 'no-change':
    case 'slot-taken':
    case 'slot-order':
      return new HttpsError('failed-precondition', code);
    case 'stale-revision':
      return new HttpsError('failed-precondition', code, { expectedRevision });
    default:
      return invalid(code, expectedRevision === undefined ? undefined : { expectedRevision });
  }
}

/** Who is calling: the admin, or a vendor with the status read from the database (so a deactivation is effective at once). */
// @req SEC-003, EDT-001, EDT-003
async function actorOf(req: CallableRequest): Promise<Actor> {
  if (isAdminByEmail(req)) return { role: 'admin', uid: req.auth!.uid };
  const phone = requirePhone(req);
  const uid = req.auth!.uid;
  if (resolveSession(phone, adminPhone(), null).role === 'admin') return { role: 'admin', uid };
  const vendor = await db().doc(`vendors/${uid}`).get();
  if (!vendor.exists) throw new HttpsError('permission-denied', 'not-a-vendor');
  return { role: 'vendor', uid, status: vendorFromDoc(vendor.data()!).status };
}

// @req EDT-001
function entryIdFrom(data: Record<string, unknown>): string {
  if (typeof data.entryId !== 'string' || data.entryId === '') throw invalid('entry-required');
  return data.entryId;
}

// @req EDT-004
const snapshotOf = (e: EntryRecord) => ({ liters: e.liters, photoPath: e.photoPath, status: e.status });

/**
 * Edit liters and/or retake the photo. A vendor may do it for their own entries of the current month and the admin is flagged;
 * the admin may edit any entry with a reason and the vendor is told. Date and slot never change. Every edit adds a revision.
 */
// @req EDT-001, EDT-002, EDT-003, EDT-004, EDT-005, EDT-009, NTF-004, NTF-007, VMG-007, SEC-003, SEC-004
export const editEntry = onCall(async (req) => {
  const actor = await actorOf(req);
  const data = (req.data ?? {}) as Record<string, unknown>;
  const id = entryIdFrom(data);
  const ref = db().doc(`entries/${id}`);
  const nowMs = Date.now();

  const plan = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError('not-found', 'entry-not-found');
    const before = entryFromDoc(snap.data()!);
    const planned = planEdit(before, data, actor, nowMs);
    if (!planned.ok) return { planned, before };
    if (planned.entry.photoPath && planned.entry.photoPath !== before.photoPath && !(await photoExists(planned.entry.photoPath))) {
      return { planned: { ok: false as const, code: 'invalid-photo-path' as const }, before };
    }
    tx.set(ref, entryToDoc(planned.entry));
    tx.set(ref.collection('revisions').doc(String(planned.revision.n)), revisionToDoc(planned.revision));
    return { planned, before };
  });
  const { planned, before } = plan;
  if (!planned.ok) throw failure(planned.code, planned.expectedRevision);

  const vendorId = before.vendorId;
  const vendorSnap = await db().doc(`vendors/${vendorId}`).get();
  const vendorName = vendorSnap.exists ? vendorFromDoc(vendorSnap.data()!).name : '';
  if (actor.role === 'vendor') {
    await alertAdmin({
      type: 'vendor_edit', vendorId, entryId: id, kind: 'vendor_edit', route: `admin/entry/${id}`,
      payload: { name: vendorName, date: before.date, slot: before.slot, before: planned.beforeLiters, after: planned.afterLiters },
      params: (lang) => ({ name: vendorName, date: formatDate(lang, before.date), slot: slotName(lang, before.slot), before: formatLitersText(planned.beforeLiters), after: formatLitersText(planned.afterLiters) }),
      data: { entryId: id, vendorId },
    });
  } else {
    await writeAudit({ action: 'edit_entry', targetType: 'entry', targetId: id, vendorId, before: snapshotOf(before), after: snapshotOf(planned.entry) });
    await pushToUser(vendorId, {
      kind: 'entry_admin_edited', route: `vendor/entry/${id}`, data: { entryId: id },
      params: (lang) => ({ date: formatDate(lang, before.date), slot: slotName(lang, before.slot), before: formatLitersText(planned.beforeLiters), after: formatLitersText(planned.afterLiters), reason: planned.revision.reason ?? '' }),
    });
  }
  return { entryId: id, revision: planned.entry.revision, flags: planned.entry.flags };
});

/** Admin only: cancel an entry with a reason. It stops counting, stays visible, and its slot is free again (LOG-009). */
// @req LOG-009, EDT-004, NTF-007, VMG-007
export const voidEntry = onCall(async (req) => {
  const adminUid = requireAdmin(req);
  const data = (req.data ?? {}) as Record<string, unknown>;
  const id = entryIdFrom(data);
  const ref = db().doc(`entries/${id}`);

  const result = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError('not-found', 'entry-not-found');
    const before = entryFromDoc(snap.data()!);
    const planned = planVoid(before, data.reason, adminUid, Date.now());
    if (planned.ok) {
      tx.set(ref, entryToDoc(planned.entry));
      tx.set(ref.collection('revisions').doc(String(planned.revision.n)), revisionToDoc(planned.revision));
    }
    return { planned, before };
  });
  if (!result.planned.ok) throw failure(result.planned.code);
  const { before, planned } = result;
  await writeAudit({ action: 'void_entry', targetType: 'entry', targetId: id, vendorId: before.vendorId, before: snapshotOf(before), after: { ...snapshotOf(planned.entry), reason: planned.entry.voidReason } });
  await pushToUser(before.vendorId, {
    kind: 'entry_admin_voided', route: `vendor/entry/${id}`, data: { entryId: id },
    params: (lang) => ({ date: formatDate(lang, before.date), slot: slotName(lang, before.slot), reason: planned.entry.voidReason ?? '' }),
  });
  return { entryId: id, revision: planned.entry.revision };
});

/** Admin only: close the "edited, needs review" flag of an entry (EDT-006). */
// @req EDT-006
export const markEditReviewed = onCall(async (req) => {
  requireAdmin(req);
  const id = entryIdFrom((req.data ?? {}) as Record<string, unknown>);
  const ref = db().doc(`entries/${id}`);
  const result = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError('not-found', 'entry-not-found');
    const planned = planMarkReviewed(entryFromDoc(snap.data()!), Date.now());
    if (planned.ok) tx.set(ref, entryToDoc(planned.entry));
    return planned;
  });
  if (!result.ok) throw new HttpsError('failed-precondition', result.code);
  return { ok: true };
});

/** Admin only: log a delivery for a vendor who could not (VMG-005). The vendor is told and sees "Entered by admin" (VMG-006). */
// @req VMG-005, VMG-006, EDT-004, NTF-007, VMG-007
export const adminCreateEntry = onCall(async (req) => {
  const adminUid = requireAdmin(req);
  const data = (req.data ?? {}) as Record<string, unknown>;
  const nowMs = Date.now();
  const vendorId = typeof data.vendorId === 'string' ? data.vendorId : '';
  const vendorSnap = vendorId ? await db().doc(`vendors/${vendorId}`).get() : null;
  const vendorStatus = vendorSnap?.exists ? vendorFromDoc(vendorSnap.data()!).status : 'missing';

  // The entry id needs a valid date and slot; bad input gets the planner's own error message.
  if (!vendorId || !isRealDate(data.date) || !isSlot(data.slot)) {
    const probe = planAdminCreate(data, { vendorStatus, nowMs, adminUid, existing: null, siblings: [] });
    throw probe.ok ? invalid('invalid-request') : failure(probe.code, probe.expectedRevision);
  }
  const id = entryId(vendorId, data.date, data.slot);
  const ref = db().doc(`entries/${id}`);

  const result = await db().runTransaction(async (tx) => {
    const [snap, siblingsSnap] = await Promise.all([tx.get(ref), tx.get(db().collection('entries').where('vendorId', '==', vendorId).where('date', '==', data.date))]);
    const planned = planAdminCreate(data, {
      vendorStatus, nowMs, adminUid, existing: snap.exists ? entryFromDoc(snap.data()!) : null, siblings: siblingsSnap.docs.map((d) => entryFromDoc(d.data())),
    });
    if (!planned.ok) return planned;
    if (planned.entry.photoPath && !(await photoExists(planned.entry.photoPath))) return { ok: false as const, code: 'invalid-photo-path' as const, expectedRevision: undefined };
    tx.set(ref, entryToDoc(planned.entry));
    tx.set(ref.collection('revisions').doc(String(planned.revision.n)), revisionToDoc(planned.revision));
    return planned;
  });
  if (!result.ok) throw failure(result.code, result.expectedRevision);

  await writeAudit({ action: 'log_on_behalf', targetType: 'entry', targetId: id, vendorId, before: null, after: { liters: result.entry.liters, date: result.entry.date, slot: result.entry.slot, note: result.entry.note } });
  await pushToUser(vendorId, {
    kind: 'entry_admin_created', route: `vendor/entry/${id}`, data: { entryId: id },
    params: (lang) => ({ date: formatDate(lang, result.entry.date), slot: slotName(lang, result.entry.slot), liters: formatLitersText(result.entry.liters), note: result.entry.note ?? '' }),
  });
  return { entryId: id, revision: result.entry.revision };
});
