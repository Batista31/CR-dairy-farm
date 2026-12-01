// Verifies: SEC-001, SEC-002, SEC-004, SEC-005, SEC-006, AUTH-004, AUTH-007, VDB-005, PHO-005, PHO-006
// Runs against the Firebase emulators:  npx firebase emulators:exec --only firestore,storage --project demo-crdairy "npm test"
import { after, before, beforeEach, test } from 'node:test';
import { readFileSync } from 'node:fs';
import { assertFails, assertSucceeds, initializeTestEnvironment, type RulesTestEnvironment } from '@firebase/rules-unit-testing';

const PROJECT = 'demo-crdairy';
let env: RulesTestEnvironment;

const admin = () => env.authenticatedContext('adminUid', { role: 'admin' });
const vendor = (uid: string, status = 'active') => env.authenticatedContext(uid, { role: 'vendor', status });
const anon = () => env.unauthenticatedContext();
const JPEG = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0, 0, 0, 0]);
const PHOTO_A = 'photos/vA/2026/12/vA_20261210_morning_r1.jpg';
const PHOTO_B = 'photos/vB/2026/12/vB_20261210_morning_r1.jpg';

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT,
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
    storage: { rules: readFileSync(new URL('../storage.rules', import.meta.url), 'utf8') },
  });
});

after(async () => {
  await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await db.doc('users/vA').set({ role: 'vendor', phone: '+911111111111', language: 'en', fcmTokens: [] });
    await db.doc('vendors/vA').set({ name: 'A', status: 'active' });
    await db.doc('vendors/vB').set({ name: 'B', status: 'active' });
    await db.doc('entries/vA_20261210_morning').set({ vendorId: 'vA', liters: 10, flags: ['edited'], editFlagOpen: true, revision: 1 });
    await db.doc('entries/vB_20261210_morning').set({ vendorId: 'vB', liters: 20, flags: [], editFlagOpen: false, revision: 1 });
    await db.doc('entries/vA_20261210_morning/revisions/1').set({ n: 1, action: 'create' });
    await db.doc('dailyTotals/vA_20261210').set({ vendorId: 'vA', liters: 10 });
    await db.doc('dailyTotals/vB_20261210').set({ vendorId: 'vB', liters: 20 });
    await db.doc('monthlyTotals/vA_2026-12').set({ vendorId: 'vA', liters: 10 });
    await db.doc('monthlyTotals/vB_2026-12').set({ vendorId: 'vB', liters: 20 });
    await db.doc('farmDaily/2026-12-10').set({ liters: 30 });
    await db.doc('farmMonthly/2026-12').set({ liters: 30 });
    await db.doc('rates/vA/history/r1').set({ ratePerLiter: 50 });
    await db.doc('rates/vB/history/r1').set({ ratePerLiter: 55 });
    await db.doc('settings/app').set({ morningReminder: '09:00' });
    await db.doc('alerts/a1').set({ type: 'new_signup', read: false });
    await db.doc('auditLog/l1').set({ action: 'approve' });
    await db.doc('schedulerMarkers/2026-12-10_morning_reminder').set({ sent: true });
    await ctx.storage().ref(PHOTO_A).put(JPEG, { contentType: 'image/jpeg' });
    await ctx.storage().ref(PHOTO_B).put(JPEG, { contentType: 'image/jpeg' });
  });
});

// @verifies SEC-001, VDB-005
test('a vendor reads only their own entries, revisions, totals and rates', async () => {
  const db = vendor('vA').firestore();
  await assertSucceeds(db.doc('entries/vA_20261210_morning').get());
  await assertSucceeds(db.collection('entries').where('vendorId', '==', 'vA').get());
  await assertSucceeds(db.doc('entries/vA_20261210_morning/revisions/1').get());
  await assertSucceeds(db.doc('dailyTotals/vA_20261210').get());
  await assertSucceeds(db.doc('monthlyTotals/vA_2026-12').get());
  await assertSucceeds(db.doc('rates/vA/history/r1').get());
  await assertSucceeds(db.doc('vendors/vA').get());
  await assertSucceeds(db.doc('users/vA').get());
});

// @verifies SEC-001, VDB-005
test('vendor A cannot read vendor B\'s data, nor list all entries', async () => {
  const db = vendor('vA').firestore();
  await assertFails(db.doc('entries/vB_20261210_morning').get());
  await assertFails(db.collection('entries').get());
  await assertFails(db.collection('entries').where('vendorId', '==', 'vB').get());
  await assertFails(db.doc('dailyTotals/vB_20261210').get());
  await assertFails(db.doc('monthlyTotals/vB_2026-12').get());
  await assertFails(db.doc('rates/vB/history/r1').get());
  await assertFails(db.doc('vendors/vB').get());
  await assertFails(db.collection('vendors').get());
});

