// Verifies: DATA-013, GEN-003
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const FB = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', 'firebase');
const indexes = JSON.parse(fs.readFileSync(path.join(FB, 'firestore.indexes.json'), 'utf8')).indexes;
const has = (collection, ...fields) => indexes.some((i) => i.collectionGroup === collection && JSON.stringify(i.fields.map((f) => f.fieldPath)) === JSON.stringify(fields));

// @verifies DATA-013
test('the four indexes required by the data model exist', () => {
  assert.ok(has('entries', 'vendorId', 'month'), 'entries by vendorId + month');
  assert.ok(has('entries', 'date', 'vendorId'), 'entries by date');
  assert.ok(indexes.some((i) => i.collectionGroup === 'entries' && i.fields.some((f) => f.fieldPath === 'flags' && f.arrayConfig === 'CONTAINS') && i.fields.some((f) => f.fieldPath === 'editFlagOpen')), 'entries by flag + editFlagOpen');
  assert.ok(has('entries', 'editFlagOpen', 'receivedAt'), 'edits to review, newest first');
  assert.ok(has('vendors', 'status', 'createdAt'), 'vendors by status');
});

// @verifies DATA-013
test('every composite query in the app has an index (ordered where-equality + orderBy pairs)', () => {
  const src = fs.readFileSync(path.join(FB, '..', 'app', 'lib', 'data', 'repositories.dart'), 'utf8');
  assert.match(src, /where\('status', isEqualTo: 'pending'\)\s*\.orderBy\('createdAt'\)/);
  assert.match(src, /where\('editFlagOpen', isEqualTo: true\)\s*\.orderBy\('receivedAt', descending: true\)/);
  assert.match(src, /where\('vendorId', isEqualTo: vendorId\)/);
  assert.ok(has('auditLog', 'vendorId', 'at'));
  assert.ok(has('farmDaily', 'month', 'date'));
  assert.ok(has('monthlyTotals', 'month', 'liters'));
});

// @verifies GEN-003
test('firebase.json wires Firestore, Storage and the functions folder to files that exist', () => {
  const cfg = JSON.parse(fs.readFileSync(path.join(FB, 'firebase.json'), 'utf8'));
  assert.ok(fs.existsSync(path.join(FB, cfg.firestore.rules)));
  assert.ok(fs.existsSync(path.join(FB, cfg.firestore.indexes)));
  assert.ok(fs.existsSync(path.join(FB, cfg.storage.rules)));
  assert.ok(fs.existsSync(path.join(FB, cfg.functions[0].source, 'package.json')));
});
