// Verifies: TRC-002, TRC-003, TRC-004, TRC-005, TRC-006, TRC-008
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { analyze, renderMatrix, globToRegExp, isAllowlisted, parseAllowlist } from '../trace_lib.mjs';

const CLI = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'trace_check.mjs');

// Builds a throw-away repo with a tiny spec (AAA-001 Must, AAA-002 Should, AAA-003 retired).
// @req TRC-006
function fixture(files) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'trace-'));
  const write = (rel, text) => {
    const p = path.join(root, rel);
    fs.mkdirSync(path.dirname(p), { recursive: true });
    fs.writeFileSync(p, text);
  };
  write('spec/README.md', '| AAA | demo | [AAA-demo.md](requirements/AAA-demo.md) |\n');
  write('spec/requirements/AAA-demo.md', [
    '### AAA-001 · First', '- **Priority:** Must · **Source:** x', '',
    '### AAA-002 · Second', '- **Priority:** Should · **Source:** x', '',
    '### AAA-003 · Third — **Retired**', '- **Priority:** Must · **Source:** x', '',
  ].join('\n'));
  write('spec/retired-ids.md', '| ID | Retired on | Reason | Replaced by |\n|---|---|---|---|\n| AAA-003 | 2026-01-01 | x | AAA-001 |\n');
  for (const [rel, text] of Object.entries(files)) write(`code/${rel}`, text);
  return root;
}

const GOOD_DART = '// Implements: AAA-001\n// @req AAA-001\nclass Foo {}\n\n// @req AAA-001\nint add(int a, int b) => a + b;\n';

// @verifies TRC-002, TRC-003, TRC-004
test('a fully tagged file passes and counts as code', () => {
  const r = analyze(fixture({ 'app/lib/a.dart': GOOD_DART }));
  assert.deepEqual(r.errors, []);
  assert.deepEqual([...r.codeFiles.get('AAA-001')], ['code/app/lib/a.dart']);
});

// @verifies TRC-002
test('a file without an Implements header fails', () => {
  const r = analyze(fixture({ 'app/lib/a.dart': '// @req AAA-001\nclass Foo {}\n' }));
  assert.match(r.errors.join('\n'), /missing "Implements: <IDs>" header/);
});

// @verifies TRC-003
test('untagged class, top-level function, TypeScript function, arrow const and cloud function fail', () => {
  const dart = analyze(fixture({ 'app/lib/a.dart': '// Implements: AAA-001\nclass Foo {}\nint add(int a) => a;\nFuture<void> main() async {\n}\n' }));
  assert.equal(dart.errors.filter((e) => /no @req tag/.test(e)).length, 3);
  const ts = analyze(fixture({
    'functions/src/a.ts': '// Implements: AAA-001\nexport function f() {}\nexport const g = (x: number) => x;\nexport const createEntry = onCall({}, async () => {});\nclass K {}\n',
  }));
  assert.equal(ts.errors.filter((e) => /no @req tag/.test(e)).length, 4);
});

// @verifies TRC-003
test('rules match blocks need @req', () => {
  const bad = analyze(fixture({ 'firebase/firestore.rules': '// Implements: AAA-001\nservice x {\n  match /a/{b} {\n  }\n}\n' }));
  assert.match(bad.errors.join('\n'), /match "\/a\/\{b\}" has no @req/);
  const ok = analyze(fixture({ 'firebase/firestore.rules': '// Implements: AAA-001\nservice x {\n  // @req AAA-001\n  match /a/{b} {\n  }\n}\n' }));
  assert.deepEqual(ok.errors, []);
});

// @verifies TRC-003
test('indented members are covered by the class tag; multi-line comment blocks are respected', () => {
  const src = '// Implements: AAA-001\n/// Widget docs.\n/// @req AAA-001\n@immutable\nclass Foo {\n  void bar() {}\n  int baz(int a) => a;\n}\n';
  assert.deepEqual(analyze(fixture({ 'app/lib/a.dart': src })).errors, []);
});

// @verifies TRC-004
test('unknown and retired IDs are rejected everywhere', () => {
  const r = analyze(fixture({
    'app/lib/a.dart': '// Implements: AAA-009\n// @req AAA-003\nclass Foo {}\n',
  }));
  const text = r.errors.join('\n');
  assert.match(text, /header references unknown requirement AAA-009/);
  assert.match(text, /@req references retired requirement AAA-003/);
});