// @verifies SEC-001
test('vendors cannot read farm totals, settings, alerts, audit log or scheduler markers', async () => {
  const db = vendor('vA').firestore();
  for (const path of ['farmDaily/2026-12-10', 'farmMonthly/2026-12', 'settings/app', 'alerts/a1', 'auditLog/l1', 'schedulerMarkers/2026-12-10_morning_reminder']) {
    await assertFails(db.doc(path).get());
  }
});

// @verifies SEC-001
test('the admin can read everything a screen needs, but not the scheduler markers', async () => {
  const db = admin().firestore();
  for (const path of ['entries/vA_20261210_morning', 'entries/vB_20261210_morning', 'entries/vA_20261210_morning/revisions/1', 'vendors/vA', 'users/vA', 'dailyTotals/vB_20261210', 'monthlyTotals/vB_2026-12', 'farmDaily/2026-12-10', 'farmMonthly/2026-12', 'rates/vB/history/r1', 'settings/app', 'alerts/a1', 'auditLog/l1']) {
    await assertSucceeds(db.doc(path).get());
  }
  await assertFails(db.doc('schedulerMarkers/2026-12-10_morning_reminder').get());
});

// @verifies SEC-001
test('signed-out users read nothing', async () => {
  const db = anon().firestore();
  for (const path of ['entries/vA_20261210_morning', 'vendors/vA', 'users/vA', 'settings/app', 'monthlyTotals/vA_2026-12']) {
    await assertFails(db.doc(path).get());
  }
});

// @verifies SEC-002, SEC-004
test('no phone can write entries, even an active vendor or the admin (changes go through Cloud Functions)', async () => {
  for (const ctx of [vendor('vA'), vendor('vA', 'pending'), vendor('vA', 'rejected'), vendor('vA', 'deactivated'), admin()]) {
    const db = ctx.firestore();
    await assertFails(db.doc('entries/vA_20261211_morning').set({ vendorId: 'vA', liters: 5 }));
    await assertFails(db.doc('entries/vA_20261210_morning').update({ liters: 99 }));
    await assertFails(db.doc('entries/vA_20261210_morning').delete());
  }
});

// @verifies SEC-004
test('a vendor cannot clear their own edit flag or change totals, status or revisions', async () => {
  const db = vendor('vA').firestore();
  await assertFails(db.doc('entries/vA_20261210_morning').update({ flags: [], editFlagOpen: false }));
  await assertFails(db.doc('monthlyTotals/vA_2026-12').update({ liters: 0 }));
  await assertFails(db.doc('vendors/vA').update({ status: 'active' }));
  await assertFails(db.doc('entries/vA_20261210_morning/revisions/2').set({ n: 2 }));
  await assertFails(db.doc('rates/vA/history/r2').set({ ratePerLiter: 1 }));
  await assertFails(db.doc('settings/app').update({ morningReminder: '01:00' }));
});

// @verifies AUTH-004, AUTH-007, SEC-004
test('role can never be written from a phone; only language and push tokens can', async () => {
  const db = vendor('vA').firestore();
  await assertFails(db.doc('users/vA').update({ role: 'admin' }));
  await assertFails(db.doc('users/vA').update({ language: 'en', role: 'admin' }));
  await assertFails(db.doc('users/vA').update({ phone: '+919999999999' }));
  await assertFails(db.doc('users/vA').delete());
  await assertFails(db.doc('users/vNew').set({ role: 'admin', language: 'en', fcmTokens: [] }));
  await assertFails(vendor('vB').firestore().doc('users/vA').update({ language: 'te' }));
  await assertSucceeds(db.doc('users/vA').update({ language: 'te' }));
  await assertSucceeds(db.doc('users/vA').update({ fcmTokens: ['token-1'] }));
  await assertFails(db.doc('users/vA').update({ language: 'fr' }));
  await assertFails(admin().firestore().doc('users/vA').update({ role: 'vendor' }));
});

// @verifies AUTH-007
test('a vendor token cannot use admin-only reads or writes directly against Firestore', async () => {
  const db = vendor('vA').firestore();
  await assertFails(db.collection('vendors').where('status', '==', 'pending').get());
  await assertFails(db.collection('alerts').get());
  await assertFails(db.doc('alerts/a1').update({ read: true }));
  await assertFails(db.doc('settings/app').set({ remindersEnabled: false }));
});

