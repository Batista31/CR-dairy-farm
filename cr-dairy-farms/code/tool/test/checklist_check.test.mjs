// Verifies: TRC-007
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { checkChecklist } from '../checklist_check.mjs';

const REAL = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', '..');

// @verifies TRC-007
test('the real checklist plans every spec requirement and names no unknown ID', () => {
  assert.deepEqual(checkChecklist(REAL), []);
});

// @verifies TRC-007
test('a requirement missing from the checklist, or an unknown ID in it, is reported', () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'chk-'));
  fs.mkdirSync(path.join(root, 'spec', 'requirements'), { recursive: true });
  fs.writeFileSync(path.join(root, 'spec', 'requirements', 'AAA-demo.md'), '### AAA-001 · One\n- **Priority:** Must\n\n### AAA-002 · Two\n- **Priority:** Must\n');
  fs.writeFileSync(path.join(root, 'BUILD-CHECKLIST.md'), '- [ ] **B0.1** · Thing — AAA-001, AAA-009\n');
  const errors = checkChecklist(root);
  assert.deepEqual(errors.sort(), ['checklist names unknown requirement AAA-009', 'requirement AAA-002 is not planned in BUILD-CHECKLIST.md']);
});
