// Implements: TRC-007
// CLI: node code/tool/checklist_check.mjs [--root <cr-dairy-farms dir>]
// Spec-first guard: BUILD-CHECKLIST.md may only name active spec IDs, and every active spec ID must be planned in it.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { loadSpec, splitIds } from './trace_lib.mjs';

// @req TRC-007
export function checkChecklist(root) {
  const spec = loadSpec(path.join(root, 'spec'));
  const text = fs.readFileSync(path.join(root, 'BUILD-CHECKLIST.md'), 'utf8');
  const planned = new Set();
  const errors = [];
  for (const line of text.split(/\r?\n/)) {
    if (!/^- \[[ x]\] \*\*[SB]\d+\.\d+\*\*/.test(line)) continue;
    const tail = line.split(' — ').pop();
    for (const id of splitIds(tail)) {
      if (!spec.reqs.has(id)) errors.push(`checklist names unknown requirement ${id}`);
      else if (spec.reqs.get(id).retired) errors.push(`checklist names retired requirement ${id}`);
      planned.add(id);
    }
  }
  for (const r of spec.reqs.values()) {
    if (!r.retired && !planned.has(r.id)) errors.push(`requirement ${r.id} is not planned in BUILD-CHECKLIST.md`);
  }
  return errors;
}

// @req TRC-007
function main() {
  const i = process.argv.indexOf('--root');
  const root = i >= 0 ? path.resolve(process.argv[i + 1]) : path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
  const errors = checkChecklist(root);
  errors.forEach((e) => console.error(`ERROR ${e}`));
  return errors.length ? 1 : 0;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) process.exitCode = main();
