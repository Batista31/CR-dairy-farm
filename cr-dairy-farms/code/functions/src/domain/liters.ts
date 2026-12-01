// Implements: GEN-005, LOG-004
// Liters parsing, formatting and summing. Dart twin: code/app/lib/core/liters.dart.
// All arithmetic is done in integer tenths of a liter to avoid floating-point drift.

export const MIN_TENTHS = 1; // 0.1 L
export const MAX_TENTHS = 99_999; // 9,999.9 L

export type LitersParse =
  | { ok: true; tenths: number; value: number }
  | { ok: false; error: 'required' | 'format' | 'range' };

// @req LOG-004
export function parseLiters(input: string): LitersParse {
  const text = input.trim();
  if (text === '') return { ok: false, error: 'required' };
  const m = /^(\d*)(?:[.,](\d*))?$/.exec(text);
  if (!m) return { ok: false, error: 'format' };
  const whole = m[1] ?? '';
  const frac = m[2] ?? '';
  if (whole === '' && frac === '') return { ok: false, error: 'format' };
  if (frac.length > 1) return { ok: false, error: 'format' };
  if (whole.length > 5) return { ok: false, error: 'range' };
  const tenths = Number(whole === '' ? '0' : whole) * 10 + Number(frac === '' ? '0' : frac);
  if (tenths < MIN_TENTHS || tenths > MAX_TENTHS) return { ok: false, error: 'range' };
  return { ok: true, tenths, value: tenths / 10 };
}

// @req LOG-004
export function isValidLitersNumber(value: unknown): value is number {
  if (typeof value !== 'number' || !Number.isFinite(value)) return false;
  const tenths = Math.round(value * 10);
  return Math.abs(value * 10 - tenths) < 1e-9 && tenths >= MIN_TENTHS && tenths <= MAX_TENTHS;
}

// @req GEN-005
export function formatLiters(value: number): string {
  return `${value.toFixed(1)} L`;
}

// @req GEN-005
export function roundTenth(value: number): number {
  return Math.round(value * 10) / 10;
}

// @req GEN-005
export function sumLiters(values: readonly number[]): number {
  let tenths = 0;
  for (const v of values) tenths += Math.round(v * 10);
  return tenths / 10;
}
