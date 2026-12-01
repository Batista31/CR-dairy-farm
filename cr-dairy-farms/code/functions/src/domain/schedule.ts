// Implements: NTF-002, NTF-005, ADB-005, SET-003, DATA-014
// What the scheduler (it runs every 15 minutes) should send right now: Morning/Evening reminders and the daily missed digest.
// Dart twin for the missed-slot rule: code/app/lib/core/missed_slots.dart (tested against code/contract/vectors/missed.json).
import { addDays, businessDate, istMinutesOfDay, parseHHmm, startOfIstDayMs, type Slot } from './time.ts';
import type { EntryRecord, SettingsRecord } from './types.ts';

const MINUTE = 60_000;
/** A reminder is only sent within this long after its time; a scheduler that was down for hours does not send stale reminders. */
export const REMINDER_WINDOW_MS = 3 * 60 * MINUTE;
/** The missed digest for a day can still go out for up to 6 hours after the cutoff. */
export const DIGEST_WINDOW_MS = 6 * 60 * MINUTE;

/** Only Morning and Evening are expected from every vendor (A-08). */
export const EXPECTED_SLOTS: readonly Slot[] = ['morning', 'evening'];

export interface ActiveVendor {
  uid: string;
  name: string;
  approvedAtMs: number | null;
}

type DayEntry = Pick<EntryRecord, 'vendorId' | 'slot' | 'status' | 'date'>;

export interface MissedSlot {
  vendorId: string;
  slot: Slot;
}

/**
 * Active vendors whose Morning or Evening has no live entry on [date]. A slot logged later (for example by the admin) stops
 * being missed (ADB-005). Vendors approved after [date] are not expected to have logged for it.
 */
// @req ADB-005, NTF-005
export function missedSlots(date: string, vendors: readonly ActiveVendor[], entries: readonly DayEntry[]): MissedSlot[] {
  const logged = new Set(entries.filter((e) => e.date === date && e.status === 'active').map((e) => `${e.vendorId}|${e.slot}`));
  const out: MissedSlot[] = [];
  for (const v of vendors) {
    if (v.approvedAtMs !== null && businessDate(v.approvedAtMs) > date) continue;
    for (const slot of EXPECTED_SLOTS) if (!logged.has(`${v.uid}|${slot}`)) out.push({ vendorId: v.uid, slot });
  }
  return out;
}

export interface ReminderPlan {
  kind: 'reminder_morning' | 'reminder_evening';
  marker: string;
  vendorIds: string[];
}

export interface DigestPlan {
  marker: string;
  date: string;
  missed: MissedSlot[];
}

export interface SchedulePlan {
  reminders: ReminderPlan[];
  digests: DigestPlan[];
}

/**
 * Decides what is due. Every reminder or digest has a marker (DATA-014) so it goes out once per day however often this runs.
 * A marker is planned even when nobody needs a message, so the day is not examined again.
 */
// @req NTF-002, NTF-005, SET-003, DATA-014, ADB-005
export function planSchedule(input: {
  nowMs: number;
  settings: SettingsRecord;
  vendors: readonly ActiveVendor[];
  entries: readonly DayEntry[];
  sent: ReadonlySet<string>;
}): SchedulePlan {
  const { nowMs, settings, vendors, entries, sent } = input;
  const today = businessDate(nowMs);
  const minutes = istMinutesOfDay(nowMs);
  const reminders: ReminderPlan[] = [];

  if (settings.remindersEnabled) {
    const due: { kind: ReminderPlan['kind']; slot: Slot; at: number }[] = [
      { kind: 'reminder_morning', slot: 'morning', at: parseHHmm(settings.morningReminder) ?? 540 },
      { kind: 'reminder_evening', slot: 'evening', at: parseHHmm(settings.eveningReminder) ?? 1200 },
    ];
    for (const d of due) {
      const marker = `${today}_${d.slot}_reminder`;
      const sinceDueMs = (minutes - d.at) * MINUTE;
      if (sent.has(marker) || sinceDueMs < 0 || sinceDueMs >= REMINDER_WINDOW_MS) continue;
      const logged = new Set(entries.filter((e) => e.date === today && e.status === 'active' && e.slot === d.slot).map((e) => e.vendorId));
      reminders.push({ kind: d.kind, marker, vendorIds: vendors.filter((v) => !logged.has(v.uid)).map((v) => v.uid) });
    }
  }

  // The cutoff "23:59" means "by the end of the day", so that day's digest is due at the first run after midnight.
  const digests: DigestPlan[] = [];
  const cutoff = parseHHmm(settings.missedCutoff) ?? 1439;
  for (const date of [today, addDays(today, -1)]) {
    const marker = `${date}_missed_digest`;
    const dueAt = startOfIstDayMs(date) + (cutoff + 1) * MINUTE;
    if (sent.has(marker) || nowMs < dueAt || nowMs >= dueAt + DIGEST_WINDOW_MS) continue;
    digests.push({ marker, date, missed: missedSlots(date, vendors, entries) });
  }
  return { reminders, digests };
}
