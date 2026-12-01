// Implements: SET-001, SET-002, DATA-007
import { parseHHmm } from './time.ts';
import type { SettingsRecord } from './types.ts';

export type SettingsError = 'invalid-time' | 'invalid-order' | 'invalid-enabled';

/**
 * Morning reminder, evening reminder and missed cutoff are HH:mm in IST with morning reminder < evening reminder <= missed cutoff
 * (SET-001). The reminders switch is on or off for everyone (SET-002).
 */
// @req SET-001, SET-002
export function validateSettings(input: unknown): { ok: true; value: SettingsRecord } | { ok: false; code: SettingsError } {
  const s = (input ?? {}) as Record<string, unknown>;
  const morning = typeof s.morningReminder === 'string' ? parseHHmm(s.morningReminder) : null;
  const evening = typeof s.eveningReminder === 'string' ? parseHHmm(s.eveningReminder) : null;
  const cutoff = typeof s.missedCutoff === 'string' ? parseHHmm(s.missedCutoff) : null;
  if (morning === null || evening === null || cutoff === null) return { ok: false, code: 'invalid-time' };
  if (!(morning < evening && evening <= cutoff)) return { ok: false, code: 'invalid-order' };
  if (typeof s.remindersEnabled !== 'boolean') return { ok: false, code: 'invalid-enabled' };
  return {
    ok: true,
    value: { morningReminder: s.morningReminder as string, eveningReminder: s.eveningReminder as string, missedCutoff: s.missedCutoff as string, remindersEnabled: s.remindersEnabled },
  };
}
