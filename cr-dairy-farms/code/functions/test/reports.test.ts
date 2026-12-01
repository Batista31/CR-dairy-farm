// Verifies: RPT-001, RPT-002, RPT-003, RPT-004, RPT-005, RPT-006, PRC-003, GEN-001
import { test } from 'node:test';
import assert from 'node:assert/strict';
import ExcelJS from 'exceljs';
import pdfParse from 'pdf-parse/lib/pdf-parse.js';
import { fileSlug, monthlyReport, monthLabel, vendorReport, type MonthlyRow } from '../src/domain/reports.ts';
import { renderPdf, scriptRuns } from '../src/reports/pdf.ts';
import { renderXlsx } from '../src/reports/xlsx.ts';

const NOW = Date.parse('2026-12-15T09:05:00Z'); // 15 Dec 2026, 14:35 IST
const rows: MonthlyRow[] = [
  { name: 'Suresh', shop: 'Sai Tea Stall', liters: 100.5, daysLogged: 10, entryCount: 20, amount: 5025 },
  { name: 'Anita Rao', shop: 'Anita Dairy', liters: 200, daysLogged: 15, entryCount: 30, amount: 10000 },
  { name: 'Nobody', shop: 'No entries', liters: 0, daysLogged: 0, entryCount: 0, amount: null },
];

// @verifies RPT-001
test('the monthly summary lists vendors with entries, sorted by name, with a grand total that matches the rows', () => {
  const r = monthlyReport({ month: '2026-12', lang: 'en', rows, nowMs: NOW });
  assert.deepEqual(r.rows.map((x) => x[0]), ['Anita Rao', 'Suresh']);
  assert.deepEqual(r.rows[0], ['Anita Rao', 'Anita Dairy', 200, 15, 30, 10000]);
  assert.deepEqual(r.total, ['Total', '', 300.5, null, 50, 15025]);
});

// @verifies RPT-001, PRC-003
test('amounts appear only where the month is fully priced; the grand amount only when every row has one', () => {
  const mixed = monthlyReport({ month: '2026-12', lang: 'en', rows: [rows[0], { ...rows[1], amount: null }], nowMs: NOW });
  assert.deepEqual(mixed.rows.map((x) => x[5]), [null, 5025]);
  assert.equal(mixed.total![5], null);
  const none = monthlyReport({ month: '2026-12', lang: 'en', rows: rows.map((r) => ({ ...r, amount: null })), nowMs: NOW });
  assert.ok(none.rows.every((x) => x[5] === null));
});

// @verifies RPT-004, GEN-001
test('every report is headed "CR Dairy Farms", the report type, the month and the time it was made (IST)', () => {
  const r = monthlyReport({ month: '2026-12', lang: 'en', rows, nowMs: NOW });
  assert.deepEqual([r.appName, r.title, r.month, r.generated], ['CR Dairy Farms', 'Monthly summary', 'Dec 2026', '15 Dec 2026 14:35 IST']);
  const te = monthlyReport({ month: '2026-12', lang: 'te', rows, nowMs: NOW });
  assert.deepEqual([te.appName, te.month, te.title], ['CR Dairy Farms', 'డిసెంబర్ 2026', 'నెలవారీ సారాంశం']);
  assert.equal(monthLabel('en', '2027-01'), 'Jan 2027');
});

const entries = [
  { date: '2026-12-01', slot: 'morning' as const, liters: 10, status: 'active' as const, flags: [] },
  { date: '2026-12-01', slot: 'evening' as const, liters: 5.5, status: 'active' as const, flags: ['edited' as const] },
  { date: '2026-12-02', slot: 'morning' as const, liters: 7, status: 'active' as const, flags: ['admin_entered' as const] },
  { date: '2026-12-02', slot: 'evening' as const, liters: 99, status: 'voided' as const, flags: [] },
  { date: '2026-12-03', slot: 'extra1' as const, liters: 2.5, status: 'active' as const, flags: ['edited' as const, 'admin_entered' as const] },
];
const vendor = { id: 'vendor-id-001', name: 'Ravi Kumar', shop: 'Ravi Milk Centre' };

