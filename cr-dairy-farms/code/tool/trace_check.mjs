// Implements: TRC-004, TRC-006
// CLI: node code/tool/trace_check.mjs [--strict] [--write] [--check] [--root <cr-dairy-farms dir>]
//   (default)  validate tags; exit 1 on any untagged/unknown/retired reference
//   --strict   also fail if any Must requirement has no code or no test (release gate)
//   --write    regenerate spec/traceability-matrix.md
//   --check    fail if spec/traceability-matrix.md is out of date
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { analyze, renderMatrix } from './trace_lib.mjs';

// @req TRC-004, TRC-006
function main(argv) {
  const rootIdx = argv.indexOf('--root');
  const root = rootIdx >= 0 ? path.resolve(argv[rootIdx + 1]) : path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
  const strict = argv.includes('--strict');
  const result = analyze(root);
  const matrixPath = path.join(root, 'spec', 'traceability-matrix.md');
  const matrix = renderMatrix(result);
  let failed = false;

  for (const e of result.errors) console.error(`ERROR ${e}`);
  if (result.errors.length) failed = true;

  if (argv.includes('--write')) fs.writeFileSync(matrixPath, matrix);
  if (argv.includes('--check')) {
    const current = fs.existsSync(matrixPath) ? fs.readFileSync(matrixPath, 'utf8').replace(/\r\n/g, '\n') : '';
    if (current !== matrix) { console.error('ERROR traceability-matrix.md is out of date: run with --write'); failed = true; }
  }

  const must = [...result.spec.reqs.values()].filter((r) => r.priority === 'Must' && !r.retired).length;
  console.log(`requirements: ${result.spec.reqs.size} (Must ${must}); Must gaps: ${result.gaps.length}`);
  if (strict && result.gaps.length) {
    for (const g of result.gaps) console.error(`GAP ${g.id}: no ${g.missing.join(' and no ')}`);
    failed = true;
  }
  return failed ? 1 : 0;
}

process.exitCode = main(process.argv.slice(2));
