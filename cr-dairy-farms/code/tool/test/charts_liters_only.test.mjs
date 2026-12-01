// Verifies: CHT-006, UI-014
// Guard: charts plot liters only. No chart file may use money, and the chart screens must not read amounts.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const APP = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', 'app', 'lib');
const CHART_FILES = ['core/chart_data.dart', 'core/charts.dart', 'screens/vendor/charts_screen.dart', 'screens/admin/farm_charts.dart'];
const code = (rel) => fs.readFileSync(path.join(APP, rel), 'utf8').split('\n').filter((l) => !l.trim().startsWith('//')).join('\n');

// @verifies CHT-006
test('no chart file uses money, rupee signs or amounts', () => {
  for (const rel of CHART_FILES) {
    const text = code(rel);
    assert.doesNotMatch(text, /Money|₹|\bamount\b|showAmount|ratePerLiter|\.rate\b/i, rel);
  }
});

// @verifies CHT-006
test('every bar is built from liters', () => {
  const data = code('core/chart_data.dart');
  assert.match(data, /class ChartBar \{[\s\S]*final double liters;/);
  assert.match(code('core/charts.dart'), /Liters\.format\(rod\.toY\)/);
  assert.match(code('core/charts.dart'), /Liters\.format\(b\.liters\)/);
});

// @verifies UI-014
test('the vendor chart screen shows a daily chart and a 6-month trend', () => {
  const screen = code('screens/vendor/charts_screen.dart');
  assert.match(screen, /dailyBars\(/);
  assert.match(screen, /monthlyTrend\(/);
});