// @verifies RPT-002
test('the vendor report is day by day with liters per slot, day totals, marks and the month total; voided entries are left out', () => {
  const r = vendorReport({ month: '2026-12', lang: 'en', vendor, entries, nowMs: NOW, amount: null });
  assert.equal(r.rows.length, 15, 'every day up to today (15 Dec)');
  assert.deepEqual(r.rows[0], ['1 Dec 2026', 10, 5.5, null, null, 15.5, '*']);
  assert.deepEqual(r.rows[1], ['2 Dec 2026', 7, null, null, null, 7, 'A']);
  assert.deepEqual(r.rows[2], ['3 Dec 2026', null, null, 2.5, null, 2.5, '* A']);
  assert.deepEqual(r.rows[3], ['4 Dec 2026', null, null, null, null, null, '']);
  assert.deepEqual(r.total, ['Month total', 17, 5.5, 2.5, null, 25, '']);
  assert.deepEqual(r.lines, ['Ravi Kumar', 'Ravi Milk Centre']);
});

// @verifies RPT-002, PRC-003
test('the vendor report shows the amount only when there is one', () => {
  assert.equal(vendorReport({ month: '2026-12', lang: 'en', vendor, entries, nowMs: NOW, amount: 1250 }).total!.at(-1), '₹1250.00');
  assert.equal(vendorReport({ month: '2026-12', lang: 'en', vendor, entries, nowMs: NOW, amount: null }).total!.at(-1), '');
});

// @verifies RPT-002
test('a past month lists all its days; a future month none', () => {
  assert.equal(vendorReport({ month: '2026-11', lang: 'en', vendor, entries: [], nowMs: NOW, amount: null }).rows.length, 30);
  assert.equal(vendorReport({ month: '2027-01', lang: 'en', vendor, entries: [], nowMs: NOW, amount: null }).rows.length, 0);
});

// @verifies RPT-005
test('file names are CRDairy_<type>_<yyyy-MM>[_<vendor>]', () => {
  assert.equal(monthlyReport({ month: '2026-12', lang: 'en', rows, nowMs: NOW }).fileName, 'CRDairy_Monthly_2026-12');
  assert.equal(vendorReport({ month: '2026-12', lang: 'en', vendor, entries, nowMs: NOW, amount: null }).fileName, 'CRDairy_Vendor_2026-12_ravi-kumar');
  assert.equal(fileSlug('రవి కుమార్', 'abcdef123456'), 'abcdef12', 'a Telugu name falls back to the vendor id');
  assert.equal(fileSlug("O'Neil & Sons!", 'x'), 'o-neil-sons');
});

// @verifies RPT-003
test('Excel: liters and amounts are real numbers, with formats, a header and a total row', async () => {
  const buffer = await renderXlsx(monthlyReport({ month: '2026-12', lang: 'en', rows, nowMs: NOW }));
  const wb = new ExcelJS.Workbook();
  await wb.xlsx.load(buffer as unknown as ExcelJS.Buffer);
  const ws = wb.worksheets[0];
  assert.equal(ws.getRow(1).getCell(1).value, 'CR Dairy Farms');
  assert.match(String(ws.getRow(2).getCell(1).value), /Monthly summary - Dec 2026/);
  const header = ws.getRow(5).values as unknown[];
  assert.deepEqual(header.slice(1), ['Vendor', 'Shop', 'Liters', 'Days logged', 'Entries', 'Amount (₹)']);
  const first = ws.getRow(6);
  assert.deepEqual([first.getCell(1).value, typeof first.getCell(3).value, first.getCell(3).value, first.getCell(3).numFmt, first.getCell(6).numFmt], ['Anita Rao', 'number', 200, '0.0', '#,##0.00']);
  assert.equal(typeof first.getCell(6).value, 'number');
  const total = ws.getRow(8);
  assert.deepEqual([total.getCell(1).value, total.getCell(3).value, total.getCell(5).value, total.getCell(6).value], ['Total', 300.5, 50, 15025]);
});

// @verifies RPT-003, RPT-006
test('Excel keeps Telugu text exactly as written', async () => {
  const te = monthlyReport({ month: '2026-12', lang: 'te', rows: [{ ...rows[0], name: 'రవి కుమార్', shop: 'రవి పాల కేంద్రం' }], nowMs: NOW });
  const wb = new ExcelJS.Workbook();
  await wb.xlsx.load((await renderXlsx(te)) as unknown as ExcelJS.Buffer);
  const ws = wb.worksheets[0];
  assert.equal(ws.getRow(6).getCell(1).value, 'రవి కుమార్');
  assert.equal(ws.getRow(5).getCell(1).value, 'విక్రేత');
});

