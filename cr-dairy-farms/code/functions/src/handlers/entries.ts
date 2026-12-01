// Implements: LOG-001, LOG-005, LOG-006, LOG-008, PHO-001, PHO-004, PHO-006, PHO-009, OFF-003, OFF-004, OFF-005, NTF-006, SEC-002, DATA-003, DATA-004
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { bucket, db } from '../firebase.ts';
import { planCreate, type CreateError } from '../domain/entries.ts';
import { formatDate, slotName } from '../domain/messages.ts';
import type { EntryRecord } from '../domain/types.ts';
import { invalid, requireActiveVendor } from '../guards.ts';
import { alertAdmin } from '../notify.ts';
import { entryFromDoc, entryToDoc, revisionToDoc } from '../store/mappers.ts';
import { businessDate, isSlot, type Slot } from '../domain/time.ts';

// @req PHO-006
export async function photoExists(path: string): Promise<boolean> {
  const [exists] = await bucket().file(path).exists();
  return exists;
}

// @req LOG-006
function failure(code: CreateError, extra: { existingId?: string; expectedRevision?: number }): HttpsError {
  if (code === 'slot-taken') return new HttpsError('already-exists', 'slot-taken', { existingId: extra.existingId });
  if (code === 'stale-revision') return new HttpsError('failed-precondition', 'stale-revision', { expectedRevision: extra.expectedRevision });
  if (code === 'slot-order') return new HttpsError('failed-precondition', code);
  return invalid(code);
}

/**
 * A vendor logs a delivery: slot, liters, photo (already uploaded to its exact path), capture time and GPS.
 * One entry per slot per day; repeating the same request is harmless; a different entry for a taken slot is a conflict
 * that is kept aside and reported to the admin (LOG-008, OFF-004).
 */
// @req LOG-001, LOG-005, LOG-006, LOG-008, PHO-001, PHO-004, PHO-006, PHO-009, OFF-003, OFF-004, OFF-005, NTF-006, SEC-002
export const createEntry = onCall(async (req) => {
  const { uid, vendor } = await requireActiveVendor(req);
  const data = (req.data ?? {}) as Record<string, unknown>;
  const nowMs = Date.now();

  // The entry's id depends on the capture date, so bad input is reported before any database read.
  if (!isSlot(data.slot) || typeof data.capturedAtMs !== 'number') {
    const probe = planCreate(data, { vendorId: uid, nowMs, existing: null, siblings: [] });
    throw probe.ok ? invalid('invalid-request') : failure(probe.code, probe);
  }
  const date = businessDate(data.capturedAtMs);
  const id = `${uid}_${date.replaceAll('-', '')}_${data.slot}`;
  const ref = db().doc(`entries/${id}`);

  const plan = await db().runTransaction(async (tx) => {
    const [snap, siblingsSnap] = await Promise.all([
      tx.get(ref),
      tx.get(db().collection('entries').where('vendorId', '==', uid).where('date', '==', date)),
    ]);
    const existing: EntryRecord | null = snap.exists ? entryFromDoc(snap.data()!) : null;
    const siblings = siblingsSnap.docs.map((d) => entryFromDoc(d.data()));
    const planned = planCreate(data, { vendorId: uid, nowMs, existing, siblings });
    if (!planned.ok || planned.duplicate) return planned;
    if (!(await photoExists(planned.entry.photoPath!))) return { ok: false as const, code: 'photo-required' as const };
    tx.set(ref, entryToDoc(planned.entry));
    tx.set(ref.collection('revisions').doc(String(planned.revision.n)), revisionToDoc(planned.revision));
    return planned;
  });

  if (!plan.ok) {
    if (plan.code === 'slot-taken' && plan.markConflict) {
      // An upload that was waiting offline met an entry that was logged in the meantime: keep the server copy, flag it, tell the admin.
      await ref.update({ flags: FieldValue.arrayUnion('sync_conflict') });
      await alertAdmin({
        type: 'sync_conflict', vendorId: uid, entryId: id, kind: 'sync_conflict', route: `admin/entry/${id}`,
        payload: { name: vendor.name, date, slot: data.slot },
        params: (lang) => ({ name: vendor.name, date: formatDate(lang, date), slot: slotName(lang, data.slot as Slot) }),
        data: { entryId: id, vendorId: uid },
      });
    }
    throw failure(plan.code, plan);
  }
  if (plan.duplicate) return { entryId: plan.entryId, duplicate: true };
  return { entryId: plan.entryId, duplicate: false, flags: plan.entry.flags, revision: plan.entry.revision };
});
