// Implements: GEN-003
// Entry point: every Cloud Function is exported from here (added block by block, see BUILD-CHECKLIST.md).
import './firebase.ts';

export { bootstrapSession, registerVendor } from './handlers/auth.ts';
export { editVendorProfile, reviewVendor } from './handlers/vendors.ts';
export { createEntry } from './handlers/entries.ts';
export { nightlyRecompute, onEntryWritten, recomputeTotals } from './handlers/totalsJobs.ts';
export { adminCreateEntry, editEntry, markEditReviewed, voidEntry } from './handlers/changes.ts';
export { runSchedulerNow, scheduledReminders, updateSettings } from './handlers/settings.ts';
export { endRate, setRate } from './handlers/rates.ts';
export { generateReport } from './handlers/reports.ts';
export { dailyBackup } from './handlers/backup.ts';
