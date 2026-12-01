// Implements: GEN-003
// One place that creates the Firebase Admin services every Cloud Function uses.
import { getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { getStorage } from 'firebase-admin/storage';
import { setGlobalOptions } from 'firebase-functions/v2';

/** All functions run in Mumbai, close to the farm and its vendors. */
export const REGION = 'asia-south1';

// @req GEN-003
export function ensureApp(): void {
  if (getApps().length === 0) initializeApp();
}

ensureApp();
setGlobalOptions({ region: REGION, maxInstances: 10 });

// @req GEN-003
export const db = () => getFirestore();
// @req GEN-003
export const auth = () => getAuth();
// @req GEN-003
export const messaging = () => getMessaging();
// @req GEN-003, PHO-006
export function bucket() {
  let name: string | undefined = process.env.STORAGE_BUCKET;
  try {
    name ??= (JSON.parse(process.env.FIREBASE_CONFIG ?? '{}') as { storageBucket?: string }).storageBucket;
  } catch {
    // fall through to the default below
  }
  name ??= `${process.env.GCLOUD_PROJECT ?? 'demo-crdairy'}.appspot.com`;
  return getStorage().bucket(name);
}
