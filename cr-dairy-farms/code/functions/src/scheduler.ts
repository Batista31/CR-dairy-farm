// Implements: NTF-002, NTF-005, ADB-005, SET-003, DATA-014
// The 15-minute check: Morning/Evening reminders to vendors and the daily missed digest to the admin, each sent once per day.
import { FieldValue } from 'firebase-admin/firestore';
import { db } from './firebase.ts';
import { formatDate, slotName } from './domain/messages.ts';
import { planSchedule, type ActiveVendor } from './domain/schedule.ts';
import { addDays, businessDate, type Slot } from './domain/time.ts';
import { alertAdmin, pushToUser } from './notify.ts';
import { ms, settingsFromDoc } from './store/mappers.ts';

export interface SchedulerResult {
  reminders: { kind: string; vendors: number }[];
  digests: { date: string; missed: number }[];
}

/** Writes the marker only if it does not exist yet, so two overlapping runs never both send (DATA-014). */
// @req DATA-014
async function claim(marker: string, data: Record<string, unknown>): Promise<boolean> {
  try {
    await db().doc(`schedulerMarkers/${marker}`).create({ ...data, sentAt: FieldValue.serverTimestamp() });
    return true;
  } catch (error) {
    if ((error as { code?: number }).code === 6) return false; // ALREADY_EXISTS
    throw error;
  }
}

/** One scheduler pass at [nowMs]. Returns what it sent, for the logs and for tests. */
// @req NTF-002, NTF-005, ADB-005, SET-003, DATA-014
export async function runScheduler(nowMs: number): Promise<SchedulerResult> {
  const today = businessDate(nowMs);
  const yesterday = addDays(today, -1);
  const settings = settingsFromDoc((await db().doc('settings/app').get()).data());

  const vendorDocs = await db().collection('vendors').where('status', '==', 'active').get();
  const vendors: ActiveVendor[] = vendorDocs.docs.map((d) => ({ uid: d.id, name: d.data().name ?? '', approvedAtMs: ms(d.data().approvedAt) }));
  const entryDocs = await db().collection('entries').where('date', 'in', [today, yesterday]).get();
  const entries = entryDocs.docs.map((d) => ({ vendorId: d.data().vendorId as string, slot: d.data().slot as Slot, status: d.data().status as 'active' | 'voided', date: d.data().date as string }));

  const candidates = [`${today}_morning_reminder`, `${today}_evening_reminder`, `${today}_missed_digest`, `${yesterday}_missed_digest`];
  const markerDocs = await db().getAll(...candidates.map((m) => db().doc(`schedulerMarkers/${m}`)));
  const sent = new Set(markerDocs.filter((d) => d.exists).map((d) => d.id));

  const plan = planSchedule({ nowMs, settings, vendors, entries, sent });
  const result: SchedulerResult = { reminders: [], digests: [] };

  for (const r of plan.reminders) {
    if (!(await claim(r.marker, { kind: r.kind, date: today, count: r.vendorIds.length }))) continue;
    await Promise.all(r.vendorIds.map((uid) => pushToUser(uid, { kind: r.kind, route: 'vendor/home' })));
    result.reminders.push({ kind: r.kind, vendors: r.vendorIds.length });
  }

  const names = new Map(vendors.map((v) => [v.uid, v.name]));
  for (const d of plan.digests) {
    if (!(await claim(d.marker, { kind: 'missed_digest', date: d.date, count: d.missed.length }))) continue;
    result.digests.push({ date: d.date, missed: d.missed.length });
    if (d.missed.length === 0) continue; // nothing missed: no alert
    const perVendor = new Map<string, Slot[]>();
    for (const m of d.missed) perVendor.set(m.vendorId, [...(perVendor.get(m.vendorId) ?? []), m.slot]);
    await alertAdmin({
      type: 'missed_digest', kind: 'missed_digest', route: 'admin/missed', data: { date: d.date },
      payload: { date: d.date, count: d.missed.length, vendors: perVendor.size },
      params: (lang) => ({
        count: d.missed.length,
        date: formatDate(lang, d.date),
        list: [...perVendor].map(([uid, slots]) => `${names.get(uid) ?? uid} (${slots.map((s) => slotName(lang, s)).join(', ')})`).join('; '),
      }),
    });
  }
  return result;
}
