// Implements: NTF-001, NTF-003, NTF-008, NTF-009, NTF-010, I18N-003, DATA-008
// Delivers push notifications in the recipient's language and keeps the admin's in-app alert list.
import { FieldValue } from 'firebase-admin/firestore';
import * as logger from 'firebase-functions/logger';
import { db, messaging } from './firebase.ts';
import { renderMessage, type MessageKind, type Params } from './domain/messages.ts';
import type { AlertType, Language } from './domain/types.ts';

/** Tapping a notification opens this screen (NTF-009); the app maps the `route` to a screen. */
export interface Delivery {
  kind: MessageKind;
  /** Values for the message text; a function lets the text be built in the recipient's language (dates, slot names). */
  params?: Params | ((lang: Language) => Params);
  route: string;
  data?: Record<string, string>;
}

const INVALID_TOKEN_CODES = new Set(['messaging/registration-token-not-registered', 'messaging/invalid-registration-token']);

// @req NTF-001, NTF-010, I18N-003, NTF-009
export async function pushToUser(uid: string, delivery: Delivery): Promise<void> {
  try {
    const snap = await db().doc(`users/${uid}`).get();
    if (!snap.exists) return;
    const lang: Language = snap.data()?.language === 'te' ? 'te' : 'en';
    const tokens: string[] = snap.data()?.fcmTokens ?? [];
    if (tokens.length === 0) return;
    const params = typeof delivery.params === 'function' ? delivery.params(lang) : (delivery.params ?? {});
    const { title, body } = renderMessage(delivery.kind, lang, params);
    const result = await messaging().sendEachForMulticast({
      tokens,
      notification: { title, body },
      data: { kind: delivery.kind, route: delivery.route, ...(delivery.data ?? {}) },
      android: { priority: 'high' },
      apns: { payload: { aps: { sound: 'default' } } },
    });
    const dead = tokens.filter((_, i) => {
      const code = result.responses[i]?.error?.code;
      return code !== undefined && INVALID_TOKEN_CODES.has(code);
    });
    if (dead.length) await db().doc(`users/${uid}`).update({ fcmTokens: FieldValue.arrayRemove(...dead) });
  } catch (error) {
    // A failed notification must never fail the action that caused it.
    logger.warn('push failed', { uid, kind: delivery.kind, error: String(error) });
  }
}

// @req NTF-003, NTF-008
export async function adminUid(): Promise<string | null> {
  const q = await db().collection('users').where('role', '==', 'admin').limit(1).get();
  return q.empty ? null : q.docs[0].id;
}

export interface AdminAlert extends Delivery {
  type: AlertType;
  vendorId?: string;
  entryId?: string;
  /** Raw values stored on the alert so the app can show it in the admin's language. */
  payload?: Record<string, string | number>;
}

/** Saves the alert in the admin's alert center (so nothing is lost if push is off) and pushes it (NTF-008, DATA-008). */
// @req NTF-003, NTF-008, DATA-008
export async function alertAdmin(alert: AdminAlert): Promise<void> {
  try {
    await db().collection('alerts').add({
      type: alert.type,
      vendorId: alert.vendorId ?? null,
      entryId: alert.entryId ?? null,
      payload: alert.payload ?? {},
      read: false,
      createdAt: FieldValue.serverTimestamp(),
    });
    const uid = await adminUid();
    if (uid) await pushToUser(uid, alert);
  } catch (error) {
    logger.warn('admin alert failed', { type: alert.type, error: String(error) });
  }
}
