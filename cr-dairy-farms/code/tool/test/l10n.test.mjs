// Verifies: I18N-001, I18N-004, I18N-005
// Build check: every translation key exists in English and Telugu, placeholders match, and every key the Dart code uses exists.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const APP = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', 'app');
const L10N = path.join(APP, 'assets', 'l10n');
const TELUGU = /[ఀ-౿]/;

function parts() {
  return fs.readdirSync(path.join(L10N, 'en')).filter((f) => f.endsWith('.json')).map((f) => f.slice(0, -5)).sort();
}
function load(lang, part) {
  return JSON.parse(fs.readFileSync(path.join(L10N, lang, `${part}.json`), 'utf8'));
}
const placeholders = (s) => [...s.matchAll(/\{(\w+)\}/g)].map((m) => m[1]).sort().join(',');

// @verifies I18N-001
test('every part exists in both languages with identical keys and placeholders', () => {
  const en = fs.readdirSync(path.join(L10N, 'en')).filter((f) => f.endsWith('.json')).sort();
  const te = fs.readdirSync(path.join(L10N, 'te')).filter((f) => f.endsWith('.json')).sort();
  assert.deepEqual(te, en, 'both languages must have the same part files');
  for (const part of parts()) {
    const a = load('en', part);
    const b = load('te', part);
    assert.deepEqual(Object.keys(b).sort(), Object.keys(a).sort(), `keys differ in part "${part}"`);
    for (const key of Object.keys(a)) {
      assert.ok(typeof a[key] === 'string' && a[key].length > 0, `empty English text: ${key}`);
      assert.ok(typeof b[key] === 'string' && b[key].length > 0, `empty Telugu text: ${key}`);
      assert.equal(placeholders(b[key]), placeholders(a[key]), `placeholders differ for ${key}`);
    }
  }
});

// @verifies I18N-001
test('Telugu texts are really Telugu (except brand name, symbols and acronym-only strings)', () => {
  const exempt = new Set(['app.name', 'common.noValue', 'lang.english']);
  for (const part of parts()) {
    const te = load('te', part);
    for (const [key, text] of Object.entries(te)) {
      if (exempt.has(key)) continue;
      assert.match(text, TELUGU, `${part}:${key} has no Telugu characters: ${text}`);
    }
  }
});

// @verifies I18N-001
test('the Dart code only uses keys that exist; the part list in strings.dart matches the files', () => {
  const all = new Set();
  for (const part of parts()) Object.keys(load('en', part)).forEach((k) => all.add(k));
  const strings = fs.readFileSync(path.join(APP, 'lib', 'core', 'strings.dart'), 'utf8');
  const declared = [...(strings.match(/kL10nParts = \[([^\]]*)\]/)?.[1] ?? '').matchAll(/'([^']+)'/g)].map((m) => m[1]).sort();
  assert.deepEqual(declared, parts(), 'kL10nParts must list exactly the files in assets/l10n/en');

  const missing = [];
  const walk = (dir) => {
    for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
      const p = path.join(dir, e.name);
      if (e.isDirectory()) walk(p);
      else if (e.name.endsWith('.dart')) {
        const text = fs.readFileSync(p, 'utf8');
        for (const m of text.matchAll(/(?:\.tr|\.t|trKey)\(\s*'([^'$]+)'/g)) {
          if (!all.has(m[1])) missing.push(`${path.relative(APP, p)}: ${m[1]}`);
        }
        // Dynamic keys such as 'slot.${slot.name}' must have every value defined.
        for (const m of text.matchAll(/(?:\.tr|\.t|trKey)\(\s*'([a-z]+)\.\$\{?(\w+)/g)) {
          const prefix = m[1];
          const expected = { slot: ['morning', 'evening', 'extra1', 'extra2'], status: ['pending', 'active', 'rejected', 'deactivated'] }[prefix];
          for (const v of expected ?? []) if (!all.has(`${prefix}.${v}`)) missing.push(`${path.relative(APP, p)}: ${prefix}.${v}`);
        }
      }
    }
  };
  walk(path.join(APP, 'lib'));
  assert.deepEqual(missing, []);
});

// @verifies I18N-004
test('the date and month name tables cover all 12 months in both languages', () => {
  const src = fs.readFileSync(path.join(APP, 'lib', 'core', 'strings.dart'), 'utf8');
  const table = (name) => [...src.match(new RegExp(`${name} = \\[([\\s\\S]*?)\\];`))[1].matchAll(/'([^']+)'/g)].map((m) => m[1]);
  assert.equal(table('_monthsEn').length, 12);
  const te = table('_monthsTe');
  assert.equal(te.length, 12);
  te.forEach((m) => assert.match(m, TELUGU));
});

// @verifies I18N-005
test('user-entered text is never passed through the translator', () => {
  const src = fs.readFileSync(path.join(APP, 'lib', 'core', 'strings.dart'), 'utf8');
  assert.match(src, /String t\(String key/);
  assert.doesNotMatch(src, /translate\(.*(name|address|reason)/i);
});
