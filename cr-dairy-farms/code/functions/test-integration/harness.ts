// Verifies: AUTH-007, SEC-002, NFR-009
// Helpers for tests that call the REAL Cloud Functions running in the Firebase emulators (Auth, Firestore, Storage, Functions).
// Run with: cd code/firebase && ADMIN_PHONE=+919000000001 npx firebase emulators:exec --only auth,functions,firestore,storage --project demo-crdairy "npm --prefix ../functions run test:integration"
import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';

export const PROJECT = 'demo-crdairy';
export const REGION = 'asia-south1';
export const ADMIN_PHONE = '+919000000001';
export const ADMIN_EMAIL = 'admin@crdairy.test';

if (getApps().length === 0) initializeApp({ projectId: PROJECT, storageBucket: `${PROJECT}.appspot.com` });
export const adminAuth = getAuth();
export const adminDb = getFirestore();

const FUNCTIONS_HOST = process.env.FUNCTIONS_EMULATOR_HOST ?? '127.0.0.1:5001';
const AUTH_HOST = process.env.FIREBASE_AUTH_EMULATOR_HOST ?? '127.0.0.1:9099';

export interface Caller {
  uid: string;
  phone: string;
  token: string;
}

/** Creates (or reuses) a phone-number user in the Auth emulator and returns a signed-in ID token for them. */
export async function signIn(uid: string, phone: string): Promise<Caller> {
  try {
    await adminAuth.createUser({ uid, phoneNumber: phone });
  } catch {
    // already exists
  }
  const custom = await adminAuth.createCustomToken(uid);
  const res = await fetch(`http://${AUTH_HOST}/identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=fake`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ token: custom, returnSecureToken: true }),
  });
  const body = (await res.json()) as { idToken?: string };
  if (!body.idToken) throw new Error(`could not sign in ${uid}: ${JSON.stringify(body)}`);
  return { uid, phone, token: body.idToken };
}

/** Signs in with an e-mail address and password, like the app's admin e-mail form; the token says provider "password" (AUTH-009). */
export async function signInWithEmail(uid: string, email: string, password: string, verified: boolean): Promise<Caller> {
  try {
    await adminAuth.createUser({ uid, email, password, emailVerified: verified });
  } catch {
    // already exists
  }
  const res = await fetch(`http://${AUTH_HOST}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ email, password, returnSecureToken: true }),
  });
  const body = (await res.json()) as { idToken?: string };
  if (!body.idToken) throw new Error(`could not sign in ${email}: ${JSON.stringify(body)}`);
  return { uid, phone: '', token: body.idToken };
}

export type CallResult = { ok: true; result: any } | { ok: false; status: string; message: string; details?: any };

/** Calls a callable function exactly as the Flutter app does (HTTP callable protocol). */
export async function call(fn: string, data: unknown, caller?: Caller): Promise<CallResult> {
  const res = await fetch(`http://${FUNCTIONS_HOST}/${PROJECT}/${REGION}/${fn}`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', ...(caller ? { authorization: `Bearer ${caller.token}` } : {}) },
    body: JSON.stringify({ data }),
  });
  const body = (await res.json()) as { result?: unknown; error?: { status: string; message: string; details?: unknown } };
  if (body.error) return { ok: false, status: body.error.status, message: body.error.message, details: body.error.details };
  return { ok: true, result: body.result };
}

/** Wipes Firestore and Auth between tests. */
export async function resetEmulators(): Promise<void> {
  await fetch(`http://${process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080'}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: 'DELETE' });
  await fetch(`http://${AUTH_HOST}/emulator/v1/projects/${PROJECT}/accounts`, { method: 'DELETE' });
  await getStorage().bucket(`${PROJECT}.appspot.com`).deleteFiles({ prefix: 'photos/', force: true });
}

export const VALID_SIGNUP = { name: 'Ravi Kumar', shopName: 'Ravi Milk Centre', address: '12 Main Road, Hyderabad', area: 'Kukatpally', language: 'en', consent: true };

/** Signs in the admin (the configured phone number) and runs the session bootstrap, as the app does. */
export async function adminCaller(): Promise<Caller> {
  const admin = await signIn('adminUid', ADMIN_PHONE);
  await call('bootstrapSession', {}, admin);
  return admin;
}

/** Signs a vendor up through the real registerVendor function; optionally forces a status afterwards. */
export async function newVendor(uid: string, phone: string, status?: string): Promise<Caller> {
  const v = await signIn(uid, phone);
  const r = await call('registerVendor', { ...VALID_SIGNUP, name: `Vendor ${uid}` }, v);
  if (!r.ok) throw new Error(`registerVendor failed: ${JSON.stringify(r)}`);
  if (status && status !== 'pending') {
    await adminDb.doc(`vendors/${uid}`).update({ status, approvedAt: status === 'active' ? new Date() : null });
    await adminAuth.setCustomUserClaims(uid, { role: 'vendor', status });
  }
  return v;
}

/** Puts a small JPEG in the Storage emulator, like the phone does before calling createEntry. */
export async function uploadPhoto(path: string): Promise<void> {
  await getStorage().bucket(`${PROJECT}.appspot.com`).file(path).save(Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0, 0, 0, 0]), { contentType: 'image/jpeg' });
}

export const photoPath = (vendorId: string, date: string, slot: string, revision = 1) =>
  `photos/${vendorId}/${date.slice(0, 4)}/${date.slice(5, 7)}/${vendorId}_${date.replaceAll('-', '')}_${slot}_r${revision}.jpg`;

/** Today in IST, as the server computes it. */
export const todayIst = () => new Date(Date.now() + 330 * 60_000).toISOString().slice(0, 10);
