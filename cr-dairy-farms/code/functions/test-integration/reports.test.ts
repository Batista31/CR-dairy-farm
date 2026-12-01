// Verifies: RPT-001, RPT-002, RPT-003, RPT-004, RPT-005, RPT-006, PRC-003, AUTH-004
import { beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import ExcelJS from 'exceljs';
import { adminCaller, adminDb, call, newVendor, photoPath, resetEmulators, todayIst, uploadPhoto } from './harness.ts';

beforeEach(resetEmulators);

const GPS = { lat: 17.4, lng: 78.4, accuracy: 9 };
const month = () => todayIst().slice(0, 7);

async function waitFor<T>(read: () => Promise<T>, ok: (v: T) => boolean, ms = 15_000): Promise<T> {
  const end = Date.now() + ms;
  for (;;) {
    const v = await read();
    if (ok(v) || Date.now() > end) return v;
    await new Promise((r) => setTimeout(r, 250));
  }
}

async function logToday(v: Awaited<ReturnType<typeof newVendor>>, slot: string, liters: number) {
  await uploadPhoto(photoPath(v.uid, todayIst(), slot));
  const r = await call('createEntry', { slot, liters, photoPath: photoPath(v.uid, todayIst(), slot), capturedAtMs: Date.now() - 1000, gps: GPS, clientRequestId: `req-${v.uid}-${slot}-rp`, offline: false }, v);
  assert.ok(r.ok, JSON.stringify(r));
}

const sheetOf = async (result: any) => {
  const wb = new ExcelJS.Workbook();
  await wb.xlsx.load(Buffer.from(result.base64, 'base64') as unknown as ExcelJS.Buffer);
  return wb.worksheets[0];
};

// @verifies AUTH-004
test('only the admin can create reports, and the request is validated', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  const denied = await call('generateReport', { type: 'monthly', month: month(), format: 'pdf' }, v);
  assert.ok(!denied.ok);
  assert.equal(denied.status, 'PERMISSION_DENIED');
  for (const bad of [{ type: 'weekly' }, { format: 'doc' }, { month: '2026-13' }, { month: 'Dec' }]) {
    const r = await call('generateReport', { type: 'monthly', month: month(), format: 'pdf', ...bad }, admin);
    assert.ok(!r.ok, JSON.stringify(bad));
    assert.equal(r.status, 'INVALID_ARGUMENT');
  }
  const noVendor = await call('generateReport', { type: 'vendor', month: month(), format: 'pdf' }, admin);
  assert.ok(!noVendor.ok);
  assert.equal(noVendor.message, 'vendor-required');
});

// @verifies RPT-001, RPT-003, RPT-004, RPT-005
test('the monthly report (Excel and PDF) matches the totals the dashboards show', async () => {
  const admin = await adminCaller();
  const v1 = await newVendor('v1', '+913333333333', 'active');
  const v2 = await newVendor('v2', '+914444444444', 'active');
  await newVendor('v3', '+915555555555', 'active');
  await logToday(v1, 'morning', 12.5);
  await logToday(v1, 'evening', 10);
  await logToday(v2, 'morning', 5.5);
  await waitFor(async () => (await adminDb.doc(`farmMonthly/${month()}`).get()).data(), (d) => d?.liters === 28);
  const xlsx = await call('generateReport', { type: 'monthly', month: month(), format: 'xlsx', lang: 'en' }, admin);
  assert.ok(xlsx.ok, JSON.stringify(xlsx));
  assert.equal(xlsx.result.fileName, `CRDairy_Monthly_${month()}.xlsx`);
  assert.match(xlsx.result.contentType, /spreadsheetml/);
  const ws = await sheetOf(xlsx.result);
  assert.equal(ws.getRow(1).getCell(1).value, 'CR Dairy Farms');
  const names = [6, 7].map((r) => ws.getRow(r).getCell(1).value);
  assert.deepEqual(names, ['Vendor v1', 'Vendor v2'], 'v3 has no entries and is left out');
  assert.deepEqual([ws.getRow(6).getCell(3).value, ws.getRow(6).getCell(5).value, ws.getRow(7).getCell(3).value], [22.5, 2, 5.5]);
  assert.deepEqual([ws.getRow(8).getCell(1).value, ws.getRow(8).getCell(3).value, ws.getRow(8).getCell(5).value], ['Total', 28, 3]);
  assert.equal(ws.getRow(6).getCell(6).value, null, 'no rate: no amount');
  const pdf = await call('generateReport', { type: 'monthly', month: month(), format: 'pdf', lang: 'en' }, admin);
  assert.ok(pdf.ok);
  assert.equal(pdf.result.fileName, `CRDairy_Monthly_${month()}.pdf`);
  assert.equal(Buffer.from(pdf.result.base64, 'base64').subarray(0, 5).toString(), '%PDF-');
});

