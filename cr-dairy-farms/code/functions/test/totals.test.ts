// Verifies: ADB-008, DATA-005, EDT-008, LOG-009, PRC-002, PRC-003, GEN-005
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { computeDaily, computeFarmDaily, computeFarmMonthly, computeMonthly, rateForDate } from '../src/domain/totals.ts';
import type { EntryRecord, RateRecord } from '../src/domain/types.ts';

type E = Pick<EntryRecord, 'date' | 'liters' | 'status' | 'receivedAtMs' | 'editFlagOpen'>;
const e = (date: string, liters: number, over: Partial<E> = {}): E => ({ date, liters, status: 'active', receivedAtMs: 1000, editFlagOpen: false, ...over });
const rate = (from: string, value: number, to: string | null = null): RateRecord => ({ id: from, ratePerLiter: value, effectiveFrom: from, effectiveTo: to, setAtMs: 0 });

// @verifies ADB-008, DATA-005
test('a day sums its counted entries and reports count, last entry time and open edit flags', () => {
  const d = computeDaily('vA', '2026-12-10', [e('2026-12-10', 10.1, { receivedAtMs: 5 }), e('2026-12-10', 20.2, { receivedAtMs: 9, editFlagOpen: true }), e('2026-12-11', 99)]);
  assert.deepEqual(d, { vendorId: 'vA', date: '2026-12-10', month: '2026-12', liters: 30.3, entryCount: 2, lastEntryAtMs: 9, openFlags: 1 });
  assert.deepEqual(computeDaily('vA', '2026-12-12', []), { vendorId: 'vA', date: '2026-12-12', month: '2026-12', liters: 0, entryCount: 0, lastEntryAtMs: null, openFlags: 0 });
});

// @verifies LOG-009, EDT-008
test('voided entries never count; an edited entry counts at its latest liters', () => {
  const entries = [e('2026-12-10', 10), e('2026-12-10', 500, { status: 'voided' }), e('2026-12-11', 12)];
  const m = computeMonthly('vA', '2026-12', entries);
  assert.equal(m.liters, 22);
  assert.equal(m.entryCount, 2);
  // 10.0 L edited to 12.0 L changes the month total by +2.0 L
  const edited = computeMonthly('vA', '2026-12', [e('2026-12-10', 12), e('2026-12-11', 12)]);
  assert.equal(Math.round((edited.liters - m.liters) * 10) / 10, 2);
});

// @verifies DATA-005
test('a month counts distinct days logged and only its own entries', () => {
  const m = computeMonthly('vA', '2026-12', [e('2026-12-01', 5), e('2026-12-01', 6), e('2026-12-02', 7), e('2026-11-30', 100), e('2027-01-01', 100)]);
  assert.deepEqual([m.liters, m.entryCount, m.daysLogged], [18, 3, 2]);
});

// @verifies GEN-005
test('adding many small entries has no floating-point drift', () => {
  const entries = Array.from({ length: 30 }, (_, i) => e(`2026-12-${String(i + 1).padStart(2, '0')}`, 0.1));
  assert.equal(computeMonthly('vA', '2026-12', entries).liters, 3);
});

// @verifies PRC-002
test('each entry is priced at the rate in force on its date', () => {
  const rates = [rate('2026-12-01', 50), rate('2026-12-16', 55)];
  assert.equal(rateForDate(rates, '2026-12-15'), 50);
  assert.equal(rateForDate(rates, '2026-12-16'), 55);
  assert.equal(rateForDate(rates, '2026-11-30'), null);
  const m = computeMonthly('vA', '2026-12', [e('2026-12-10', 10), e('2026-12-20', 10)], rates);
  assert.equal(m.amount, 10 * 50 + 10 * 55);
  assert.deepEqual([m.pricedEntries, m.unpricedEntries], [2, 0]);
});

// @verifies PRC-002
test('an ended rate stops applying after its last day', () => {
  const rates = [rate('2026-12-01', 50, '2026-12-10')];
  assert.equal(rateForDate(rates, '2026-12-10'), 50);
  assert.equal(rateForDate(rates, '2026-12-11'), null);
});

// @verifies PRC-003
test('money is shown only when every entry of the month has a rate; otherwise liters only', () => {
  assert.equal(computeMonthly('vA', '2026-12', [e('2026-12-10', 10)], []).amount, null, 'no rate ever');
  const partly = computeMonthly('vA', '2026-12', [e('2026-12-10', 10), e('2026-12-20', 10)], [rate('2026-12-15', 50)]);
  assert.equal(partly.amount, null);
  assert.deepEqual([partly.pricedEntries, partly.unpricedEntries], [1, 1]);
  assert.equal(computeMonthly('vA', '2026-12', [], [rate('2026-12-01', 50)]).amount, null, 'an empty month has no amount');
  assert.equal(computeMonthly('vA', '2026-12', [e('2026-12-10', 12.5)], [rate('2026-12-01', 45.5)]).amount, 568.75);
});

// @verifies ADB-008
test('farm totals add up only vendors that logged something', () => {
  const day = computeFarmDaily('2026-12-10', [{ liters: 10, entryCount: 1 }, { liters: 0, entryCount: 0 }, { liters: 5.5, entryCount: 2 }]);
  assert.deepEqual(day, { date: '2026-12-10', month: '2026-12', liters: 15.5, entryCount: 3, vendorsLogged: 2 });
  assert.deepEqual(computeFarmMonthly('2026-12', [{ liters: 100.1, entryCount: 9 }, { liters: 50.2, entryCount: 4 }]), { month: '2026-12', liters: 150.3, entryCount: 13 });
});
