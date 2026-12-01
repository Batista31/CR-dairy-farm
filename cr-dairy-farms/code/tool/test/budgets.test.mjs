// Verifies: NFR-004, NFR-005, NFR-007, NFR-006
// Static guards for the performance and size goals that cannot be measured without a phone: they keep the code on the path that
// meets them. The real measurements are listed in docs/RELEASE-CHECKS.md.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { checkSizes } from '../check_app_size.mjs';

const CODE = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const APP = path.join(CODE, 'app');
const read = (...p) => fs.readFileSync(path.join(...p), 'utf8');

// @verifies NFR-007
test('the size checker accepts files within the budget and rejects bigger ones', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'size-'));
  const small = path.join(dir, 'small.apk');
  const big = path.join(dir, 'big.apk');
  fs.writeFileSync(small, Buffer.alloc(5 * 1024 * 1024));
  fs.writeFileSync(big, Buffer.alloc(41 * 1024 * 1024));
  const [a, b] = checkSizes([small, big], 40);
  assert.deepEqual([a.ok, a.mb, b.ok, b.mb], [true, 5, false, 41]);
  assert.equal(checkSizes([big], 50)[0].ok, true);
  const cli = (...args) => spawnSync(process.execPath, [path.join(CODE, 'tool', 'check_app_size.mjs'), ...args], { encoding: 'utf8' });
  assert.equal(cli(small).status, 0);
  assert.equal(cli(big).status, 1);
  assert.equal(cli(big, '--max-mb', '60').status, 0);
  assert.equal(cli().status, 2);
});

// @verifies NFR-007
test('the app stays small: few dependencies, no bundled images or fonts, small translation files, and the release build checks the size', () => {
  const pubspec = read(APP, 'pubspec.yaml');
  const deps = pubspec.split('dev_dependencies:')[0].split('dependencies:')[1].split('\n').filter((l) => /^ {2}[a-z_]+:/.test(l) && !/sdk: flutter/.test(l)).length;
  assert.ok(deps <= 32, `runtime dependencies: ${deps}`);
  assert.doesNotMatch(pubspec, /^\s*fonts:/m, 'no bundled fonts (they are in the server for reports)');
  const assets = [];
  const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).forEach((e) => (e.isDirectory() ? walk(path.join(d, e.name)) : assets.push(path.join(d, e.name))));
  walk(path.join(APP, 'assets'));
  assert.ok(assets.every((f) => f.endsWith('.json')), 'only translation files are bundled');
  assert.ok(assets.reduce((n, f) => n + fs.statSync(f).size, 0) < 200 * 1024);
  const release = fs.readFileSync(path.join(CODE, '..', '..', '.github', 'workflows', 'release.yml'), 'utf8');
  assert.match(release, /check_app_size\.mjs/);
  assert.match(release, /--split-per-abi/);
});

// @verifies NFR-004
test('photo work is kept light for 2 GB phones: pictures are shrunk to 1600 px and encoded off the main thread', () => {
  const stamper = read(APP, 'lib', 'media', 'photo_stamper.dart');
  assert.match(stamper, /maxEdge = 1600/);
  assert.match(stamper, /compute\(_encodeJpeg/);
  assert.match(stamper, /targetWidth: targetWidth, targetHeight: targetHeight/, 'decoded at the reduced size, never at full resolution');
  assert.match(read(APP, 'lib', 'media', 'camera_capture.dart'), /ResolutionPreset\.high/);
});

// @verifies NFR-005
test('logging a delivery is short: one button on the home screen, four steps, a big number pad, no typing of the date', () => {
  const home = read(APP, 'lib', 'screens', 'vendor', 'vendor_home_screen.dart');
  assert.match(home, /BigButton\(label: context\.tr\('home\.logDelivery'\)/);
  const log = read(APP, 'lib', 'screens', 'vendor', 'log_delivery_screen.dart');
  assert.match(log, /enum _Step \{ slot, photo, liters, review \}/);
  assert.match(log, /LitersKeypad\(/);
  assert.doesNotMatch(log, /showDatePicker/, 'the vendor never picks a date: it is today (LOG-005)');
});

// @verifies NFR-006
test('layouts do not fix text size, so they follow the phone\'s font setting up to 130%', () => {
  for (const f of ['lib/app.dart', 'lib/core/theme.dart', 'lib/core/app_shell.dart']) {
    assert.doesNotMatch(read(APP, f), /textScaleFactor|textScaler:\s*TextScaler\.noScaling|MediaQuery\.withNoTextScaling/, f);
  }
});
