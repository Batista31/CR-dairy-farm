// Verifies: DATA-011, DATA-012
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { RETENTION, backupBucket, backupLifecycle, backupPrefix } from '../src/domain/retention.ts';

const root = fileURLToPath(new URL('../../', import.meta.url));
const read = (...p: string[]) => readFileSync(join(root, ...p), 'utf8');
function sources(dir: string): string[] {
  return readdirSync(dir).flatMap((f) => {
    const p = join(dir, f);
    return statSync(p).isDirectory() ? sources(p) : p.endsWith('.ts') ? [p] : [];
  });
}

// @verifies DATA-011
test('each night\'s export goes to its own dated folder in the backup bucket', () => {
  assert.equal(backupBucket('crdairy'), 'crdairy-firestore-backups');
  assert.equal(backupBucket('crdairy', 'my-bucket'), 'my-bucket');
  assert.equal(backupBucket('crdairy', ''), 'crdairy-firestore-backups');
  assert.equal(backupPrefix('b', Date.parse('2026-12-02T20:00:00Z')), 'gs://b/firestore/2026-12-03', 'the date is the IST date');
  assert.equal(backupPrefix('b', Date.parse('2026-12-02T04:00:00Z')), 'gs://b/firestore/2026-12-02');
});

// @verifies DATA-011
test('the backup bucket deletes exports after 30 days and nothing else; the file in the repo matches the code', () => {
  assert.equal(RETENTION.backupDays, 30);
  const file = JSON.parse(read('firebase', 'backup-lifecycle.json'));
  assert.deepEqual(file, backupLifecycle());
  assert.equal(file.rule.length, 1);
  assert.deepEqual(file.rule[0].condition.matchesPrefix, ['firestore/']);
});

// @verifies DATA-012
test('records and photos are kept indefinitely: no code deletes entries, photos, revisions, totals or the audit log', () => {
  assert.equal(RETENTION.records, 'indefinitely');
  for (const file of sources(join(root, 'functions', 'src'))) {
    const code = readFileSync(file, 'utf8').split('\n').filter((l) => !l.trim().startsWith('//') && !l.trim().startsWith('*') && !l.trim().startsWith('/*')).join('\n');
    assert.doesNotMatch(code, /\.delete\(|deleteFiles\(|\.recursiveDelete\(|deleteDoc\(/, `${file} deletes data`);
  }
});

// @verifies DATA-012
test('no automatic expiry is configured for stored data: no TTL field, no photo lifecycle, photos can never be deleted by rules', () => {
  assert.deepEqual(JSON.parse(read('firebase', 'firestore.indexes.json')).fieldOverrides, []);
  const storageRules = read('firebase', 'storage.rules');
  assert.match(storageRules, /allow update, delete: if false;/);
  assert.doesNotMatch(read('firebase', 'firebase.json'), /lifecycle|ttl/i);
});
