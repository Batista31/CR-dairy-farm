// Verifies: NTF-010, I18N-003, I18N-004, I18N-005
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { MESSAGE_KINDS, formatDate, formatLitersText, renderMessage, slotName } from '../src/domain/messages.ts';

const PARAMS = { name: 'Ravi', shop: 'Milk', date: '12 Jan 2026', slot: 'Morning', before: '10.0 L', after: '12.0 L', count: 3, list: 'A, B', reason: 'Because', liters: '5.0 L', note: 'Note' };
const TELUGU = /[ఀ-౿]/;

// @verifies NTF-010, I18N-003
test('every message exists in English and Telugu, fully filled in', () => {
  assert.equal(MESSAGE_KINDS.length, 13);
  for (const kind of MESSAGE_KINDS) {
    for (const lang of ['en', 'te'] as const) {
      const m = renderMessage(kind, lang, PARAMS);
      assert.ok(m.title.length > 0 && m.body.length > 0, `${kind}/${lang}`);
      assert.doesNotMatch(m.title + m.body, /\{|\}/, `${kind}/${lang} has an unfilled placeholder`);
      if (lang === 'te') assert.match(m.title, TELUGU, `${kind} title is not Telugu`);
    }
  }
});

// @verifies NTF-010
test('a Telugu-preference vendor receives the reminder in Telugu', () => {
  assert.match(renderMessage('reminder_evening', 'te').body, TELUGU);
  assert.equal(renderMessage('reminder_evening', 'en').body, "Please log today's evening milk.");
});

// @verifies I18N-005
test('names and reasons are inserted exactly as typed, in any script', () => {
  const m = renderMessage('new_signup', 'en', { name: 'రవి కుమార్', shop: 'రవి పాల కేంద్రం' });
  assert.equal(m.body, 'రవి కుమార్ (రవి పాల కేంద్రం) is waiting for approval.');
  assert.equal(renderMessage('account_rejected', 'te', { reason: 'Address unclear' }).body, 'కారణం: Address unclear');
});

// @verifies I18N-004
test('dates keep Western digits with the month name in the recipient\'s language; liters show one decimal', () => {
  assert.equal(formatDate('en', '2026-01-12'), '12 Jan 2026');
  assert.equal(formatDate('te', '2026-01-12'), '12 జనవరి 2026');
  assert.equal(formatLitersText(12.5), '12.5 L');
  assert.equal(slotName('te', 'evening'), 'సాయంత్రం');
  assert.equal(slotName('en', 'extra1'), 'Extra 1');
});

// @verifies NTF-007
test('a deactivation without a reason still reads cleanly', () => {
  assert.equal(renderMessage('account_deactivated', 'en', { reason: '' }).body, 'Your account was deactivated.');
});
