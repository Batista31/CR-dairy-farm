// Verifies: GEN-003, DATA-011
// Loading the functions entry point catches broken imports (for example a CommonJS package imported the wrong way) in seconds,
// without starting the emulators.
import { test } from 'node:test';
import assert from 'node:assert/strict';

const EXPECTED = [
  'adminCreateEntry', 'bootstrapSession', 'createEntry', 'dailyBackup', 'editEntry', 'editVendorProfile', 'endRate', 'generateReport',
  'markEditReviewed', 'nightlyRecompute', 'onEntryWritten', 'recomputeTotals', 'registerVendor', 'reviewVendor', 'runSchedulerNow',
  'scheduledReminders', 'setRate', 'updateSettings', 'voidEntry',
];

// @verifies GEN-003, DATA-011
test('every Cloud Function can be loaded and is exported by the entry point', async () => {
  const index = await import('../src/index.ts');
  assert.deepEqual(Object.keys(index).sort(), [...EXPECTED].sort());
  for (const name of EXPECTED) assert.equal(typeof (index as Record<string, unknown>)[name], 'function', name);
});
