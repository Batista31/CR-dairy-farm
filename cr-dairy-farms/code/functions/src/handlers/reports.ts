// Implements: RPT-001, RPT-002, RPT-003, RPT-004, RPT-005, RPT-006, PRC-003
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { db } from '../firebase.ts';
import { monthlyReport, vendorReport, type MonthlyRow, type ReportDoc } from '../domain/reports.ts';
import type { Language } from '../domain/types.ts';
import { invalid, requireAdmin } from '../guards.ts';
import { renderPdf } from '../reports/pdf.ts';
import { renderXlsx } from '../reports/xlsx.ts';
import { entryFromDoc, vendorFromDoc } from '../store/mappers.ts';

const CONTENT_TYPES = { pdf: 'application/pdf', xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' } as const;

/** Reads the data for a report and builds its content. Voided entries are left out (RPT-004). */
// @req RPT-001, RPT-002, PRC-003
export async function buildReport(input: { type: 'monthly' | 'vendor'; month: string; vendorId?: string; lang: Language; nowMs: number }): Promise<ReportDoc> {
  if (input.type === 'monthly') {
    const [vendors, totals] = await Promise.all([db().collection('vendors').get(), db().collection('monthlyTotals').where('month', '==', input.month).get()]);
    const byId = new Map(vendors.docs.map((d) => [d.id, vendorFromDoc(d.data())]));
    const rows: MonthlyRow[] = totals.docs.flatMap((d) => {
      const t = d.data();
      const v = byId.get(t.vendorId as string);
      if (!v || !t.entryCount) return [];
      return [{ name: v.name, shop: v.shopName, liters: t.liters, daysLogged: t.daysLogged ?? 0, entryCount: t.entryCount, amount: typeof t.amount === 'number' ? t.amount : null }];
    });
    return monthlyReport({ month: input.month, lang: input.lang, rows, nowMs: input.nowMs });
  }
  const vendorId = input.vendorId!;
  const [vendorSnap, entriesSnap, totalsSnap] = await Promise.all([
    db().doc(`vendors/${vendorId}`).get(),
    db().collection('entries').where('vendorId', '==', vendorId).where('month', '==', input.month).get(),
    db().doc(`monthlyTotals/${vendorId}_${input.month}`).get(),
  ]);
  if (!vendorSnap.exists) throw new HttpsError('not-found', 'vendor-not-found');
  const vendor = vendorFromDoc(vendorSnap.data()!);
  const amount = totalsSnap.exists && typeof totalsSnap.data()!.amount === 'number' ? (totalsSnap.data()!.amount as number) : null;
  return vendorReport({ month: input.month, lang: input.lang, vendor: { id: vendorId, name: vendor.name, shop: vendor.shopName }, entries: entriesSnap.docs.map((d) => entryFromDoc(d.data())), nowMs: input.nowMs, amount });
}

/**
 * Admin only: builds a report as a PDF or Excel file and returns it to the app, which opens the phone's share sheet (RPT-005).
 * The language is the admin's current app language (RPT-006).
 */
// @req RPT-001, RPT-002, RPT-003, RPT-004, RPT-005, RPT-006
export const generateReport = onCall({ memory: '512MiB', timeoutSeconds: 120 }, async (req) => {
  requireAdmin(req);
  const d = (req.data ?? {}) as Record<string, unknown>;
  if (d.type !== 'monthly' && d.type !== 'vendor') throw invalid('invalid-type');
  if (d.format !== 'pdf' && d.format !== 'xlsx') throw invalid('invalid-format');
  if (typeof d.month !== 'string' || !/^\d{4}-(0[1-9]|1[0-2])$/.test(d.month)) throw invalid('invalid-month');
  if (d.type === 'vendor' && (typeof d.vendorId !== 'string' || d.vendorId === '')) throw invalid('vendor-required');
  const lang: Language = d.lang === 'te' ? 'te' : 'en';
  const report = await buildReport({ type: d.type, month: d.month, vendorId: d.vendorId as string | undefined, lang, nowMs: Date.now() });
  const bytes = d.format === 'pdf' ? await renderPdf(report) : await renderXlsx(report);
  return { fileName: `${report.fileName}.${d.format}`, contentType: CONTENT_TYPES[d.format], base64: bytes.toString('base64'), size: bytes.length };
});
