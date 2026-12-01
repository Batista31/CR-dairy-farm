// Verifies: PRC-006
// Guard: this release has no payments, dues, invoices or billing anywhere (PRC-006). Pricing is a display figure only.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const CODE = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const FORBIDDEN = /payment|invoice|\bdues?\b|billing|\bpaid\b|outstanding|receipt/i;
const read = (...p) => fs.readFileSync(path.join(CODE, ...p), 'utf8');

function files(dir, ext) {
  const out = [];
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) { if (!['node_modules', 'lib', 'build', '.dart_tool'].includes(e.name) || dir.includes('app')) out.push(...files(p, ext)); }
    else if (ext.some((x) => e.name.endsWith(x))) out.push(p);
  }
  return out;
}

// @verifies PRC-006
test('no payment, invoice or dues data exists in the database rules, indexes or collections', () => {
  const rules = read('firebase', 'firestore.rules').split('\n').filter((l) => !l.trim().startsWith('//')).join('\n');
  assert.doesNotMatch(rules, FORBIDDEN);
  assert.doesNotMatch(read('firebase', 'firestore.indexes.json'), FORBIDDEN);
  const paths = read('app', 'lib', 'data', 'repositories.dart').match(/class Paths \{[\s\S]*?\n\}/)[0];
  assert.doesNotMatch(paths, FORBIDDEN);
});

// @verifies PRC-006
test('no Cloud Function for payments, invoices or dues is exported', () => {
  const exported = [...read('functions', 'src', 'index.ts').matchAll(/export \{([^}]*)\}/g)].flatMap((m) => m[1].split(',').map((s) => s.trim()));
  assert.ok(exported.length > 10);
  for (const name of exported) assert.doesNotMatch(name, FORBIDDEN, name);
});

// @verifies PRC-006
test('no screen, text or translation about payments exists in the app', () => {
  for (const f of files(path.join(CODE, 'app', 'lib', 'screens'), ['.dart'])) assert.doesNotMatch(path.basename(f), FORBIDDEN, f);
  for (const lang of ['en', 'te']) {
    for (const part of fs.readdirSync(path.join(CODE, 'app', 'assets', 'l10n', lang))) {
      const keys = Object.keys(JSON.parse(fs.readFileSync(path.join(CODE, 'app', 'assets', 'l10n', lang, part), 'utf8')));
      for (const k of keys) assert.doesNotMatch(k, FORBIDDEN, `${lang}/${part}: ${k}`);
    }
  }
});

// @verifies PRC-006
test('the rate is only a price per liter: the history has no paid or balance field', () => {
  const rates = read('functions', 'src', 'domain', 'rates.ts');
  assert.doesNotMatch(rates.split('\n').filter((l) => !l.trim().startsWith('//') && !l.trim().startsWith('*') && !l.trim().startsWith('/*')).join('\n'), FORBIDDEN);
  assert.match(read('functions', 'src', 'domain', 'types.ts'), /interface RateRecord \{\s*id: string;\s*ratePerLiter: number;\s*effectiveFrom: string;\s*effectiveTo: string \| null;\s*setAtMs: number;\s*\}/);
});
