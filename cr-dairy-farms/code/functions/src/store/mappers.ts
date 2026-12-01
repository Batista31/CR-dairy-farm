// Implements: DATA-001, DATA-002, DATA-003, DATA-004, DATA-006, DATA-007
// Converts between the plain domain records (epoch milliseconds) and Firestore documents (Timestamps).
import { Timestamp, type DocumentData } from 'firebase-admin/firestore';
import type { EntryRecord, EntrySnapshot, Gps, RateRecord, RevisionRecord, SettingsRecord, UserRecord, VendorRecord } from '../domain/types.ts';
import { DEFAULT_SETTINGS } from '../domain/types.ts';

// @req DATA-001
export const ts = (ms: number): Timestamp => Timestamp.fromMillis(ms);

// @req DATA-001
export const ms = (v: unknown): number | null => (v instanceof Timestamp ? v.toMillis() : typeof v === 'number' ? v : null);

// @req DATA-001
export function userToDoc(u: UserRecord): DocumentData {
  return { role: u.role, phone: u.phone, language: u.language, fcmTokens: u.fcmTokens, createdAt: ts(u.createdAtMs) };
}

// @req DATA-002
export function vendorToDoc(v: VendorRecord): DocumentData {
  return {
    name: v.name, shopName: v.shopName, address: v.address, area: v.area, phone: v.phone,
    status: v.status, statusReason: v.statusReason,
    statusHistory: v.statusHistory.map((h) => ({ status: h.status, reason: h.reason, at: ts(h.atMs) })),
    consentAt: ts(v.consentAtMs), createdAt: ts(v.createdAtMs), approvedAt: v.approvedAtMs === null ? null : ts(v.approvedAtMs),
  };
}

// @req DATA-002
export function vendorFromDoc(d: DocumentData): VendorRecord {
  return {
    name: d.name ?? '', shopName: d.shopName ?? '', address: d.address ?? '', area: d.area ?? '', phone: d.phone ?? '',
    status: d.status ?? 'pending', statusReason: d.statusReason ?? null,
    statusHistory: ((d.statusHistory as DocumentData[] | undefined) ?? []).map((h) => ({ status: h.status, reason: h.reason ?? null, atMs: ms(h.at) ?? 0 })),
    consentAtMs: ms(d.consentAt) ?? 0, createdAtMs: ms(d.createdAt) ?? 0, approvedAtMs: ms(d.approvedAt),
  };
}

// @req DATA-003
export function entryToDoc(e: EntryRecord): DocumentData {
  return {
    vendorId: e.vendorId, date: e.date, month: e.month, slot: e.slot, liters: e.liters, photoPath: e.photoPath,
    capturedAt: ts(e.capturedAtMs), receivedAt: ts(e.receivedAtMs), gps: e.gps, enteredBy: e.enteredBy, note: e.note,
    status: e.status, voidReason: e.voidReason, voidedAt: e.voidedAtMs === null ? null : ts(e.voidedAtMs),
    flags: e.flags, editFlagOpen: e.editFlagOpen,
    editReviewedAt: e.editReviewedAtMs === null ? null : ts(e.editReviewedAtMs),
    lastEditedAt: e.lastEditedAtMs === null ? null : ts(e.lastEditedAtMs),
    revision: e.revision, clientRequestId: e.clientRequestId,
  };
}

// @req DATA-003
export function entryFromDoc(d: DocumentData): EntryRecord {
  return {
    vendorId: d.vendorId, date: d.date, month: d.month, slot: d.slot, liters: d.liters, photoPath: d.photoPath ?? null,
    capturedAtMs: ms(d.capturedAt) ?? 0, receivedAtMs: ms(d.receivedAt) ?? 0, gps: (d.gps as Gps | null) ?? null,
    enteredBy: d.enteredBy ?? 'vendor', note: d.note ?? null, status: d.status ?? 'active', voidReason: d.voidReason ?? null,
    voidedAtMs: ms(d.voidedAt), flags: d.flags ?? [], editFlagOpen: d.editFlagOpen === true,
    editReviewedAtMs: ms(d.editReviewedAt), lastEditedAtMs: ms(d.lastEditedAt),
    revision: d.revision ?? 1, clientRequestId: d.clientRequestId ?? null,
  };
}

// @req DATA-004
function snapshotToDoc(s: EntrySnapshot | null): DocumentData | null {
  return s === null ? null : { liters: s.liters, photoPath: s.photoPath, status: s.status, gps: s.gps };
}

// @req DATA-004
export function revisionToDoc(r: RevisionRecord): DocumentData {
  return { n: r.n, action: r.action, before: snapshotToDoc(r.before), after: snapshotToDoc(r.after), byRole: r.byRole, byUid: r.byUid, reason: r.reason, photoPath: r.photoPath, at: ts(r.atMs) };
}

// @req DATA-006
export function rateFromDoc(id: string, d: DocumentData): RateRecord {
  return { id, ratePerLiter: d.ratePerLiter, effectiveFrom: d.effectiveFrom, effectiveTo: d.effectiveTo ?? null, setAtMs: ms(d.setAt) ?? 0 };
}

// @req DATA-007
export function settingsFromDoc(d: DocumentData | undefined): SettingsRecord {
  return {
    morningReminder: d?.morningReminder ?? DEFAULT_SETTINGS.morningReminder,
    eveningReminder: d?.eveningReminder ?? DEFAULT_SETTINGS.eveningReminder,
    missedCutoff: d?.missedCutoff ?? DEFAULT_SETTINGS.missedCutoff,
    remindersEnabled: d?.remindersEnabled ?? DEFAULT_SETTINGS.remindersEnabled,
  };
}
