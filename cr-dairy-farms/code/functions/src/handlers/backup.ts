// Implements: DATA-011, DATA-012
import firestore from '@google-cloud/firestore'; // a CommonJS package: its parts are read from the default export
import * as logger from 'firebase-functions/logger';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { backupBucket, backupPrefix } from '../domain/retention.ts';

/**
 * Every night at 02:30 IST the whole Firestore database is exported to the backup bucket. Exports older than 30 days are removed by
 * the bucket's lifecycle rule (code/firebase/backup-lifecycle.json); nothing else is ever deleted (DATA-011, DATA-012).
 * The function's service account needs the "Cloud Datastore Import Export Admin" role and write access to the bucket.
 */
// @req DATA-011, DATA-012
export const dailyBackup = onSchedule({ schedule: '30 2 * * *', timeZone: 'Asia/Kolkata' }, async () => {
  const project = process.env.GCLOUD_PROJECT;
  if (!project) throw new Error('GCLOUD_PROJECT is not set');
  const client = new firestore.v1.FirestoreAdminClient();
  const [operation] = await client.exportDocuments({
    name: client.databasePath(project, '(default)'),
    outputUriPrefix: backupPrefix(backupBucket(project, process.env.BACKUP_BUCKET), Date.now()),
    collectionIds: [],
  });
  logger.info('Firestore backup started', { operation: operation.name });
});
