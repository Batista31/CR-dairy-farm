// Implements: RPT-003, RPT-004, RPT-006
import ExcelJS from 'exceljs';
import type { CellValue, ColumnKind, ReportDoc } from '../domain/reports.ts';

const FORMATS: Record<ColumnKind, string | undefined> = { text: undefined, liters: '0.0', int: '0', money: '#,##0.00' };

/** An Excel workbook: header lines, a table whose liters and amounts are real numbers (not text), and a total row (RPT-003). */
// @req RPT-003, RPT-004, RPT-006
export async function renderXlsx(doc: ReportDoc): Promise<Buffer> {
  const wb = new ExcelJS.Workbook();
  wb.creator = doc.appName;
  wb.created = new Date();
  const ws = wb.addWorksheet('Report', { views: [{ state: 'frozen', ySplit: 5 + doc.lines.length }] });

  ws.addRow([doc.appName]).font = { bold: true, size: 16 };
  ws.addRow([`${doc.title} - ${doc.month}`]).font = { bold: true, size: 12 };
  for (const line of doc.lines) ws.addRow([line]);
  ws.addRow([doc.generated]).font = { italic: true, color: { argb: 'FF666666' } };
  ws.addRow([]);
  const header = ws.addRow(doc.headers);
  header.font = { bold: true, color: { argb: 'FFFFFFFF' } };
  header.eachCell((c) => {
    c.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: 'FF1B6E3C' } };
    c.alignment = { horizontal: 'center', vertical: 'middle', wrapText: true };
  });

  const put = (values: CellValue[], bold: boolean) => {
    const row = ws.addRow(values.map((v) => (v === null ? null : v)));
    row.eachCell({ includeEmpty: true }, (cell, col) => {
      const kind = doc.kinds[col - 1];
      if (kind && FORMATS[kind] && typeof cell.value === 'number') cell.numFmt = FORMATS[kind]!;
      cell.alignment = { horizontal: kind === 'text' ? 'left' : 'right' };
      if (bold) {
        cell.font = { bold: true };
        cell.border = { top: { style: 'thin' } };
      }
    });
  };
  for (const r of doc.rows) put(r, false);
  if (doc.total) put(doc.total, true);
  if (doc.legend) {
    ws.addRow([]);
    ws.addRow([doc.legend]).font = { italic: true, color: { argb: 'FF666666' } };
  }
  doc.weights.forEach((w, i) => (ws.getColumn(i + 1).width = Math.max(10, Math.round(w * 9))));
  return Buffer.from(await wb.xlsx.writeBuffer());
}
