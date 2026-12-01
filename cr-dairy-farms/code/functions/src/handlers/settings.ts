// Implements: SET-001, SET-002, SET-003, SET-005, NTF-002, NTF-005, VMG-007
import { onCall } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { db } from '../firebase.ts';
import { validateSettings } from '../domain/settings.ts';
import { invalid, requireAdmin } from '../guards.ts';
import { writeAudit } from '../audit.ts';
import { runScheduler } from '../scheduler.ts';
import { settingsFromDoc } from '../store/mappers.ts';

/** Admin only: reminder times, missed cutoff and the reminders switch; every change is audited (SET-001, SET-002, SET-005). */
// @req SET-001, SET-002, SET-005, VMG-007
export const updateSettings = onCall(async (req) => {
  requireAdmin(req);
  const parsed = validateSettings(req.data);
  if (!parsed.ok) throw invalid(parsed.code);
  const ref = db().doc('settings/app');
  const before = settingsFromDoc((await ref.get()).data());
  const changed = (Object.keys(parsed.value) as (keyof typeof before)[]).some((k) => before[k] !== parsed.value[k]);
  await ref.set(parsed.value);
  if (changed) await writeAudit({ action: 'change_settings', targetType: 'settings', targetId: 'app', vendorId: null, before, after: parsed.value });
  return { ok: true, changed };
});

/** Every 15 minutes (IST): reminders and the missed digest that are due, using the current settings (SET-003). */
// @req NTF-002, NTF-005, SET-003
export const scheduledReminders = onSchedule({ schedule: 'every 15 minutes', timeZone: 'Asia/Kolkata' }, async () => {
  await runScheduler(Date.now());
});

/**
 * Admin only: run the check now. In the emulator a `nowMs` can be given to test a time of day; elsewhere the real time is used.
 * Safe to call at any time because every message has a once-per-day marker (DATA-014).
 */
// @req NTF-002, NTF-005, DATA-014
export const runSchedulerNow = onCall(async (req) => {
  requireAdmin(req);
  const asked = (req.data as { nowMs?: unknown } | null)?.nowMs;
  const nowMs = process.env.FUNCTIONS_EMULATOR === 'true' && typeof asked === 'number' ? asked : Date.now();
  return runScheduler(nowMs);
});
