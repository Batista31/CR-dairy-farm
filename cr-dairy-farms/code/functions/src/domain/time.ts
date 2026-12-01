// Implements: GEN-006, GEN-007, LOG-001, LOG-008
// IST (Asia/Kolkata) date, month and entry-id rules shared by all Cloud Functions.
// Dart twin: code/app/lib/core/ist.dart (both are tested against code/contract/vectors/time.json).

export type Slot = 'morning' | 'evening' | 'extra1' | 'extra2';
export const SLOTS: readonly Slot[] = ['morning', 'evening', 'extra1', 'extra2'];

const IST_OFFSET_MS = 330 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

// @req GEN-006
function pad(n: number, w = 2): string {
  return String(n).padStart(w, '0');
}

// @req GEN-006
export function istParts(ms: number): { y: number; m: number; d: number; hh: number; mm: number } {
  const t = new Date(ms + IST_OFFSET_MS);
  return { y: t.getUTCFullYear(), m: t.getUTCMonth() + 1, d: t.getUTCDate(), hh: t.getUTCHours(), mm: t.getUTCMinutes() };
}

// @req GEN-006
export function businessDate(ms: number): string {
  const p = istParts(ms);
  return `${pad(p.y, 4)}-${pad(p.m)}-${pad(p.d)}`;
}

// @req GEN-007
export function monthKey(ms: number): string {
  return businessDate(ms).slice(0, 7);
}

// @req GEN-007
export function monthOfDate(date: string): string {
  return date.slice(0, 7);
}

// @req GEN-006
export function istHHmm(ms: number): string {
  const p = istParts(ms);
  return `${pad(p.hh)}:${pad(p.mm)}`;
}

// @req GEN-006
export function istMinutesOfDay(ms: number): number {
  const p = istParts(ms);
  return p.hh * 60 + p.mm;
}

// @req SET-001
export function parseHHmm(text: string): number | null {
  const m = /^([01]\d|2[0-3]):([0-5]\d)$/.exec(text);
  return m ? Number(m[1]) * 60 + Number(m[2]) : null;
}

// @req GEN-007
export function isCurrentMonth(entryMonth: string, nowMs: number): boolean {
  return entryMonth === monthKey(nowMs);
}

// @req GEN-006
export function startOfIstDayMs(date: string): number {
  const [y, m, d] = date.split('-').map(Number);
  return Date.UTC(y, m - 1, d) - IST_OFFSET_MS;
}

// @req GEN-006
export function addDays(date: string, days: number): string {
  return businessDate(startOfIstDayMs(date) + days * DAY_MS + 60_000);
}

// @req GEN-007
export function daysInMonth(month: string): number {
  const [y, m] = month.split('-').map(Number);
  return new Date(Date.UTC(y, m, 0)).getUTCDate();
}

// @req GEN-007
export function previousMonths(month: string, count: number): string[] {
  const [y, m] = month.split('-').map(Number);
  const out: string[] = [];
  for (let i = 0; i < count; i++) {
    const idx = y * 12 + (m - 1) - i;
    out.push(`${pad(Math.floor(idx / 12), 4)}-${pad((idx % 12) + 1)}`);
  }
  return out;
}

// @req LOG-008
export function entryId(vendorId: string, date: string, slot: Slot): string {
  return `${vendorId}_${date.replaceAll('-', '')}_${slot}`;
}

/** True for a real calendar date written yyyy-MM-dd (30 February is not). */
// @req GEN-006
export function isRealDate(date: unknown): date is string {
  if (typeof date !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(date)) return false;
  const [y, m, d] = date.split('-').map(Number);
  const t = new Date(Date.UTC(y, m - 1, d));
  return t.getUTCFullYear() === y && t.getUTCMonth() === m - 1 && t.getUTCDate() === d;
}

// @req LOG-001
export function isSlot(value: unknown): value is Slot {
  return typeof value === 'string' && (SLOTS as readonly string[]).includes(value);
}
