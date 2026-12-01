// Implements: ADB-008, DATA-005, PRC-002, PRC-003
// Keeps dailyTotals, monthlyTotals, farmDaily and farmMonthly up to date so dashboards never read every entry.
import { Timestamp, type DocumentData } from 'firebase-admin/firestore';
import { db } from './firebase.ts';
import { computeDaily, computeFarmDaily, computeFarmMonthly, computeMonthly } from './domain/totals.ts';
import { monthKey, previousMonths } from './domain/time.ts';
import { entryFromDoc, rateFromDoc } from './store/mappers.ts';

// @req DATA-005
const at = (ms: number | null) => (ms === null ? null : Timestamp.fromMillis(ms));

/** Recalculates one vendor's month from its entries and rates, then the farm totals for the days and month it touches. */
// @req ADB-008, DATA-005, PRC-002, PRC-003, NFR-003
export async function recomputeVendorMonth(vendorId: string, month: string): Promise<void> {
  const [entriesSnap, ratesSnap, dailySnap] = await Promise.all([
    db().collection('entries').where('vendorId', '==', vendorId).where('month', '==', month).get(),
    db().collection(`rates/${vendorId}/history`).get(),
    db().collection('dailyTotals').where('vendorId', '==', vendorId).where('month', '==', month).get(),
  ]);
  const entries = entriesSnap.docs.map((d) => entryFromDoc(d.data()));
  const rates = ratesSnap.docs.map((d) => rateFromDoc(d.id, d.data()));
  const dates = new Set<string>([...entries.map((e) => e.date), ...dailySnap.docs.map((d) => d.data().date as string)]);

  const batch = db().batch();
  for (const date of dates) {
    const t = computeDaily(vendorId, date, entries);
    const doc: DocumentData = { vendorId, date, month, liters: t.liters, entryCount: t.entryCount, lastEntryAt: at(t.lastEntryAtMs), openFlags: t.openFlags };
    batch.set(db().doc(`dailyTotals/${vendorId}_${date}`), doc);
  }
  const m = computeMonthly(vendorId, month, entries, rates);
  const monthly: DocumentData = {
    vendorId, month, liters: m.liters, entryCount: m.entryCount, daysLogged: m.daysLogged, lastEntryAt: at(m.lastEntryAtMs), openFlags: m.openFlags,
    amount: m.amount, pricedEntries: m.pricedEntries, unpricedEntries: m.unpricedEntries,
  };
  batch.set(db().doc(`monthlyTotals/${vendorId}_${month}`), monthly);
  await batch.commit();

  for (const date of dates) await recomputeFarmDay(date);
  await recomputeFarmMonth(month);
}

// @req ADB-008, DATA-005
export async function recomputeFarmDay(date: string): Promise<void> {
  const snap = await db().collection('dailyTotals').where('date', '==', date).get();
  const total = computeFarmDaily(date, snap.docs.map((d) => ({ liters: d.data().liters as number, entryCount: d.data().entryCount as number })));
  await db().doc(`farmDaily/${date}`).set(total);
}

// @req ADB-008, DATA-005
export async function recomputeFarmMonth(month: string): Promise<void> {
  const snap = await db().collection('monthlyTotals').where('month', '==', month).get();
  const total = computeFarmMonthly(month, snap.docs.map((d) => ({ liters: d.data().liters as number, entryCount: d.data().entryCount as number })));
  await db().doc(`farmMonthly/${month}`).set(total);
}

/** Recalculates every vendor for the given months (default: this month and last month). Used nightly and by the admin's repair button. */
// @req ADB-008, NFR-003
export async function recomputeAll(months?: string[]): Promise<number> {
  const list = months ?? previousMonths(monthKey(Date.now()), 2);
  const vendors = await db().collection('vendors').get();
  let count = 0;
  for (const v of vendors.docs) {
    if (v.data().status === 'pending' || v.data().status === 'rejected') continue;
    for (const month of list) {
      await recomputeVendorMonth(v.id, month);
      count++;
    }
  }
  return count;
}

/** After a rate change: recalculates the vendor's months from the month the change starts in up to the current month (PRC-002, PRC-003). */
// @req PRC-002, PRC-003, ADB-008
export async function recomputeVendorMonthsFrom(vendorId: string, fromMonth: string, nowMs = Date.now()): Promise<number> {
  const months = previousMonths(monthKey(nowMs), 36).reverse().filter((m) => m >= fromMonth);
  for (const month of months) await recomputeVendorMonth(vendorId, month);
  return months.length;
}
