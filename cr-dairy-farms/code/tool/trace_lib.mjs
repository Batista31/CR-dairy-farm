// Implements: TRC-002, TRC-003, TRC-004, TRC-005, TRC-006, TRC-008
// Library behind trace_check: spec loading, allowlist, tag scanning, coverage and matrix generation.
import fs from 'node:fs';
import path from 'node:path';

const ID = '[A-Z][A-Z0-9]*-\\d{3}';
const ID_LIST = `${ID}(?:\\s*,\\s*${ID})*`;
const ID_RE = new RegExp(`^${ID}$`);
const SKIP_DIRS = new Set(['node_modules', '.dart_tool', 'build', 'coverage', '.git', '.gradle', 'Pods']);
const SKIP_PATHS = ['functions/lib'];
const CODE_EXT = new Set(['.dart', '.ts', '.tsx', '.js', '.mjs', '.cjs', '.rules']);
const COMMENT_HEADER_EXT = new Set(['.yaml', '.yml', '.txt', '.gradle', '.kts', '.properties', '.sh', '.ps1', '.xml', '.plist', '.html']);

// @req TRC-001
export function splitIds(text) {
  return (text.match(new RegExp(ID, 'g')) || []);
}

// @req TRC-001, TRC-004
export function loadSpec(specDir) {
  const reqDir = path.join(specDir, 'requirements');
  const order = familyOrder(specDir, reqDir);
  const reqs = new Map();
  const problems = [];
  for (const file of order) {
    const family = file.split('-')[0];
    const lines = fs.readFileSync(path.join(reqDir, file), 'utf8').split(/\r?\n/);
    let current = null;
    for (const line of lines) {
      const h = line.match(new RegExp(`^### (${ID}) · (.*)$`));
      if (h) {
        current = { id: h[1], title: h[2].replace(/\s*—?\s*\*\*Retired\*\*/, '').trim(), priority: '', family, file, retired: /Retired/.test(h[2]) };
        if (reqs.has(current.id)) problems.push(`duplicate requirement ID ${current.id}`);
        reqs.set(current.id, current);
        continue;
      }
      const p = line.match(/\*\*Priority:\*\*\s*(Must|Should|Could)/);
      if (p && current && !current.priority) current.priority = p[1];
      const row = line.match(new RegExp(`^\\|\\s*(${ID})\\s*\\|(.*)\\|\\s*(Must|Should|Could)\\s*\\|\\s*$`));
      if (row) {
        const cells = line.split('|').map((c) => c.trim());
        if (reqs.has(row[1])) problems.push(`duplicate requirement ID ${row[1]}`);
        reqs.set(row[1], { id: row[1], title: cells[2], priority: row[3], family, file, retired: false });
      }
    }
  }
  const retiredFile = path.join(specDir, 'retired-ids.md');
  if (fs.existsSync(retiredFile)) {
    for (const m of fs.readFileSync(retiredFile, 'utf8').matchAll(new RegExp(`^\\|\\s*(${ID})\\s*\\|`, 'gm'))) {
      if (reqs.has(m[1])) reqs.get(m[1]).retired = true;
      else problems.push(`retired-ids.md lists unknown ID ${m[1]}`);
    }
  }
  return { reqs, problems };
}

// @req TRC-006
function familyOrder(specDir, reqDir) {
  const files = fs.readdirSync(reqDir).filter((f) => f.endsWith('.md')).sort();
  const readme = path.join(specDir, 'README.md');
  if (!fs.existsSync(readme)) return files;
  const ordered = [];
  for (const m of fs.readFileSync(readme, 'utf8').matchAll(/\]\(requirements\/([^)]+\.md)\)/g)) {
    if (files.includes(m[1]) && !ordered.includes(m[1])) ordered.push(m[1]);
  }
  for (const f of files) if (!ordered.includes(f)) ordered.push(f);
  return ordered;
}

// @req TRC-008
export function parseAllowlist(text) {
  return text.split(/\r?\n/).map((l) => l.trim()).filter((l) => l && !l.startsWith('#')).map((l) => {
    const negate = l.startsWith('!');
    return { negate, re: globToRegExp(negate ? l.slice(1) : l) };
  });
}

// @req TRC-008
export function globToRegExp(glob) {
  let out = '';
  for (let i = 0; i < glob.length; i++) {
    const c = glob[i];
    if (c === '*' && glob[i + 1] === '*') {
      if (glob[i + 2] === '/') { out += '(?:.*/)?'; i += 2; } else { out += '.*'; i += 1; }
    } else if (c === '*') out += '[^/]*';
    else if (c === '?') out += '[^/]';
    else out += c.replace(/[.+^${}()|[\]\\]/g, '\\$&');
  }
  return new RegExp(`^${out}$`);
}

// @req TRC-008
export function isAllowlisted(rel, rules) {
  let excluded = false;
  for (const r of rules) if (r.re.test(rel)) excluded = !r.negate;
  return excluded;
}

