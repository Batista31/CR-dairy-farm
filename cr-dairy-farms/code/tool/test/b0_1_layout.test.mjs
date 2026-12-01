// Verifies: TRC-001, TRC-008
// Checklist item B0.1. Run from cr-dairy-farms/: node --test "code/tool/test/*.test.mjs"
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..', '..'); // cr-dairy-farms/
const REPO = join(ROOT, '..');
const REQ_DIR = join(ROOT, 'spec', 'requirements');
const ID_RE = /^[A-Z0-9]+-\d{3}$/;

function specIds() {
  const ids = [];
  for (const file of readdirSync(REQ_DIR).filter((f) => f.endsWith('.md'))) {
    const family = file.split('-')[0];
    for (const line of readFileSync(join(REQ_DIR, file), 'utf8').split(/\r?\n/)) {
      const m = line.match(/^### (\S+) · /) || line.match(/^\| ([A-Z0-9]+-\d+) \|/);
      if (m) ids.push({ id: m[1], family, file });
    }
  }
  return ids;
}

// @verifies TRC-001
test('every requirement ID has the form FAMILY-NNN, matches its family file and is unique', () => {
  const ids = specIds();
  assert.ok(ids.length >= 184, `expected at least 184 requirements, found ${ids.length}`);
  for (const { id, family, file } of ids) {
    assert.match(id, ID_RE, `${id} in ${file}`);
    assert.equal(id.split('-')[0], family, `${id} is in the wrong family file ${file}`);
  }
  const seen = new Set();
  for (const { id } of ids) {
    assert.ok(!seen.has(id), `duplicate ID ${id}`);
    seen.add(id);
  }
});

// @verifies TRC-001
test('retired-ID registry exists and only lists known IDs marked Retired in the spec', () => {
  const path = join(ROOT, 'spec', 'retired-ids.md');
  assert.ok(existsSync(path));
  const text = readFileSync(path, 'utf8');
  assert.match(text, /\| ID \| Retired on \| Reason \| Replaced by \|/);
  const known = new Set(specIds().map((r) => r.id));
  const retired = [...text.matchAll(/^\| ([A-Z0-9]+-\d{3}) \|/gm)].map((m) => m[1]);
  const allSpec = readdirSync(REQ_DIR).map((f) => readFileSync(join(REQ_DIR, f), 'utf8')).join('\n');
  for (const id of retired) {
    assert.ok(known.has(id), `retired ID ${id} not found in spec`);
    assert.match(allSpec, new RegExp(`### ${id} · .*Retired`), `${id} heading not marked Retired`);
  }
});

// @verifies TRC-008
test('code folder layout exists', () => {
  for (const dir of ['app', 'firebase', 'functions', 'tool']) {
    assert.ok(existsSync(join(ROOT, 'code', dir)), `code/${dir} missing`);
  }
});

// @verifies TRC-008
test('allowlist is tagged and every pattern is a safe relative glob', () => {
  const lines = readFileSync(join(ROOT, 'code', 'tool', 'trace-allowlist.txt'), 'utf8').split(/\r?\n/);
  assert.equal(lines[0], '# Implements: TRC-008');
  const patterns = lines.map((l) => l.trim()).filter((l) => l && !l.startsWith('#'));
  assert.ok(patterns.length > 0);
  for (const p of patterns) {
    const glob = p.replace(/^!/, '');
    assert.ok(!glob.startsWith('/') && !/^[A-Za-z]:/.test(glob), `absolute path: ${p}`);
    assert.ok(!glob.split('/').includes('..'), `parent path: ${p}`);
    assert.ok(!/\s/.test(glob), `whitespace in pattern: ${p}`);
  }
  // Files we edit inside scaffolding must be re-included so they stay tagged.
  assert.ok(patterns.includes('!app/android/app/src/main/AndroidManifest.xml'));
  assert.ok(patterns.includes('!app/ios/Runner/Info.plist'));
});

// @verifies TRC-008
test('.gitignore is tagged and keeps secrets and dependencies out of the repo', () => {
  const text = readFileSync(join(REPO, '.gitignore'), 'utf8');
  assert.match(text.split(/\r?\n/)[0], /^# Implements: TRC-008$/);
  for (const entry of ['**/google-services.json', '**/GoogleService-Info.plist', 'node_modules/', '.env', 'build/']) {
    assert.ok(text.split(/\r?\n/).includes(entry), `.gitignore missing ${entry}`);
  }
});