// @verifies SEC-005
test('revisions and the audit log can never be changed or deleted by any client', async () => {
  for (const ctx of [vendor('vA'), admin()]) {
    const db = ctx.firestore();
    await assertFails(db.doc('entries/vA_20261210_morning/revisions/1').update({ action: 'edit' }));
    await assertFails(db.doc('entries/vA_20261210_morning/revisions/1').delete());
    await assertFails(db.doc('auditLog/l1').update({ action: 'x' }));
    await assertFails(db.doc('auditLog/l1').delete());
    await assertFails(db.doc('auditLog/new').set({ action: 'x' }));
  }
});

// @verifies SEC-001, SEC-004
test('the admin can mark alerts read and nothing else about them', async () => {
  const db = admin().firestore();
  await assertSucceeds(db.doc('alerts/a1').update({ read: true }));
  await assertFails(db.doc('alerts/a1').update({ type: 'other' }));
  await assertFails(db.doc('alerts/a1').update({ read: 'yes' }));
  await assertFails(db.doc('alerts/a1').delete());
  await assertFails(db.doc('alerts/new').set({ type: 'x', read: false }));
});

// @verifies SEC-006, SEC-001
test('photos can be read only by the owning vendor and the admin; signed-out users get nothing', async () => {
  await assertSucceeds(vendor('vA').storage().ref(PHOTO_A).getMetadata());
  await assertSucceeds(admin().storage().ref(PHOTO_A).getMetadata());
  await assertSucceeds(admin().storage().ref(PHOTO_B).getMetadata());
  await assertFails(vendor('vA').storage().ref(PHOTO_B).getMetadata());
  await assertFails(anon().storage().ref(PHOTO_A).getMetadata());
});

// @verifies SEC-002, PHO-006
test('only an active vendor can upload to their own folder; pending, rejected and deactivated cannot', async () => {
  const path = 'photos/vA/2026/12/vA_20261211_morning_r1.jpg';
  await assertSucceeds(vendor('vA').storage().ref(path).put(JPEG, { contentType: 'image/jpeg' }));
  for (const status of ['pending', 'rejected', 'deactivated']) {
    await assertFails(vendor('vA', status).storage().ref('photos/vA/2026/12/vA_20261212_morning_r1.jpg').put(JPEG, { contentType: 'image/jpeg' }));
  }
  await assertFails(vendor('vA').storage().ref('photos/vB/2026/12/vB_20261211_morning_r1.jpg').put(JPEG, { contentType: 'image/jpeg' }));
  await assertFails(anon().storage().ref(path.replace('1211', '1213')).put(JPEG, { contentType: 'image/jpeg' }));
  await assertSucceeds(admin().storage().ref('photos/vB/2026/12/vB_20261211_evening_r1.jpg').put(JPEG, { contentType: 'image/jpeg' }));
});

// @verifies PHO-005, PHO-006
test('uploads must be JPEG, under 1 MB and named <entry>_r<revision>.jpg', async () => {
  const st = vendor('vA').storage();
  await assertFails(st.ref('photos/vA/2026/12/vA_20261211_morning_r1.jpg').put(JPEG, { contentType: 'image/png' }));
  await assertFails(st.ref('photos/vA/2026/12/vA_20261211_morning_r1.jpg').put(new Uint8Array(1024 * 1024 + 1), { contentType: 'image/jpeg' }));
  await assertFails(st.ref('photos/vA/2026/12/holiday.jpg').put(JPEG, { contentType: 'image/jpeg' }));
  await assertFails(st.ref('photos/vA/2026/12/vA_20261211_night_r1.jpg').put(JPEG, { contentType: 'image/jpeg' }));
  await assertFails(st.ref('other/vA.jpg').put(JPEG, { contentType: 'image/jpeg' }));
  await assertSucceeds(st.ref('photos/vA/2026/12/vA_20261211_extra2_r3.jpg').put(new Uint8Array(500 * 1024), { contentType: 'image/jpeg' }));
});

// @verifies PHO-006
test('a stored photo can never be replaced or deleted, so every revision keeps its evidence', async () => {
  await assertFails(vendor('vA').storage().ref(PHOTO_A).put(JPEG, { contentType: 'image/jpeg' }));
  await assertFails(vendor('vA').storage().ref(PHOTO_A).delete());
  await assertFails(admin().storage().ref(PHOTO_A).put(JPEG, { contentType: 'image/jpeg' }));
  await assertFails(admin().storage().ref(PHOTO_A).delete());
});