// @req TRC-008
export function parseMapping(text) {
  const map = new Map();
  for (const raw of text.split(/\r?\n/)) {
    const l = raw.trim();
    if (!l || l.startsWith('#')) continue;
    const m = l.match(/^(.+?):\s*(.+)$/);
    if (m) map.set(m[1].trim(), splitIds(m[2]));
  }
  return map;
}

// @req TRC-002
export function walk(dir, base = dir, out = []) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    if (e.isDirectory()) {
      const rel = path.relative(base, path.join(dir, e.name)).split(path.sep).join('/');
      if (SKIP_DIRS.has(e.name) || SKIP_PATHS.includes(rel)) continue;
      walk(path.join(dir, e.name), base, out);
    } else out.push(path.relative(base, path.join(dir, e.name)).split(path.sep).join('/'));
  }
  return out.sort();
}

// @req TRC-005
export function isTestFile(rel) {
  return (
    /(\.test\.|\.spec\.|_test\.dart$)/.test(path.basename(rel)) ||
    /(^|\/)(test|test-integration|integration_test)\//.test(rel) ||
    rel.startsWith('contract/vectors/')
  );
}

// @req TRC-003
function isCommentLine(t) {
  return t.startsWith('//') || t.startsWith('/*') || t.startsWith('*') || t.startsWith('#') || t.startsWith('@') || t.startsWith('<!--');
}

// @req TRC-003
function tagsNear(lines, i, tag) {
  const ids = [];
  const re = new RegExp(`@${tag}\\s+(${ID_LIST})`, 'g');
  const collect = (l) => { for (const m of l.matchAll(re)) ids.push(...splitIds(m[1])); };
  collect(lines[i]);
  for (let j = i - 1; j >= 0; j--) {
    const t = lines[j].trim();
    if (!isCommentLine(t)) break;
    collect(t);
  }
  return ids;
}

const DART_KEYWORDS = new Set(['import', 'export', 'part', 'library', 'return', 'if', 'for', 'while', 'switch', 'else', 'final', 'const', 'var', 'late', 'typedef']);

