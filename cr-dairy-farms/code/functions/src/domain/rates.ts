// Implements: PRC-001, PRC-002, PRC-004, DATA-006
// A vendor's price per liter over time. Pure functions: they say which history records to write, the handler does the writing.
// Pricing is display-only: nothing here records payments, dues or invoices (PRC-006).
import { addDays, businessDate, isRealDate } from './time.ts';
import type { RateRecord } from './types.ts';

export type RateError = 'invalid-rate' | 'invalid-date' | 'no-open-rate' | 'before-start';

/** INR per liter: more than 0, at most 2 decimals, at most 100,000 (PRC-001). */
// @req PRC-001
export function parseRate(value: unknown): number | null {
  if (typeof value !== 'number' || !Number.isFinite(value) || value <= 0 || value > 100_000) return null;
  const paise = Math.round(value * 100);
  return Math.abs(value * 100 - paise) < 1e-6 ? paise / 100 : null;
}

export interface RateWrite {
  id: string;
  data: { ratePerLiter: number; effectiveFrom: string; effectiveTo: string | null };
  /** True when the record is new, false when an existing one is changed. */
  created: boolean;
}

export type RatePlan = { ok: true; writes: RateWrite[]; fromDate: string } | { ok: false; code: RateError };

// @req PRC-002
const sorted = (h: readonly RateRecord[]) => [...h].sort((a, b) => a.effectiveFrom.localeCompare(b.effectiveFrom));

/**
 * Sets a rate that starts on [effectiveFrom] (default today). History never overlaps: the rate before it ends the day before, and
 * the new one ends the day before the next later rate starts. Setting a rate for a start date that already has one replaces it.
 */
// @req PRC-001, PRC-002, DATA-006
export function planSetRate(history: readonly RateRecord[], input: { ratePerLiter: unknown; effectiveFrom?: unknown }, nowMs: number): RatePlan {
  const rate = parseRate(input.ratePerLiter);
  if (rate === null) return { ok: false, code: 'invalid-rate' };
  const from = input.effectiveFrom === undefined || input.effectiveFrom === null ? businessDate(nowMs) : input.effectiveFrom;
  if (!isRealDate(from) || from < '2020-01-01' || from > '2100-01-01') return { ok: false, code: 'invalid-date' };

  const list = sorted(history);
  const writes: RateWrite[] = [];
  const same = list.find((r) => r.effectiveFrom === from);
  const previous = [...list].reverse().find((r) => r.effectiveFrom < from);
  const next = list.find((r) => r.effectiveFrom > from);
  const newEnd = next ? addDays(next.effectiveFrom, -1) : same ? same.effectiveTo : null;

  if (previous) {
    const wantedEnd = addDays(from, -1);
    if (previous.effectiveTo === null || previous.effectiveTo > wantedEnd) writes.push({ id: previous.id, data: { ratePerLiter: previous.ratePerLiter, effectiveFrom: previous.effectiveFrom, effectiveTo: wantedEnd }, created: false });
  }
  writes.push({ id: same?.id ?? `${from}_${nowMs}`, data: { ratePerLiter: rate, effectiveFrom: from, effectiveTo: newEnd }, created: !same });
  return { ok: true, writes, fromDate: from };
}

/** Ends the rate that is still open, from [from] on: entries of that day and later are unpriced (PRC-004). */
// @req PRC-004, PRC-002
export function planEndRate(history: readonly RateRecord[], from: unknown): RatePlan {
  if (!isRealDate(from) || from < '2020-01-01') return { ok: false, code: 'invalid-date' };
  const open = sorted(history).reverse().find((r) => r.effectiveTo === null);
  if (!open) return { ok: false, code: 'no-open-rate' };
  if (from <= open.effectiveFrom) return { ok: false, code: 'before-start' };
  return { ok: true, fromDate: from, writes: [{ id: open.id, data: { ratePerLiter: open.ratePerLiter, effectiveFrom: open.effectiveFrom, effectiveTo: addDays(from, -1) }, created: false }] };
}
