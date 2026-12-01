// Verifies: NTF-002, NTF-005, ADB-005, SET-001, SET-002, SET-003, DATA-014
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { missedSlots, planSchedule, type ActiveVendor } from '../src/domain/schedule.ts';
import { validateSettings } from '../src/domain/settings.ts';
import { DEFAULT_SETTINGS, type SettingsRecord } from '../src/domain/types.ts';

const missedVectors = JSON.parse(readFileSync(new URL('../../contract/vectors/missed.json', import.meta.url), 'utf8'));
const ist = (iso: string) => Date.parse(`${iso}+05:30`); // e.g. ist('2026-12-10T09:05:00')
const V: ActiveVendor[] = [{ uid: 'a', name: 'Anita', approvedAtMs: null }, { uid: 'b', name: 'Ravi', approvedAtMs: null }];
const entry = (vendorId: string, slot: 'morning' | 'evening' | 'extra1', date = '2026-12-10', status: 'active' | 'voided' = 'active') => ({ vendorId, slot, status, date });
const plan = (nowMs: number, over: Partial<{ settings: SettingsRecord; entries: ReturnType<typeof entry>[]; sent: string[]; vendors: ActiveVendor[] }> = {}) =>
  planSchedule({ nowMs, settings: over.settings ?? DEFAULT_SETTINGS, vendors: over.vendors ?? V, entries: over.entries ?? [], sent: new Set(over.sent ?? []) });

// @verifies ADB-005
test('missed slots follow the shared vectors (Dart and TypeScript agree)', () => {
  for (const c of missedVectors.cases) {
    const vendors = c.vendors.map((v: any) => ({ uid: v.uid, name: v.uid, approvedAtMs: v.approvedAt ? Date.parse(v.approvedAt) : null }));
    const got = missedSlots(c.date, vendors, c.entries).map((m) => `${m.vendorId}|${m.slot}`);
    assert.deepEqual(got, c.missed, c.name);
  }
});

// @verifies NTF-002
test('the Morning reminder goes at the set time to vendors who have not logged Morning', () => {
  const p = plan(ist('2026-12-10T09:05:00'), { entries: [entry('a', 'morning')] });
  assert.deepEqual(p.reminders, [{ kind: 'reminder_morning', marker: '2026-12-10_morning_reminder', vendorIds: ['b'] }]);
});

// @verifies NTF-002
test('the Evening reminder goes at 20:00 to vendors without an Evening entry; extra slots never count', () => {
  const p = plan(ist('2026-12-10T20:10:00'), { entries: [entry('a', 'evening'), entry('b', 'extra1'), entry('a', 'morning'), entry('b', 'morning')] });
  assert.deepEqual(p.reminders.map((r) => [r.kind, r.vendorIds]), [['reminder_evening', ['b']]]);
});

// @verifies NTF-002
test('nothing is sent before the time, long after it, twice, when switched off, or to a voided-only vendor wrongly', () => {
  assert.deepEqual(plan(ist('2026-12-10T08:59:00')).reminders, []);
  assert.deepEqual(plan(ist('2026-12-10T12:05:00')).reminders, [], 'stale reminders are dropped');
  assert.deepEqual(plan(ist('2026-12-10T09:05:00'), { sent: ['2026-12-10_morning_reminder'] }).reminders, []);
  assert.deepEqual(plan(ist('2026-12-10T09:05:00'), { settings: { ...DEFAULT_SETTINGS, remindersEnabled: false } }).reminders, []);
  const voided = plan(ist('2026-12-10T09:05:00'), { entries: [entry('a', 'morning', '2026-12-10', 'voided')] });
  assert.deepEqual(voided.reminders[0].vendorIds, ['a', 'b'], 'a voided entry does not count as logged');
  assert.deepEqual(plan(ist('2026-12-10T09:05:00'), { vendors: [] }).reminders[0].vendorIds, [], 'the marker is still planned so the day is not rechecked');
});

