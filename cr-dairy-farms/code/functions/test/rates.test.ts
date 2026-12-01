// Verifies: PRC-001, PRC-002, PRC-004, DATA-006
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseRate, planEndRate, planSetRate } from '../src/domain/rates.ts';
import { rateForDate } from '../src/domain/totals.ts';
import type { RateRecord } from '../src/domain/types.ts';

const NOW = Date.parse('2026-12-15T05:00:00Z'); // 15 Dec 2026 IST

/** Applies a plan to a history so the tests can check the result the way a reader of the data would. */
function apply(history: RateRecord[], plan: ReturnType<typeof planSetRate>): RateRecord[] {
  assert.ok(plan.ok);
  const out = history.map((r) => ({ ...r }));
  for (const w of plan.writes) {
    const at = out.findIndex((r) => r.id === w.id);
    const next = { id: w.id, ...w.data, setAtMs: NOW };
    if (at >= 0) out[at] = next;
    else out.push(next);
  }
  return out.sort((a, b) => a.effectiveFrom.localeCompare(b.effectiveFrom));
}

// @verifies PRC-001
test('a rate is more than 0, at most 100,000 and has at most 2 decimals', () => {
  for (const ok of [50, 0.5, 45.75, 99999.99]) assert.equal(parseRate(ok), ok, String(ok));
  for (const bad of [0, -1, 45.123, 100_001, NaN, Infinity, '50', null, undefined]) assert.equal(parseRate(bad), null, String(bad));
  assert.deepEqual(planSetRate([], { ratePerLiter: 0 }, NOW), { ok: false, code: 'invalid-rate' });
  assert.deepEqual(planSetRate([], { ratePerLiter: 50, effectiveFrom: '2026-02-30' }, NOW), { ok: false, code: 'invalid-date' });
});

// @verifies PRC-001
test('the first rate starts today unless another date is given', () => {
  const p = planSetRate([], { ratePerLiter: 50 }, NOW);
  assert.ok(p.ok);
  assert.deepEqual(p.writes.map((w) => [w.data.effectiveFrom, w.data.effectiveTo, w.created]), [['2026-12-15', null, true]]);
  const q = planSetRate([], { ratePerLiter: 50, effectiveFrom: '2026-12-01' }, NOW);
  assert.ok(q.ok);
  assert.equal(q.fromDate, '2026-12-01');
});

// @verifies PRC-002
test('a new rate ends the previous one the day before, so each day has exactly one price', () => {
  const h = apply([], planSetRate([], { ratePerLiter: 50, effectiveFrom: '2026-12-01' }, NOW));
  const h2 = apply(h, planSetRate(h, { ratePerLiter: 55, effectiveFrom: '2026-12-16' }, NOW));
  assert.deepEqual(h2.map((r) => [r.effectiveFrom, r.effectiveTo, r.ratePerLiter]), [['2026-12-01', '2026-12-15', 50], ['2026-12-16', null, 55]]);
  assert.equal(rateForDate(h2, '2026-12-15'), 50);
  assert.equal(rateForDate(h2, '2026-12-16'), 55);
  assert.equal(rateForDate(h2, '2026-11-30'), null);
});

// @verifies PRC-002
test('a rate inserted between two others fits exactly into the gap, and a rate for an existing start date replaces it', () => {
  let h = apply([], planSetRate([], { ratePerLiter: 50, effectiveFrom: '2026-10-01' }, NOW));
  h = apply(h, planSetRate(h, { ratePerLiter: 60, effectiveFrom: '2026-12-01' }, NOW));
  h = apply(h, planSetRate(h, { ratePerLiter: 55, effectiveFrom: '2026-11-01' }, NOW));
  assert.deepEqual(h.map((r) => [r.effectiveFrom, r.effectiveTo, r.ratePerLiter]), [['2026-10-01', '2026-10-31', 50], ['2026-11-01', '2026-11-30', 55], ['2026-12-01', null, 60]]);
  const fixed = apply(h, planSetRate(h, { ratePerLiter: 56, effectiveFrom: '2026-11-01' }, NOW));
  assert.equal(fixed.length, 3);
  assert.deepEqual(fixed[1], { id: h[1].id, ratePerLiter: 56, effectiveFrom: '2026-11-01', effectiveTo: '2026-11-30', setAtMs: NOW });
});

// @verifies PRC-004
test('ending the open rate from a date leaves later entries unpriced; there must be a rate to end', () => {
  const h = apply([], planSetRate([], { ratePerLiter: 50, effectiveFrom: '2026-12-01' }, NOW));
  const end = planEndRate(h, '2026-12-10');
  assert.ok(end.ok);
  const ended = apply(h, end);
  assert.deepEqual(ended.map((r) => [r.effectiveFrom, r.effectiveTo]), [['2026-12-01', '2026-12-09']]);
  assert.equal(rateForDate(ended, '2026-12-09'), 50);
  assert.equal(rateForDate(ended, '2026-12-10'), null);
  assert.deepEqual(planEndRate(ended, '2026-12-20'), { ok: false, code: 'no-open-rate' });
  assert.deepEqual(planEndRate([], '2026-12-20'), { ok: false, code: 'no-open-rate' });
  assert.deepEqual(planEndRate(h, '2026-12-01'), { ok: false, code: 'before-start' });
  assert.deepEqual(planEndRate(h, 'soon'), { ok: false, code: 'invalid-date' });
});

// @verifies PRC-004
test('after a rate was ended, a new rate can start later and the gap stays unpriced', () => {
  let h = apply([], planSetRate([], { ratePerLiter: 50, effectiveFrom: '2026-12-01' }, NOW));
  h = apply(h, planEndRate(h, '2026-12-10') as ReturnType<typeof planSetRate>);
  h = apply(h, planSetRate(h, { ratePerLiter: 52, effectiveFrom: '2026-12-20' }, NOW));
  assert.deepEqual(h.map((r) => [r.effectiveFrom, r.effectiveTo]), [['2026-12-01', '2026-12-09'], ['2026-12-20', null]]);
  assert.equal(rateForDate(h, '2026-12-15'), null);
  assert.equal(rateForDate(h, '2026-12-25'), 52);
});
