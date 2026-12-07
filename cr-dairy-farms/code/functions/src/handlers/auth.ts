// Implements: AUTH-003, AUTH-004, AUTH-009, AUTH-007, REG-001, REG-002, REG-007, REG-008, SEC-008
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { auth, db } from '../firebase.ts';
import { claimsFor, planRegistration, resolveSession, type Claims } from '../domain/session.ts';
import { normalizePhone, validateSignup } from '../domain/validation.ts';
import { adminPhone, invalid, isAdminByEmail, requirePhone, requireUid } from '../guards.ts';
import { alertAdmin } from '../notify.ts';
import { userToDoc, vendorFromDoc, vendorToDoc } from '../store/mappers.ts';

// @req AUTH-007
async function applyClaims(uid: string, current: Record<string, unknown>, wanted: Claims): Promise<boolean> {
  const same = current.role === wanted.role && (wanted.role === 'admin' || current.status === wanted.status);
  if (same) return false;
  await auth().setCustomUserClaims(uid, wanted);
  return true;
}

/**
 * Called by the app right after every sign-in. Works out who the caller is, creates their profile and puts role/status on
 * their token so security rules can enforce them (AUTH-003, AUTH-004, AUTH-007). The app then refreshes its token.
 */
// @req AUTH-003, AUTH-004, AUTH-007, AUTH-009
export const bootstrapSession = onCall(async (req) => {
  const uid = requireUid(req);
  const byEmail = isAdminByEmail(req);
  const phone = byEmail ? (normalizePhone(req.auth?.token.phone_number) ?? '') : requirePhone(req);
  const vendorSnap = await db().doc(`vendors/${uid}`).get();
  const vendor = vendorSnap.exists ? vendorFromDoc(vendorSnap.data()!) : null;
  const session = resolveSession(phone, adminPhone(), vendor, byEmail);
  const claims = claimsFor(session);
  let claimsChanged = false;
  if (claims) {
    claimsChanged = await applyClaims(uid, req.auth!.token as unknown as Record<string, unknown>, claims);
    const userRef = db().doc(`users/${uid}`);
    if (!(await userRef.get()).exists) {
      const chosen = (req.data as { language?: unknown } | null)?.language === 'te' ? 'te' : 'en';
      await userRef.set(userToDoc({ role: claims.role, phone, language: chosen, fcmTokens: [], createdAtMs: Date.now() }));
    }
  }
  return { ...session, claimsChanged };
});

/**
 * A verified phone number with no account creates a pending vendor and alerts the admin; a rejected vendor may resubmit
 * (REG-001, REG-002, REG-007). An existing account is never overwritten (REG-008).
 */
// @req REG-001, REG-002, REG-007, REG-008, SEC-008
export const registerVendor = onCall(async (req) => {
  const uid = requireUid(req);
  if (isAdminByEmail(req)) throw new HttpsError('failed-precondition', 'admin-cannot-register');
  const phone = requirePhone(req);
  if (phone === adminPhone()) throw new HttpsError('failed-precondition', 'admin-cannot-register');
  const parsed = validateSignup(req.data);
  if (!parsed.ok) throw invalid('validation-failed', { errors: parsed.errors });
  if ((req.data as { consent?: unknown }).consent !== true) throw invalid('consent-required');

  const now = Date.now();
  const vendorRef = db().doc(`vendors/${uid}`);
  const userRef = db().doc(`users/${uid}`);
  const plan = await db().runTransaction(async (tx) => {
    const [vendorSnap, userSnap] = await Promise.all([tx.get(vendorRef), tx.get(userRef)]);
    const planned = planRegistration(vendorSnap.exists ? vendorFromDoc(vendorSnap.data()!) : null, parsed.value, phone, now);
    if (!planned.ok) return planned;
    tx.set(vendorRef, vendorToDoc(planned.vendor));
    if (userSnap.exists) tx.update(userRef, { role: 'vendor', language: planned.language });
    else tx.set(userRef, userToDoc({ role: 'vendor', phone, language: planned.language, fcmTokens: [], createdAtMs: now }));
    return planned;
  });
  if (!plan.ok) throw new HttpsError('already-exists', 'account-exists', { status: plan.status });

  await auth().setCustomUserClaims(uid, { role: 'vendor', status: 'pending' });
  await alertAdmin({
    type: 'new_signup', vendorId: uid, kind: 'new_signup', route: 'admin/approvals',
    payload: { name: plan.vendor.name, shop: plan.vendor.shopName },
    params: { name: plan.vendor.name, shop: plan.vendor.shopName },
    data: { vendorId: uid },
  });
  return { ok: true, status: 'pending', kind: plan.kind };
});