// @verifies SET-003
test('a changed reminder time applies from the next 15-minute check', () => {
  const earlier: SettingsRecord = { ...DEFAULT_SETTINGS, eveningReminder: '19:00' };
  assert.deepEqual(plan(ist('2026-12-10T18:00:00'), { settings: earlier }).reminders.filter((r) => r.kind === 'reminder_evening'), []);
  for (const t of ['19:00:00', '19:07:00', '19:14:59']) {
    assert.equal(plan(ist(`2026-12-10T${t}`), { settings: earlier }).reminders.filter((r) => r.kind === 'reminder_evening').length, 1, t);
  }
});

// @verifies NTF-005
test('with the default cutoff 23:59 the day\'s digest goes at the first run after midnight, listing what was missed', () => {
  const p = plan(ist('2026-12-11T00:00:00'), { entries: [entry('a', 'morning'), entry('a', 'evening'), entry('b', 'morning')] });
  assert.equal(p.digests.length, 1);
  assert.equal(p.digests[0].marker, '2026-12-10_missed_digest');
  assert.deepEqual(p.digests[0].missed, [{ vendorId: 'b', slot: 'evening' }]);
  assert.deepEqual(plan(ist('2026-12-10T23:50:00')).digests, [], 'not yet due');
});

// @verifies NTF-005, SET-001
test('a custom cutoff sends the digest at that time on the same day, once', () => {
  const settings: SettingsRecord = { ...DEFAULT_SETTINGS, missedCutoff: '20:30' };
  assert.deepEqual(plan(ist('2026-12-10T20:30:00'), { settings }).digests, []);
  const due = plan(ist('2026-12-10T20:45:00'), { settings });
  assert.equal(due.digests[0].marker, '2026-12-10_missed_digest');
  assert.deepEqual(plan(ist('2026-12-10T20:45:00'), { settings, sent: ['2026-12-10_missed_digest'] }).digests, []);
  assert.deepEqual(plan(ist('2026-12-11T03:00:00'), { settings }).digests, [], 'too late to be useful');
});

// @verifies NTF-005
test('a digest with nothing missed is still planned (so a marker is stored) but carries no entries', () => {
  const p = plan(ist('2026-12-11T00:00:00'), { entries: [entry('a', 'morning'), entry('a', 'evening'), entry('b', 'morning'), entry('b', 'evening')] });
  assert.deepEqual(p.digests.map((d) => d.missed), [[]]);
});

// @verifies SET-001, SET-002
test('settings validation: HH:mm times, morning < evening <= cutoff, on/off switch', () => {
  const ok = { morningReminder: '09:00', eveningReminder: '20:00', missedCutoff: '23:59', remindersEnabled: true };
  assert.deepEqual(validateSettings(ok), { ok: true, value: ok });
  assert.deepEqual(validateSettings({ ...ok, eveningReminder: '20:00', missedCutoff: '20:00' }).ok, true, 'cutoff may equal the evening reminder');
  assert.deepEqual(validateSettings({ ...ok, morningReminder: '9:00' }), { ok: false, code: 'invalid-time' });
  assert.deepEqual(validateSettings({ ...ok, missedCutoff: '24:00' }), { ok: false, code: 'invalid-time' });
  assert.deepEqual(validateSettings({ ...ok, morningReminder: '21:00' }), { ok: false, code: 'invalid-order' });
  assert.deepEqual(validateSettings({ ...ok, morningReminder: '20:00' }), { ok: false, code: 'invalid-order' });
  assert.deepEqual(validateSettings({ ...ok, missedCutoff: '19:00' }), { ok: false, code: 'invalid-order' });
  assert.deepEqual(validateSettings({ ...ok, remindersEnabled: 'yes' }), { ok: false, code: 'invalid-enabled' });
  assert.deepEqual(validateSettings(undefined), { ok: false, code: 'invalid-time' });
});
