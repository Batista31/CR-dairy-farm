// Implements: RPT-001, RPT-002, RPT-004, RPT-005, RPT-006, PRC-003, GEN-001, GEN-005
// The content of the two admin reports (monthly summary, one vendor's month), independent of the file format.
// Voided entries are never included; money appears only where the month is fully priced (PRC-003).
import { sumLiters } from './liters.ts';
import { formatDate, slotName } from './messages.ts';
import { businessDate, daysInMonth, istHHmm, type Slot } from './time.ts';
import type { EntryRecord, Language } from './types.ts';

export type ColumnKind = 'text' | 'liters' | 'int' | 'money';
export type CellValue = string | number | null;

export interface ReportDoc {
  /** Always "CR Dairy Farms" (GEN-001, RPT-004). */
  appName: string;
  title: string;
  month: string;
  /** Extra header lines such as the vendor's name and shop. */
  lines: string[];
  generated: string;
  headers: string[];
  kinds: ColumnKind[];
  /** Relative column widths for the PDF. */
  weights: number[];
  rows: CellValue[][];
  total: CellValue[] | null;
  legend: string | null;
  /** File name without extension (RPT-005). */
  fileName: string;
}

const T = {
  en: {
    monthly: 'Monthly summary', vendor: 'Vendor delivery report', month: 'Month', generated: 'Generated',
    vendorCol: 'Vendor', shop: 'Shop', liters: 'Liters', days: 'Days logged', entries: 'Entries', amount: 'Amount (₹)', total: 'Total',
    date: 'Date', dayTotal: 'Day total', notes: 'Notes', legend: '* edited by the vendor or admin   A entered by admin', monthTotal: 'Month total',
  },
  te: {
    monthly: 'నెలవారీ సారాంశం', vendor: 'విక్రేత డెలివరీ నివేదిక', month: 'నెల', generated: 'తయారైన సమయం',
    vendorCol: 'విక్రేత', shop: 'దుకాణం', liters: 'లీటర్లు', days: 'నమోదైన రోజులు', entries: 'నమోదులు', amount: 'మొత్తం (₹)', total: 'మొత్తం',
    date: 'తేదీ', dayTotal: 'రోజు మొత్తం', notes: 'గమనికలు', legend: '* విక్రేత లేదా అడ్మిన్ సవరించారు   A అడ్మిన్ నమోదు చేశారు', monthTotal: 'నెల మొత్తం',
  },
} as const;

const MONTHS_EN = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const MONTHS_TE = ['జనవరి', 'ఫిబ్రవరి', 'మార్చి', 'ఏప్రిల్', 'మే', 'జూన్', 'జూలై', 'ఆగస్టు', 'సెప్టెంబర్', 'అక్టోబర్', 'నవంబర్', 'డిసెంబర్'];

/** "Dec 2026" / "డిసెంబర్ 2026". */
// @req RPT-004, RPT-006
export function monthLabel(lang: Language, month: string): string {
  const [y, m] = month.split('-').map(Number);
  return `${(lang === 'te' ? MONTHS_TE : MONTHS_EN)[m - 1]} ${y}`;
}

// @req RPT-004
export function generatedLabel(lang: Language, nowMs: number): string {
  return `${formatDate(lang, businessDate(nowMs))} ${istHHmm(nowMs)} IST`;
}

/** Letters and digits of the name for a file name, or the vendor id when the name has none (for example Telugu). */
// @req RPT-005
export function fileSlug(name: string, vendorId: string): string {
  const slug = name.normalize('NFKD').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '');
  return slug.length >= 2 ? slug.slice(0, 30) : vendorId.slice(0, 8);
}

export interface MonthlyRow {
  name: string;
  shop: string;
  liters: number;
  daysLogged: number;
  entryCount: number;
  /** Null unless every entry of the month has a rate (PRC-003). */
  amount: number | null;
}

