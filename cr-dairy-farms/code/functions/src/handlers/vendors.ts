// Implements: REG-005, REG-006, VMG-002, VMG-003, VMG-004, VMG-007, NTF-007
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { auth, db } from '../firebase.ts';
import { planProfileEdit, planReview } from '../domain/vendorReview.ts';
import { validateProfile } from '../domain/validation.ts';
import { invalid, requireAdmin } from '../guards.ts';
import { writeAudit } from '../audit.ts';
import { pushToUser } from '../notify.ts';
import { vendorFromDoc, vendorToDoc } from '../store/mappers.ts';

/**
 * Admin only: approve or reject a sign-up, deactivate or reactivate a vendor. Updates the vendor's token claims, tells the vendor
 * and records the action in the audit log.
 */
// @req REG-005, REG-006, VMG-003, VMG-004, VMG-007, NTF-007
export const reviewVendor = onCall(async (req) => {
  requireAdmin(req);
  const data = (req.data ?? {}) as { vendorId?: unknown; action?: unknown; reason?: unknown };
  if (typeof data.vendorId !== 'string' || data.vendorId === '') throw invalid('vendor-required');
  const vendorId = data.vendorId;
  const ref = db().doc(`vendors/${vendorId}`);

  const plan = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError('not-found', 'vendor-not-found');
    const planned = planReview(vendorFromDoc(snap.data()!), data.action, data.reason, Date.now());
    if (planned.ok) tx.set(ref, vendorToDoc(planned.vendor));
    return planned;
  });
  if (!plan.ok) {
    throw plan.code === 'invalid-transition' ? new HttpsError('failed-precondition', plan.code, { from: plan.from }) : invalid(plan.code);
  }

  await auth().setCustomUserClaims(vendorId, { role: 'vendor', status: plan.vendor.status });
  await writeAudit({ action: plan.audit.action, targetType: 'vendor', targetId: vendorId, vendorId, before: plan.audit.before, after: plan.audit.after });
  await pushToUser(vendorId, {
    kind: plan.notify,
    params: { reason: plan.reason ?? '' },
    route: 'vendor/home',
    data: { vendorId },
  });
  return { ok: true, status: plan.vendor.status };
});

/** Admin only: change a vendor's name, shop, address or area. The phone number is the login and cannot be changed (VMG-002). */
// @req VMG-002, VMG-007
export const editVendorProfile = onCall(async (req) => {
  requireAdmin(req);
  const data = (req.data ?? {}) as Record<string, unknown>;
  if (typeof data.vendorId !== 'string' || data.vendorId === '') throw invalid('vendor-required');
  if ('phone' in data) throw invalid('phone-not-editable');
  const parsed = validateProfile(data);
  if (!parsed.ok) throw invalid('validation-failed', { errors: parsed.errors });
  const vendorId = data.vendorId;
  const ref = db().doc(`vendors/${vendorId}`);

  const result = await db().runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) throw new HttpsError('not-found', 'vendor-not-found');
    const planned = planProfileEdit(vendorFromDoc(snap.data()!), parsed.value);
    if (planned.changed) tx.set(ref, vendorToDoc(planned.vendor));
    return planned;
  });
  if (result.changed) await writeAudit({ action: 'edit_profile', targetType: 'vendor', targetId: vendorId, vendorId, before: result.before, after: result.after });
  return { ok: true, changed: result.changed };
});
