// Verifies: GEN-005, GEN-006, GEN-007, LOG-001, LOG-004, LOG-008
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { addDays, businessDate, entryId, isRealDate, isSlot, istHHmm, monthKey, parseHHmm, previousMonths, isCurrentMonth } from '../src/domain/time.ts';
import { formatLiters, isValidLitersNumber, parseLiters, sumLiters } from '../src/domain/liters.ts';

const vec = (name: string) => JSON.parse(readFileSync(new URL(`../../contract/vectors/${name}.json`, import.meta.url), 'utf8'));
const time = vec('time');
const liters = vec('liters');

// @verifies GEN-006, GEN-007
test('IST business date, month and clock time follow the shared vectors (phone time zone is irrelevant)', () => {
  for (const v of time.businessDate) {
    const ms = Date.parse(v.utc);
    assert.equal(businessDate(ms), v.date, v.utc);
    assert.equal(monthKey(ms), v.month, v.utc);
    assert.equal(istHHmm(ms), v.hhmm, v.utc);
  }
});

// @verifies GEN-007
test('month helpers: current-month check and previous months', () => {
  const nowMs = Date.parse('2026-12-02T04:00:00Z');
  assert.equal(isCurrentMonth('2026-12', nowMs), true);
  assert.equal(isCurrentMonth('2026-11', nowMs), false);
  for (const v of time.previousMonths) assert.deepEqual(previousMonths(v.month, v.count), v.result);
});

// @verifies GEN-006
test('addDays crosses month, year and leap-day boundaries', () => {
  for (const v of time.addDays) assert.equal(addDays(v.date, v.days), v.result);
});

// @verifies LOG-008, LOG-001
test('entry id is vendor_yyyyMMdd_slot and only the four slots are valid', () => {
  for (const v of time.entryId) assert.equal(entryId(v.vendorId, v.date, v.slot), v.id);
  assert.ok(['morning', 'evening', 'extra1', 'extra2'].every(isSlot));
  assert.equal(isSlot('extra3'), false);
  assert.equal(isSlot(undefined), false);
});

// @verifies GEN-006
test('parseHHmm accepts 00:00-23:59 only', () => {
  assert.equal(parseHHmm('09:00'), 540);
  assert.equal(parseHHmm('23:59'), 1439);
  assert.equal(parseHHmm('24:00'), null);
  assert.equal(parseHHmm('9:00'), null);
});

// @verifies LOG-004
test('liters parsing follows the shared vectors', () => {
  for (const v of liters.parse) {
    const r = parseLiters(v.input);
    assert.equal(r.ok, v.ok, JSON.stringify(v));
    if (r.ok) assert.equal(r.tenths, v.tenths, JSON.stringify(v));
    else assert.equal(r.error, v.error, JSON.stringify(v));
  }
});

// @verifies LOG-004
test('server-side liters check accepts only 0.1-9999.9 with one decimal', () => {
  assert.equal(isValidLitersNumber(12.5), true);
  assert.equal(isValidLitersNumber(0.1), true);
  assert.equal(isValidLitersNumber(9999.9), true);
  for (const bad of [0, -1, 12.25, 10000, NaN, Infinity, '12', null]) assert.equal(isValidLitersNumber(bad), false, String(bad));
});

// @verifies GEN-005
test('liters are shown with one decimal and "L"; sums have no floating-point drift', () => {
  for (const v of liters.format) assert.equal(formatLiters(v.value), v.text);
  for (const v of liters.sum) assert.equal(sumLiters(v.values), v.total);
});

// @verifies GEN-006
test('only real calendar dates are accepted (30 February, 31 April and 29 February in a common year are not)', () => {
  for (const ok of ['2026-12-31', '2028-02-29', '2026-01-01']) assert.equal(isRealDate(ok), true, ok);
  for (const bad of ['2026-02-30', '2026-04-31', '2027-02-29', '2026-13-01', '2026-00-10', '2026-12-32', '12-12-2026', '2026-1-1', '', 7, null, undefined]) assert.equal(isRealDate(bad), false, String(bad));
});