// @verifies RPT-002, PRC-003
test('the vendor report lists the days, leaves out voided entries and shows the amount once a rate covers the month', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  await logToday(v, 'morning', 10);
  await logToday(v, 'evening', 5);
  await waitFor(async () => (await adminDb.doc(`monthlyTotals/v1_${month()}`).get()).data(), (d) => d?.liters === 15);
  assert.ok((await call('voidEntry', { entryId: `v1_${todayIst().replaceAll('-', '')}_evening`, reason: 'Entered by mistake' }, admin)).ok);
  assert.ok((await call('setRate', { vendorId: 'v1', ratePerLiter: 50, effectiveFrom: `${month()}-01` }, admin)).ok);
  await waitFor(async () => (await adminDb.doc(`monthlyTotals/v1_${month()}`).get()).data(), (d) => d?.amount === 500);
  const r = await call('generateReport', { type: 'vendor', vendorId: 'v1', month: month(), format: 'xlsx', lang: 'en' }, admin);
  assert.ok(r.ok, JSON.stringify(r));
  assert.equal(r.result.fileName, `CRDairy_Vendor_${month()}_vendor-v1.xlsx`);
  const ws = await sheetOf(r.result);
  const day = Number(todayIst().slice(8));
  const today = ws.getRow(5 + 1 + day - 0 + 1); // header rows: title lines (3 + vendor + shop), blank, header
  void today;
  let found = false;
  ws.eachRow((row) => {
    if (row.getCell(2).value === 10 && row.getCell(6).value === 10) found = true;
  });
  assert.ok(found, "today's row shows Morning 10 and day total 10, not the voided Evening 5");
  let total: ExcelJS.Row | null = null;
  ws.eachRow((row) => {
    if (row.getCell(1).value === 'Month total') total = row;
  });
  assert.equal((total as ExcelJS.Row | null)?.getCell(6).value, 10);
  assert.equal((total as ExcelJS.Row | null)?.getCell(7).value, '₹500.00');
});

// @verifies RPT-006
test('a Telugu report is produced in Telugu with the Telugu font embedded', async () => {
  const admin = await adminCaller();
  const v = await newVendor('v1', '+913333333333', 'active');
  await adminDb.doc('vendors/v1').update({ name: 'రవి కుమార్', shopName: 'రవి పాల కేంద్రం' });
  await logToday(v, 'morning', 10);
  await waitFor(async () => (await adminDb.doc(`monthlyTotals/v1_${month()}`).get()).data(), (d) => d?.liters === 10);
  const pdf = await call('generateReport', { type: 'monthly', month: month(), format: 'pdf', lang: 'te' }, admin);
  assert.ok(pdf.ok);
  assert.match(Buffer.from(pdf.result.base64, 'base64').toString('latin1'), /NotoSansTelugu/i);
  const xlsx = await call('generateReport', { type: 'monthly', month: month(), format: 'xlsx', lang: 'te' }, admin);
  assert.ok(xlsx.ok);
  const ws = await sheetOf(xlsx.result);
  assert.equal(ws.getRow(6).getCell(1).value, 'రవి కుమార్');
  assert.equal(ws.getRow(5).getCell(1).value, 'విక్రేత');
});
