// Implements: NFR-007
// CLI: node code/tool/check_app_size.mjs <file...> [--max-mb 40]
// Fails when a release file (APK/AAB/IPA) is bigger than the budget. The Android download should stay under 40 MB (NFR-007).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

// @req NFR-007
export function checkSizes(files, maxMb = 40) {
  const limit = maxMb * 1024 * 1024;
  return files.map((file) => {
    const bytes = fs.statSync(file).size;
    return { file, bytes, mb: Math.round((bytes / 1024 / 1024) * 10) / 10, ok: bytes <= limit };
  });
}

// @req NFR-007
function main(argv) {
  const at = argv.indexOf('--max-mb');
  const maxMb = at >= 0 ? Number(argv[at + 1]) : 40;
  const files = argv.filter((a, i) => !a.startsWith('--') && !(at >= 0 && i === at + 1));
  if (files.length === 0) {
    console.error('usage: check_app_size.mjs <file...> [--max-mb 40]');
    return 2;
  }
  let failed = false;
  for (const r of checkSizes(files, maxMb)) {
    console.log(`${r.ok ? 'OK  ' : 'FAIL'} ${r.file}: ${r.mb} MB (limit ${maxMb} MB)`);
    if (!r.ok) failed = true;
  }
  return failed ? 1 : 0;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) process.exitCode = main(process.argv.slice(2));
