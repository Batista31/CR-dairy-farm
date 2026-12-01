// Implements: ADB-008, DATA-005, EDT-008, LOG-009, PRC-002, PRC-003, GEN-005
// Daily and monthly totals per vendor and for the whole farm, calculated from entries (and rates). Pure functions.
import { sumLiters } from './liters.ts';
import type { DailyTotals, EntryRecord, MonthlyTotals, RateRecord } from './types.ts';

type CountedEntry = Pick<EntryRecord, 'date' | 'liters' | 'status' | 'receivedAtMs' | 'editFlagOpen'>;

/** Only entries that are not voided count (LOG-009), each at its latest liters value (EDT-008). */
// @req LOG-009, EDT-008
export function counted<T extends Pick<EntryRecord, 'status'>>(entries: readonly T[]): T[] {
  return entries.filter((e) => e.status === 'active');
}

/** The price per liter that applies on [date]: the latest rate that started on or before it and has not ended (PRC-002). */
// @req PRC-002
export function rateForDate(rates: readonly RateRecord[], date: string): number | null {
  let best: RateRecord | null = null;
  for (const r of rates) {
    if (r.effectiveFrom > date) continue;
    if (r.effectiveTo !== null && r.effectiveTo < date) continue;
    if (best === null || r.effectiveFrom > best.effectiveFrom) best = r;
  }
  return best === null ? null : best.ratePerLiter;
}

// @req ADB-008
const latest = (entries: readonly CountedEntry[]): number | null => entries.reduce<number | null>((m, e) => (m === null || e.receivedAtMs > m ? e.receivedAtMs : m), null);

// @req ADB-008, DATA-005
export function computeDaily(vendorId: string, date: string, entries: readonly CountedEntry[]): DailyTotals {
  const live = counted(entries).filter((e) => e.date === date);
  return {
    vendorId, date, month: date.slice(0, 7),
    liters: sumLiters(live.map((e) => e.liters)),
    entryCount: live.length,
    lastEntryAtMs: latest(live),
    openFlags: live.filter((e) => e.editFlagOpen).length,
  };
}

/**
 * A month's totals. The amount is filled in only when EVERY counted entry has a rate that applies on its date (PRC-003);
 * otherwise `amount` is null and the app shows liters only.
 */
// @req ADB-008, DATA-005, PRC-002, PRC-003
export function computeMonthly(vendorId: string, month: string, entries: readonly CountedEntry[], rates: readonly RateRecord[] = []): MonthlyTotals {
  const live = counted(entries).filter((e) => e.date.startsWith(month));
  let paiseTenths = 0;
  let priced = 0;
  let unpriced = 0;
  for (const e of live) {
    const rate = rateForDate(rates, e.date);
    if (rate === null) unpriced++;
    else {
      priced++;
      paiseTenths += Math.round(e.liters * 10) * Math.round(rate * 100);
    }
  }
  const complete = live.length > 0 && unpriced === 0;
  return {
    vendorId, month,
    liters: sumLiters(live.map((e) => e.liters)),
    entryCount: live.length,
    daysLogged: new Set(live.map((e) => e.date)).size,
    lastEntryAtMs: latest(live),
    openFlags: live.filter((e) => e.editFlagOpen).length,
    amount: complete ? Math.round(paiseTenths / 10) / 100 : null,
    pricedEntries: priced,
    unpricedEntries: unpriced,
  };
}

export interface FarmDaily {
  date: string;
  month: string;
  liters: number;
  entryCount: number;
  vendorsLogged: number;
}

// @req ADB-008, DATA-005
export function computeFarmDaily(date: string, perVendor: readonly Pick<DailyTotals, 'liters' | 'entryCount'>[]): FarmDaily {
  const active = perVendor.filter((d) => d.entryCount > 0);
  return {
    date, month: date.slice(0, 7),
    liters: sumLiters(active.map((d) => d.liters)),
    entryCount: active.reduce((n, d) => n + d.entryCount, 0),
    vendorsLogged: active.length,
  };
}

export interface FarmMonthly {
  month: string;
  liters: number;
  entryCount: number;
}

// @req ADB-008, DATA-005
export function computeFarmMonthly(month: string, perVendor: readonly Pick<MonthlyTotals, 'liters' | 'entryCount'>[]): FarmMonthly {
  return { month, liters: sumLiters(perVendor.map((m) => m.liters)), entryCount: perVendor.reduce((n, m) => n + m.entryCount, 0) };
}
