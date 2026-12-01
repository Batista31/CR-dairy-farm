// Implements: DATA-001, DATA-002, DATA-003, DATA-004, DATA-005, DATA-006, DATA-007, DATA-008, DATA-009
// Plain data shapes used by the pure domain logic. Times are epoch milliseconds; the Firestore wiring converts them
// to and from Timestamps (src/store/mappers.ts). Dart twins: code/app/lib/data/models.dart.
import type { Slot } from './time.ts';

export type Role = 'admin' | 'vendor';
export type VendorStatus = 'pending' | 'active' | 'rejected' | 'deactivated';
export type Language = 'en' | 'te';
export type Flag = 'edited' | 'admin_entered' | 'gps_unavailable' | 'time_mismatch' | 'late_sync' | 'sync_conflict';
export type EntryStatus = 'active' | 'voided';

export interface Gps {
  lat: number;
  lng: number;
  accuracy: number;
}

/** users/{uid} (DATA-001) */
export interface UserRecord {
  role: Role;
  phone: string;
  language: Language;
  fcmTokens: string[];
  createdAtMs: number;
}

export interface StatusChange {
  status: VendorStatus;
  reason: string | null;
  atMs: number;
}

/** vendors/{uid} (DATA-002) */
export interface VendorRecord {
  name: string;
  shopName: string;
  address: string;
  area: string;
  phone: string;
  status: VendorStatus;
  statusReason: string | null;
  statusHistory: StatusChange[];
  consentAtMs: number;
  createdAtMs: number;
  approvedAtMs: number | null;
}

/** entries/{vendorId_yyyyMMdd_slot} (DATA-003) */
export interface EntryRecord {
  vendorId: string;
  date: string;
  month: string;
  slot: Slot;
  liters: number;
  photoPath: string | null;
  capturedAtMs: number;
  receivedAtMs: number;
  gps: Gps | null;
  enteredBy: Role;
  note: string | null;
  status: EntryStatus;
  voidReason: string | null;
  voidedAtMs: number | null;
  flags: Flag[];
  editFlagOpen: boolean;
  editReviewedAtMs: number | null;
  lastEditedAtMs: number | null;
  revision: number;
  clientRequestId: string | null;
}

/** What a revision remembers about an entry before/after a change. */
export interface EntrySnapshot {
  liters: number;
  photoPath: string | null;
  status: EntryStatus;
  gps: Gps | null;
}

/** entries/{id}/revisions/{n} (DATA-004) */
export interface RevisionRecord {
  n: number;
  action: 'create' | 'edit' | 'void';
  before: EntrySnapshot | null;
  after: EntrySnapshot;
  byRole: Role;
  byUid: string;
  reason: string | null;
  photoPath: string | null;
  atMs: number;
}

/** rates/{vendorId}/history/{id} (DATA-006) */
export interface RateRecord {
  id: string;
  ratePerLiter: number;
  effectiveFrom: string;
  effectiveTo: string | null;
  setAtMs: number;
}

/** settings/app (DATA-007) */
export interface SettingsRecord {
  morningReminder: string;
  eveningReminder: string;
  missedCutoff: string;
  remindersEnabled: boolean;
}

export const DEFAULT_SETTINGS: SettingsRecord = {
  morningReminder: '09:00',
  eveningReminder: '20:00',
  missedCutoff: '23:59',
  remindersEnabled: true,
};

/** monthlyTotals/{vendorId_month} (DATA-005) */
export interface MonthlyTotals {
  vendorId: string;
  month: string;
  liters: number;
  entryCount: number;
  daysLogged: number;
  lastEntryAtMs: number | null;
  openFlags: number;
  amount: number | null;
  pricedEntries: number;
  unpricedEntries: number;
}

/** dailyTotals/{vendorId_date} (DATA-005) */
export interface DailyTotals {
  vendorId: string;
  date: string;
  month: string;
  liters: number;
  entryCount: number;
  lastEntryAtMs: number | null;
  openFlags: number;
}

/** alerts/{id} (DATA-008) */
export type AlertType = 'new_signup' | 'vendor_edit' | 'missed_digest' | 'sync_conflict';
