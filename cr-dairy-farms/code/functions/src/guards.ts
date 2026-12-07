// Implements: AUTH-004, AUTH-007, AUTH-009, SEC-002, GEN-004
// Request guards used by every callable function: who is calling, and are they allowed to?
import { HttpsError, type CallableRequest } from 'firebase-functions/v2/https';
import { defineString } from 'firebase-functions/params';
import { db } from './firebase.ts';
import { isAdminEmail, resolveSession } from './domain/session.ts';
import { normalizePhone } from './domain/validation.ts';
import type { VendorRecord } from './domain/types.ts';
import { vendorFromDoc } from './store/mappers.ts';

/** The single admin's phone number, configured on the server (functions/.env), never in the app (AUTH-004). */
const ADMIN_PHONE = defineString('ADMIN_PHONE', { default: '' });

// @req AUTH-004
export function adminPhone(): string {
  return normalizePhone(ADMIN_PHONE.value()) ?? '';
}

/** The backup admin's e-mail address, configured on the server (functions/.env), never in the app (AUTH-009). */
const ADMIN_EMAIL = defineString('ADMIN_EMAIL', { default: '' });

// @req AUTH-009
export function adminEmail(): string {
  return ADMIN_EMAIL.value().trim().toLowerCase();
}

/** True when the caller signed in with the verified admin e-mail and a password (AUTH-009). */
// @req AUTH-009
export function isAdminByEmail(req: CallableRequest): boolean {
  return isAdminEmail(req.auth?.token as Parameters<typeof isAdminEmail>[0], adminEmail());
}

// @req AUTH-007
export function requireUid(req: CallableRequest): string {
  if (!req.auth) throw new HttpsError('unauthenticated', 'sign-in-required');
  return req.auth.uid;
}

// @req AUTH-001
export function requirePhone(req: CallableRequest): string {
  requireUid(req);
  const phone = normalizePhone(req.auth?.token.phone_number);
  if (!phone) throw new HttpsError('unauthenticated', 'phone-sign-in-required');
  return phone;
}

/** The admin is whoever signed in with the configured admin phone number or the verified admin e-mail; the token claim alone is not trusted. */
// @req AUTH-004, AUTH-007, AUTH-009, GEN-004
export function requireAdmin(req: CallableRequest): string {
  if (isAdminByEmail(req)) return requireUid(req);
  const phone = requirePhone(req);
  if (resolveSession(phone, adminPhone(), null).role !== 'admin') throw new HttpsError('permission-denied', 'admin-only');
  return req.auth!.uid;
}

/** The vendor's status is read from Firestore every time, so a deactivation takes effect at once (SEC-002, AUTH-008). */
// @req SEC-002, AUTH-007
export async function requireActiveVendor(req: CallableRequest): Promise<{ uid: string; vendor: VendorRecord }> {
  const uid = requirePhone(req) && req.auth!.uid;
  const snap = await db().doc(`vendors/${uid}`).get();
  if (!snap.exists) throw new HttpsError('permission-denied', 'not-a-vendor');
  const vendor = vendorFromDoc(snap.data()!);
  if (vendor.status !== 'active') throw new HttpsError('permission-denied', 'vendor-not-active', { status: vendor.status });
  return { uid, vendor };
}

// @req AUTH-007
export function invalid(code: string, details?: unknown): HttpsError {
  return new HttpsError('invalid-argument', code, details);
}