/** Every vendor with entries in the month, with their liters, days, entries and (where allowed) amount, plus a grand total (RPT-001). */
// @req RPT-001, RPT-004, RPT-005, PRC-003
export function monthlyReport(input: { month: string; lang: Language; rows: readonly MonthlyRow[]; nowMs: number }): ReportDoc {
  const t = T[input.lang];
  const rows = input.rows.filter((r) => r.entryCount > 0).sort((a, b) => a.name.localeCompare(b.name, undefined, { sensitivity: 'base' }));
  const allPriced = rows.length > 0 && rows.every((r) => r.amount !== null);
  return {
    appName: 'CR Dairy Farms',
    title: t.monthly,
    month: monthLabel(input.lang, input.month),
    lines: [],
    generated: generatedLabel(input.lang, input.nowMs),
    headers: [t.vendorCol, t.shop, t.liters, t.days, t.entries, t.amount],
    kinds: ['text', 'text', 'liters', 'int', 'int', 'money'],
    weights: [3, 3, 1.4, 1.2, 1.1, 1.6],
    rows: rows.map((r) => [r.name, r.shop, r.liters, r.daysLogged, r.entryCount, r.amount]),
    total: [t.total, '', sumLiters(rows.map((r) => r.liters)), null, rows.reduce((n, r) => n + r.entryCount, 0), allPriced ? Math.round(rows.reduce((s, r) => s + (r.amount ?? 0), 0) * 100) / 100 : null],
    legend: null,
    fileName: `CRDairy_Monthly_${input.month}`,
  };
}

const SLOT_COLUMNS: readonly Slot[] = ['morning', 'evening', 'extra1', 'extra2'];

/**
 * One vendor and month, day by day: liters per slot, the day total, and a note column with "*" for an edited entry and "A" for one
 * entered by the admin; the month total at the end (RPT-002). Every day up to today is listed.
 */
// @req RPT-002, RPT-004, RPT-005, PRC-003
export function vendorReport(input: {
  month: string;
  lang: Language;
  vendor: { id: string; name: string; shop: string };
  entries: readonly Pick<EntryRecord, 'date' | 'slot' | 'liters' | 'status' | 'flags'>[];
  nowMs: number;
  amount: number | null;
}): ReportDoc {
  const t = T[input.lang];
  const today = businessDate(input.nowMs);
  const last = input.month === today.slice(0, 7) ? Number(today.slice(8)) : input.month < today.slice(0, 7) ? daysInMonth(input.month) : 0;
  const live = input.entries.filter((e) => e.status === 'active');
  const rows: CellValue[][] = [];
  const slotTotals = SLOT_COLUMNS.map(() => [] as number[]);
  const dayTotals: number[] = [];
  for (let day = 1; day <= last; day++) {
    const date = `${input.month}-${String(day).padStart(2, '0')}`;
    const ofDay = live.filter((e) => e.date === date);
    const cells = SLOT_COLUMNS.map((s, i) => {
      const e = ofDay.find((x) => x.slot === s);
      if (e) slotTotals[i].push(e.liters);
      return e ? e.liters : null;
    });
    const total = sumLiters(ofDay.map((e) => e.liters));
    dayTotals.push(total);
    const marks = [ofDay.some((e) => e.flags.includes('edited')) ? '*' : '', ofDay.some((e) => e.flags.includes('admin_entered')) ? 'A' : ''].filter(Boolean).join(' ');
    rows.push([formatDate(input.lang, date), ...cells, ofDay.length ? total : null, marks]);
  }
  return {
    appName: 'CR Dairy Farms',
    title: t.vendor,
    month: monthLabel(input.lang, input.month),
    lines: [input.vendor.name, input.vendor.shop].filter((x) => x !== ''),
    generated: generatedLabel(input.lang, input.nowMs),
    headers: [t.date, slotName(input.lang, 'morning'), slotName(input.lang, 'evening'), slotName(input.lang, 'extra1'), slotName(input.lang, 'extra2'), t.dayTotal, t.notes],
    kinds: ['text', 'liters', 'liters', 'liters', 'liters', 'liters', 'text'],
    weights: [2.4, 1.3, 1.3, 1.3, 1.3, 1.5, 1.2],
    rows,
    total: [t.monthTotal, ...slotTotals.map((s) => (s.length ? sumLiters(s) : null)), sumLiters(dayTotals), input.amount === null ? '' : `₹${input.amount.toFixed(2)}`],
    legend: t.legend,
    fileName: `CRDairy_Vendor_${input.month}_${fileSlug(input.vendor.name, input.vendor.id)}`,
  };
}