// @verifies TRC-005
test('tests need a Verifies header and @verifies on every test call', () => {
  const bad = analyze(fixture({ 'app/test/a_test.dart': '// Verifies: AAA-001\nvoid main() {\n  test("x", () {});\n}\n' }));
  assert.match(bad.errors.join('\n'), /test has no @verifies/);
  const ok = analyze(fixture({ 'app/test/a_test.dart': '// Verifies: AAA-001\nvoid main() {\n  // @verifies AAA-001\n  test("x", () {});\n}\n' }));
  assert.deepEqual(ok.errors, []);
  assert.deepEqual([...ok.testFiles.get('AAA-001')], ['code/app/test/a_test.dart']);
  assert.equal(ok.codeFiles.has('AAA-001'), false, 'test files never count as implementation');
});

// @verifies TRC-006
test('strict coverage reports Must requirements missing code or tests, ignoring Should and retired', () => {
  const r = analyze(fixture({ 'app/lib/a.dart': GOOD_DART }));
  assert.deepEqual(r.gaps, [{ id: 'AAA-001', missing: ['test'] }]);
  const full = analyze(fixture({
    'app/lib/a.dart': GOOD_DART,
    'app/test/a_test.dart': '// Verifies: AAA-001\n// @verifies AAA-001\ntest("x", () {});\n',
  }));
  assert.deepEqual(full.gaps, []);
});

// @verifies TRC-006
test('matrix lists code and test files per requirement and is deterministic', () => {
  const r = analyze(fixture({
    'app/lib/a.dart': GOOD_DART,
    'app/test/a_test.dart': '// Verifies: AAA-001\n// @verifies AAA-001\ntest("x", () {});\n',
  }));
  const m = renderMatrix(r);
  assert.match(m, /\| AAA-001 \| First \| Must \| code\/app\/lib\/a\.dart \| code\/app\/test\/a_test\.dart \|/);
  assert.match(m, /\| AAA-002 \| Second \| Should \| — \| — \|/);
  assert.match(m, /\| AAA-003 \| Third \(retired\) \| Must \| — \| — \|/);
  assert.equal(renderMatrix(r), m);
});

// @verifies TRC-008
test('allowlist globs: ** and * semantics, negation and last-match-wins', () => {
  assert.ok(globToRegExp('app/**/*.g.dart').test('app/lib/x/y.g.dart'));
  assert.ok(globToRegExp('**/*.md').test('README.md'));
  assert.ok(!globToRegExp('*.md').test('a/README.md'));
  const rules = parseAllowlist('app/android/**\n!app/android/app/src/main/AndroidManifest.xml\n');
  assert.ok(isAllowlisted('app/android/build.gradle', rules));
  assert.ok(!isAllowlisted('app/android/app/src/main/AndroidManifest.xml', rules));
  assert.ok(!isAllowlisted('app/lib/main.dart', rules));
});

// @verifies TRC-008
test('allowlisted files are skipped; unknown types need the allowlist or json-trace mapping', () => {
  const root = fixture({
    'app/lib/gen.g.dart': 'class Untagged {}\n',
    'app/assets/a.json': '{}\n',
    'tool/trace-allowlist.txt': '# Implements: AAA-001\napp/**/*.g.dart\n',
  });
  const r = analyze(root);
  assert.deepEqual(r.errors.filter((e) => /gen\.g\.dart/.test(e)), []);
  assert.match(r.errors.join('\n'), /a\.json: file type ".json" has no way to carry a requirement tag/);
  fs.writeFileSync(path.join(root, 'code/tool/json-trace.txt'), '# Implements: AAA-001\napp/assets/a.json: AAA-001\n');
  const r2 = analyze(root);
  assert.deepEqual(r2.errors.filter((e) => /a\.json/.test(e)), []);
  assert.ok(r2.codeFiles.get('AAA-001').has('code/app/assets/a.json'));
  fs.writeFileSync(path.join(root, 'code/tool/json-trace.txt'), '# Implements: AAA-001\napp/assets/missing.json: AAA-001\n');
  assert.match(analyze(root).errors.join('\n'), /missing\.json does not exist/);
});

// @verifies TRC-004, TRC-006
test('CLI exit codes: tag errors fail, --strict adds the coverage gate, --write/--check manage the matrix', () => {
  const root = fixture({ 'app/lib/a.dart': GOOD_DART });
  const run = (...a) => spawnSync(process.execPath, [CLI, '--root', root, ...a], { encoding: 'utf8' });
  assert.equal(run().status, 0);
  assert.equal(run('--strict').status, 1);
  assert.equal(run('--check').status, 1);
  assert.equal(run('--write').status, 0);
  assert.equal(run('--check').status, 0);
  fs.writeFileSync(path.join(root, 'code/app/lib/b.dart'), 'class Bad {}\n');
  assert.equal(run().status, 1);
});

// @verifies TRC-004
test('the real repository passes the tag check today', () => {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', '..');
  const r = analyze(root);
  assert.deepEqual(r.errors, []);
  assert.equal(r.spec.reqs.size, 184);
});
