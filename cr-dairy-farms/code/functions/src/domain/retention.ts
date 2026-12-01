// Implements: DATA-011, DATA-012
// What is kept and for how long. Nothing the farm records is ever deleted automatically in this release (DATA-012); only the
// daily database backups expire, after 30 days (DATA-011).
import { businessDate } from './time.ts';

export const RETENTION = {
  /** Deliveries, their photos, revisions, totals, vendors, rates, alerts and the audit log: kept indefinitely (DATA-012). */
  records: 'indefinitely',
  /** Daily Firestore exports are kept for 30 days and then removed by a bucket lifecycle rule (DATA-011). */
  backupDays: 30,
} as const;

/** The bucket for backups: BACKUP_BUCKET if set, otherwise `<project>-firestore-backups`. */
// @req DATA-011
export function backupBucket(project: string, override?: string): string {
  return override && override !== '' ? override : `${project}-firestore-backups`;
}

/** Where today's export goes: gs://<bucket>/firestore/<yyyy-MM-dd> (the lifecycle rule applies to the `firestore/` prefix). */
// @req DATA-011
export function backupPrefix(bucket: string, nowMs: number): string {
  return `gs://${bucket}/firestore/${businessDate(nowMs)}`;
}

/** The lifecycle rule applied to the backup bucket (see code/firebase/backup-lifecycle.json). */
// @req DATA-011, DATA-012
export function backupLifecycle(): { rule: { action: { type: 'Delete' }; condition: { age: number; matchesPrefix: string[] } }[] } {
  return { rule: [{ action: { type: 'Delete' }, condition: { age: RETENTION.backupDays, matchesPrefix: ['firestore/'] } }] };
}
