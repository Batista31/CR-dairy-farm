// Implements: NTF-010, I18N-003, I18N-004, I18N-005
// Push-notification and alert texts in the recipient's language. Dart UI texts live in code/app/assets/l10n.
import type { Language } from './types.ts';
import type { Slot } from './time.ts';

export type MessageKind =
  | 'new_signup'
  | 'vendor_edit'
  | 'missed_digest'
  | 'sync_conflict'
  | 'account_approved'
  | 'account_rejected'
  | 'account_deactivated'
  | 'account_reactivated'
  | 'entry_admin_created'
  | 'entry_admin_edited'
  | 'entry_admin_voided'
  | 'reminder_morning'
  | 'reminder_evening';

export type Params = Record<string, string | number>;

const TEXT: Record<MessageKind, Record<Language, { title: string; body: string }>> = {
  new_signup: {
    en: { title: 'New vendor sign-up', body: '{name} ({shop}) is waiting for approval.' },
    te: { title: 'కొత్త విక్రేత నమోదు', body: '{name} ({shop}) ఆమోదం కోసం వేచి ఉన్నారు.' },
  },
  vendor_edit: {
    en: { title: 'Vendor edited an entry', body: '{name}: {date} {slot} changed from {before} to {after}.' },
    te: { title: 'విక్రేత నమోదును సవరించారు', body: '{name}: {date} {slot} {before} నుండి {after} కి మార్చబడింది.' },
  },
  missed_digest: {
    en: { title: 'Missed deliveries', body: '{count} not logged on {date}: {list}' },
    te: { title: 'నమోదు కాని డెలివరీలు', body: '{date} న {count} నమోదు కాలేదు: {list}' },
  },
  sync_conflict: {
    en: { title: 'Upload conflict', body: '{name}: {date} {slot} was already logged, so a second upload was kept aside.' },
    te: { title: 'అప్‌లోడ్ వివాదం', body: '{name}: {date} {slot} ఇప్పటికే నమోదైంది, కాబట్టి రెండవ అప్‌లోడ్ పక్కన ఉంచబడింది.' },
  },
  account_approved: {
    en: { title: 'Account approved', body: 'You can now log your milk deliveries.' },
    te: { title: 'ఖాతా ఆమోదించబడింది', body: 'ఇప్పుడు మీరు పాల డెలివరీలను నమోదు చేయవచ్చు.' },
  },
  account_rejected: {
    en: { title: 'Sign-up rejected', body: 'Reason: {reason}' },
    te: { title: 'నమోదు తిరస్కరించబడింది', body: 'కారణం: {reason}' },
  },
  account_deactivated: {
    en: { title: 'Account deactivated', body: 'Your account was deactivated. {reason}' },
    te: { title: 'ఖాతా నిలిపివేయబడింది', body: 'మీ ఖాతా నిలిపివేయబడింది. {reason}' },
  },
  account_reactivated: {
    en: { title: 'Account reactivated', body: 'You can log deliveries again.' },
    te: { title: 'ఖాతా మళ్లీ ప్రారంభమైంది', body: 'మీరు మళ్లీ డెలివరీలను నమోదు చేయవచ్చు.' },
  },
  entry_admin_created: {
    en: { title: 'Entry added by admin', body: '{date} {slot}: {liters}. {note}' },
    te: { title: 'అడ్మిన్ నమోదు జోడించారు', body: '{date} {slot}: {liters}. {note}' },
  },
  entry_admin_edited: {
    en: { title: 'Entry changed by admin', body: '{date} {slot}: {before} to {after}. Reason: {reason}' },
    te: { title: 'అడ్మిన్ నమోదును మార్చారు', body: '{date} {slot}: {before} నుండి {after}. కారణం: {reason}' },
  },
  entry_admin_voided: {
    en: { title: 'Entry cancelled by admin', body: '{date} {slot} was cancelled. Reason: {reason}' },
    te: { title: 'అడ్మిన్ నమోదును రద్దు చేశారు', body: '{date} {slot} రద్దు చేయబడింది. కారణం: {reason}' },
  },
  reminder_morning: {
    en: { title: 'Morning delivery', body: "Please log today's morning milk." },
    te: { title: 'ఉదయం డెలివరీ', body: 'దయచేసి ఈ రోజు ఉదయం పాలను నమోదు చేయండి.' },
  },
  reminder_evening: {
    en: { title: 'Evening delivery', body: "Please log today's evening milk." },
    te: { title: 'సాయంత్రం డెలివరీ', body: 'దయచేసి ఈ రోజు సాయంత్రం పాలను నమోదు చేయండి.' },
  },
};

export const MESSAGE_KINDS = Object.keys(TEXT) as MessageKind[];

const SLOT_NAMES: Record<Language, Record<Slot, string>> = {
  en: { morning: 'Morning', evening: 'Evening', extra1: 'Extra 1', extra2: 'Extra 2' },
  te: { morning: 'ఉదయం', evening: 'సాయంత్రం', extra1: 'అదనపు 1', extra2: 'అదనపు 2' },
};
const MONTHS_EN = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const MONTHS_TE = ['జనవరి', 'ఫిబ్రవరి', 'మార్చి', 'ఏప్రిల్', 'మే', 'జూన్', 'జూలై', 'ఆగస్టు', 'సెప్టెంబర్', 'అక్టోబర్', 'నవంబర్', 'డిసెంబర్'];

// @req NTF-010
export function slotName(lang: Language, slot: Slot): string {
  return SLOT_NAMES[lang][slot];
}

/** "12 Jan 2026" with Western digits and a month name in the recipient's language (I18N-004). */
// @req I18N-004
export function formatDate(lang: Language, date: string): string {
  const [y, m, d] = date.split('-').map(Number);
  return `${d} ${(lang === 'te' ? MONTHS_TE : MONTHS_EN)[m - 1]} ${y}`;
}

// @req I18N-004
export function formatLitersText(value: number): string {
  return `${value.toFixed(1)} L`;
}

/**
 * Fills the template for the recipient's language. Values such as names, reasons and notes are inserted exactly as the
 * user typed them, in any script (I18N-005).
 */
// @req NTF-010, I18N-003, I18N-005
export function renderMessage(kind: MessageKind, lang: Language, params: Params = {}): { title: string; body: string } {
  const t = TEXT[kind][lang] ?? TEXT[kind].en;
  const fill = (s: string) => s.replace(/\{(\w+)\}/g, (_, k: string) => String(params[k] ?? '')).replace(/\s+/g, ' ').trim();
  return { title: fill(t.title), body: fill(t.body) };
}