// @req TRC-003
function unitKind(ext, line) {
  if (ext === '.dart') {
    let m = line.match(/^(?:abstract |final |base |sealed |interface |mixin )*(class|mixin|enum|extension)\s+(\w+)?/);
    if (m) return { kind: m[1], name: m[2] || '(unnamed)' };
    m = line.match(/^(?:[A-Za-z_][\w<>?,.[\] ]*?)\s+([a-z_]\w*)\s*(?:<[^>]*>)?\(.*$/);
    if (m && !DART_KEYWORDS.has(line.split(/\s+/)[0]) && (!line.includes(';') || line.includes('=>'))) return { kind: 'function', name: m[1] };
    return null;
  }
  if (ext === '.rules') {
    const m = line.match(/^\s*match\s+(\S+)/);
    return m ? { kind: 'match', name: m[1] } : null;
  }
  let m = line.match(/^(?:export\s+)?(?:default\s+)?(?:async\s+)?function\*?\s+(\w+)/);
  if (m) return { kind: 'function', name: m[1] };
  m = line.match(/^(?:export\s+)?(?:default\s+)?(?:abstract\s+)?class\s+(\w+)/);
  if (m) return { kind: 'class', name: m[1] };
  m = line.match(/^(?:export\s+)?(?:const|let)\s+(\w+)\s*(?::[^=]+)?=\s*(?:async\s*)?(?:\([^)]*\)|\w+)\s*(?::[^=]+)?=>/);
  if (m) return { kind: 'function', name: m[1] };
  m = line.match(/^export\s+const\s+(\w+)\s*=\s*\w+(?:<[^>]*>)?\(/);
  if (m) return { kind: 'cloud-function', name: m[1] };
  return null;
}

// @req TRC-002, TRC-003, TRC-004, TRC-005
export function scanFile(rel, content, spec, mapped) {
  const errors = [];
  const codeRefs = new Set();
  const testRefs = new Set();
  const ext = path.extname(rel).toLowerCase();
  const test = isTestFile(rel);
  const lines = content.split(/\r?\n/);
  const err = (line, msg) => errors.push(`${rel}${line ? ':' + line : ''}: ${msg}`);
  const checkIds = (ids, line, what) => {
    for (const id of ids) {
      if (!ID_RE.test(id) || !spec.reqs.has(id)) err(line, `${what} references unknown requirement ${id}`);
      else if (spec.reqs.get(id).retired) err(line, `${what} references retired requirement ${id}`);
    }
  };

  if (mapped) {
    checkIds(mapped, 0, 'json-trace.txt entry');
    if (!mapped.length) err(0, 'json-trace.txt entry lists no requirement IDs');
    mapped.forEach((id) => (test ? testRefs : codeRefs).add(id));
    return { errors, codeRefs, testRefs };
  }
  if (!CODE_EXT.has(ext) && !COMMENT_HEADER_EXT.has(ext)) {
    err(0, `file type "${ext || path.basename(rel)}" has no way to carry a requirement tag; add it to trace-allowlist.txt (generated/third-party only) or json-trace.txt`);
    return { errors, codeRefs, testRefs };
  }

  const headerWord = test ? 'Verifies' : 'Implements';
  const headRe = new RegExp(`${headerWord}:\\s*(${ID_LIST})`);
  let headerIds = null;
  let headerLine = 0;
  for (let i = 0; i < Math.min(lines.length, 10); i++) {
    const m = lines[i].match(headRe);
    if (m) { headerIds = splitIds(m[1]); headerLine = i + 1; break; }
  }
  if (!headerIds) err(1, `missing "${headerWord}: <IDs>" header in the first 10 lines (TRC-002)`);
  else {
    checkIds(headerIds, headerLine, 'header');
    if (!test) headerIds.forEach((id) => codeRefs.add(id));
  }

  if (!CODE_EXT.has(ext)) return { errors, codeRefs, testRefs };

  let inBlock = false;
  lines.forEach((line, i) => {
    const t = line.trim();
    if (inBlock) { if (t.includes('*/')) inBlock = false; return; }
    if (t.startsWith('/*') && !t.includes('*/')) { inBlock = true; return; }
    const n = i + 1;
    if (test) {
      if (/^\s*(test|it|testWidgets)(?:\.\w+)?\s*\(/.test(line)) {
        const ids = tagsNear(lines, i, 'verifies');
        if (!ids.length) err(n, 'test has no @verifies tag (TRC-005)');
        checkIds(ids, n, '@verifies');
        ids.forEach((id) => testRefs.add(id));
      }
      return;
    }
    const unit = unitKind(ext, line);
    if (unit) {
      const ids = tagsNear(lines, i, 'req');
      if (!ids.length) err(n, `${unit.kind} "${unit.name}" has no @req tag (TRC-003)`);
      checkIds(ids, n, '@req');
      ids.forEach((id) => codeRefs.add(id));
    }
  });
  return { errors, codeRefs, testRefs };
}

// @req TRC-004, TRC-005, TRC-006
export function analyze(repoRoot) {
  const specDir = path.join(repoRoot, 'spec');
  const codeDir = path.join(repoRoot, 'code');
  const spec = loadSpec(specDir);
  const errors = [...spec.problems];
  const read = (p) => (fs.existsSync(p) ? fs.readFileSync(p, 'utf8') : '');
  const allow = parseAllowlist(read(path.join(codeDir, 'tool', 'trace-allowlist.txt')));
  const mapping = parseMapping(read(path.join(codeDir, 'tool', 'json-trace.txt')));
  const codeFiles = new Map();
  const testFiles = new Map();
  const files = fs.existsSync(codeDir) ? walk(codeDir) : [];
  for (const rel of files) {
    if (mapping.has(rel)) {
      /* mapped files are always checked, even when they would be allowlisted */
    } else if (isAllowlisted(rel, allow)) continue;
    const r = scanFile(rel, fs.readFileSync(path.join(codeDir, rel), 'utf8'), spec, mapping.get(rel));
    errors.push(...r.errors);
    for (const id of r.codeRefs) (codeFiles.get(id) || codeFiles.set(id, new Set()).get(id)).add(`code/${rel}`);
    for (const id of r.testRefs) (testFiles.get(id) || testFiles.set(id, new Set()).get(id)).add(`code/${rel}`);
  }
  for (const rel of mapping.keys()) if (!files.includes(rel)) errors.push(`json-trace.txt: ${rel} does not exist`);
  const gaps = [];
  for (const r of spec.reqs.values()) {
    if (r.retired || r.priority !== 'Must') continue;
    const missing = [];
    if (!codeFiles.has(r.id)) missing.push('code');
    if (!testFiles.has(r.id)) missing.push('test');
    if (missing.length) gaps.push({ id: r.id, missing });
  }
  return { spec, errors, gaps, codeFiles, testFiles };
}

// @req TRC-006
export function renderMatrix(result) {
  const rows = [];
  for (const r of result.spec.reqs.values()) {
    const code = [...(result.codeFiles.get(r.id) || [])].sort().join('<br>') || '—';
    const tests = [...(result.testFiles.get(r.id) || [])].sort().join('<br>') || '—';
    rows.push({ r, text: `| ${r.id} | ${r.title}${r.retired ? ' (retired)' : ''} | ${r.priority} | ${code} | ${tests} |` });
  }
  const num = (id) => Number(id.split('-')[1]);
  const famIndex = new Map();
  for (const { r } of rows) if (!famIndex.has(r.family)) famIndex.set(r.family, famIndex.size);
  rows.sort((a, b) => famIndex.get(a.r.family) - famIndex.get(b.r.family) || num(a.r.id) - num(b.r.id));
  return [
    '# Traceability Matrix',
    '',
    'Generated by `code/tool/trace_check.mjs --write` from `spec/requirements/` and the `Implements:` / `@req` / `@verifies` tags in `code/` (TRC-006). Do not edit by hand.',
    'A **Must** row with an empty Code or Tests cell blocks release.',
    '',
    '| ID | Title | Priority | Code | Tests |',
    '|---|---|---|---|---|',
    ...rows.map((x) => x.text),
    '',
  ].join('\n');
}