// @verifies RPT-003, RPT-004
test('PDF: a real A4 PDF with the app name, title and month on the first page, and the vendors in it', async () => {
  const pdf = await renderPdf(monthlyReport({ month: '2026-12', lang: 'en', rows, nowMs: NOW }));
  assert.equal(pdf.subarray(0, 5).toString(), '%PDF-');
  const parsed = await pdfParse(pdf);
  assert.equal(parsed.numpages, 1);
  for (const text of ['CR Dairy Farms', 'Monthly summary', 'Dec 2026', 'Anita Rao', 'Suresh', 'Total', '300.5', '15,025.00']) assert.ok(parsed.text.includes(text), text);
  assert.match(pdf.toString('latin1'), /\/MediaBox \[\s*0 0 595\.28 841\.89\s*\]/, 'A4 portrait');
});

// @verifies RPT-003
test('PDF: 60 vendors run over several pages, each page has the header and a page number', async () => {
  const many: MonthlyRow[] = Array.from({ length: 60 }, (_, i) => ({ name: `Vendor ${String(i + 1).padStart(2, '0')}`, shop: `Shop ${i + 1}`, liters: i + 0.5, daysLogged: 20, entryCount: 40, amount: null }));
  const pdf = await renderPdf(monthlyReport({ month: '2026-12', lang: 'en', rows: many, nowMs: NOW }));
  const parsed = await pdfParse(pdf);
  assert.ok(parsed.numpages >= 2 && parsed.numpages <= 4, `pages: ${parsed.numpages}`);
  assert.equal((parsed.text.match(/CR Dairy Farms/g) ?? []).length, parsed.numpages);
  assert.ok(parsed.text.includes('Vendor 01') && parsed.text.includes('Vendor 60'));
  assert.ok(parsed.text.includes(`${parsed.numpages} / ${parsed.numpages}`));
});

// @verifies RPT-006
test('PDF: Telugu text is drawn with an embedded Telugu font, so it does not depend on the phone\'s fonts', async () => {
  const te = monthlyReport({ month: '2026-12', lang: 'te', rows: [{ ...rows[0], name: 'రవి కుమార్', shop: 'Ravi పాల కేంద్రం' }], nowMs: NOW });
  const pdf = await renderPdf(te);
  const raw = pdf.toString('latin1');
  assert.match(raw, /NotoSansTelugu/i, 'the Telugu font is embedded');
  assert.match(raw, /NotoSans(?!Telugu)/i, 'the Latin font is embedded too');
  const parsed = await pdfParse(pdf);
  assert.ok(parsed.text.includes('CR Dairy Farms'));
  assert.ok(parsed.text.includes('Ravi'));
});

// @verifies RPT-006
test('mixed text is split into runs so each uses the font that has its letters; the rupee sign gets the extended Latin font', () => {
  assert.deepEqual(scriptRuns('Ravi'), [{ text: 'Ravi', face: 'latin' }]);
  assert.deepEqual(scriptRuns('రవి కుమార్'), [{ text: 'రవి కుమార్', face: 'telugu' }]);
  assert.deepEqual(scriptRuns('Ravi రవి Sons'), [{ text: 'Ravi ', face: 'latin' }, { text: 'రవి ', face: 'telugu' }, { text: 'Sons', face: 'latin' }]);
  assert.deepEqual(scriptRuns('Amount (₹)'), [{ text: 'Amount (', face: 'latin' }, { text: '₹', face: 'ext' }, { text: ')', face: 'latin' }]);
  assert.deepEqual(scriptRuns(''), []);
});

// @verifies RPT-003, RPT-006
test('PDF: the rupee sign in the Amount header is really drawn (not an empty box) in English and in Telugu', async () => {
  for (const lang of ['en', 'te'] as const) {
    const pdf = await renderPdf(monthlyReport({ month: '2026-12', lang, rows, nowMs: NOW }));
    const parsed = await pdfParse(pdf);
    assert.ok(parsed.text.includes('₹'), lang);
    assert.match(pdf.toString('latin1'), /NotoSans/i);
  }
});
