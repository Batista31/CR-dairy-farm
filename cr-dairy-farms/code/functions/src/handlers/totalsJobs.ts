// Implements: ADB-008, DATA-005
import { onDocumentWritten } from 'firebase-functions/v2/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { requireAdmin } from '../guards.ts';
import { recomputeAll, recomputeVendorMonth } from '../totals.ts';

/** Within seconds of any change to an entry (new, edited, voided) the totals are recalculated (ADB-008, within 10 s). */
// @req ADB-008, DATA-005, NFR-003
export const onEntryWritten = onDocumentWritten('entries/{entryId}', async (event) => {
  const data = event.data?.after.data() ?? event.data?.before.data();
  if (!data || typeof data.vendorId !== 'string' || typeof data.month !== 'string') return;
  await recomputeVendorMonth(data.vendorId, data.month);
});

/** Every night at 02:00 IST all totals are recalculated from the entries, correcting anything that drifted (ADB-008). */
// @req ADB-008
export const nightlyRecompute = onSchedule({ schedule: '0 2 * * *', timeZone: 'Asia/Kolkata' }, async () => {
  await recomputeAll();
});

/** Admin only: recalculate now, for this and last month or for the given months. */
// @req ADB-008
export const recomputeTotals = onCall(async (req) => {
  requireAdmin(req);
  const months = (req.data as { months?: unknown } | null)?.months;
  if (months !== undefined && (!Array.isArray(months) || !months.every((m) => typeof m === 'string' && /^\d{4}-\d{2}$/.test(m)))) {
    throw new HttpsError('invalid-argument', 'invalid-months');
  }
  return { recomputed: await recomputeAll(months as string[] | undefined) };
});
