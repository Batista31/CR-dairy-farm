// Implements: PRC-001, PRC-002, PRC-004, DATA-006, VMG-007, ADB-008
import { Timestamp } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { db } from '../firebase.ts';
import { planEndRate, planSetRate, type RateError, type RatePlan } from '../domain/rates.ts';
import type { RateRecord } from '../domain/types.ts';
import { invalid, requireAdmin } from '../guards.ts';
import { writeAudit } from '../audit.ts';
import { rateFromDoc } from '../store/mappers.ts';
import { recomputeVendorMonthsFrom } from '../totals.ts';

// @req PRC-001
async function vendorIdFrom(data: Record<string, unknown>): Promise<string> {
  if (typeof data.vendorId !== 'string' || data.vendorId === '') throw invalid('vendor-required');
  if (!(await db().doc(`vendors/${data.vendorId}`).get()).exists) throw new HttpsError('not-found', 'vendor-not-found');
  return data.vendorId;
}

// @req PRC-001, PRC-002
async function loadHistory(vendorId: string): Promise<RateRecord[]> {
  const snap = await db().collection(`rates/${vendorId}/history`).get();
  return snap.docs.map((d) => rateFromDoc(d.id, d.data()));
}

/** Writes the plan, recalculates the affected months (so amounts follow the new rate) and records the change in the audit log. */
// @req PRC-001, PRC-002, PRC-004, VMG-007, ADB-008
async function commit(vendorId: string, plan: Extract<RatePlan, { ok: true }>, before: RateRecord[], action: 'set_rate' | 'end_rate'): Promise<void> {
  const batch = db().batch();
  for (const w of plan.writes) {
    const ref = db().doc(`rates/${vendorId}/history/${w.id}`);
    const data = { ...w.data, setAt: Timestamp.now() };
    if (w.created) batch.set(ref, data);
    else batch.update(ref, { effectiveFrom: data.effectiveFrom, ratePerLiter: data.ratePerLiter, effectiveTo: data.effectiveTo, setAt: data.setAt });
  }
  await batch.commit();
  await recomputeVendorMonthsFrom(vendorId, plan.fromDate.slice(0, 7));
  const after = await loadHistory(vendorId);
  const brief = (h: RateRecord[]) => h.map((r) => ({ from: r.effectiveFrom, to: r.effectiveTo, rate: r.ratePerLiter }));
  await writeAudit({ action, targetType: 'rate', targetId: vendorId, vendorId, before: brief(before), after: brief(after) });
}

// @req PRC-001
function planFailure(code: RateError): HttpsError {
  return code === 'no-open-rate' || code === 'before-start' ? new HttpsError('failed-precondition', code) : invalid(code);
}

/** Admin only: price per liter for a vendor from a date (default today). Money is shown only where every entry has a rate (PRC-003). */
// @req PRC-001, PRC-002, VMG-007
export const setRate = onCall(async (req) => {
  requireAdmin(req);
  const data = (req.data ?? {}) as Record<string, unknown>;
  const vendorId = await vendorIdFrom(data);
  const before = await loadHistory(vendorId);
  const plan = planSetRate(before, { ratePerLiter: data.ratePerLiter, effectiveFrom: data.effectiveFrom }, Date.now());
  if (!plan.ok) throw planFailure(plan.code);
  await commit(vendorId, plan, before, 'set_rate');
  return { ok: true, effectiveFrom: plan.fromDate };
});

/** Admin only: stop pricing a vendor from a date; entries from that day on show liters only (PRC-004). */
// @req PRC-004, VMG-007
export const endRate = onCall(async (req) => {
  requireAdmin(req);
  const data = (req.data ?? {}) as Record<string, unknown>;
  const vendorId = await vendorIdFrom(data);
  const before = await loadHistory(vendorId);
  const plan = planEndRate(before, data.from);
  if (!plan.ok) throw planFailure(plan.code);
  await commit(vendorId, plan, before, 'end_rate');
  return { ok: true, from: plan.fromDate };
});
