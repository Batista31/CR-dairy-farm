// Implements: RPT-003, RPT-004, RPT-006
import { createRequire } from 'node:module';
import PDFDocument from 'pdfkit';
import type { CellValue, ColumnKind, ReportDoc } from '../domain/reports.ts';

const require = createRequire(import.meta.url);
// @req RPT-006
const font = (pkg: string, file: string) => require.resolve(`${pkg}/files/${file}`);

/** Latin and Telugu fonts are bundled with the function, so a Telugu PDF looks right on any phone, even one without Telugu fonts (RPT-006). */
const FONTS = {
  latin: font('@fontsource/noto-sans', 'noto-sans-latin-400-normal.woff'),
  latinBold: font('@fontsource/noto-sans', 'noto-sans-latin-700-normal.woff'),
  ext: font('@fontsource/noto-sans', 'noto-sans-latin-ext-400-normal.woff'),
  extBold: font('@fontsource/noto-sans', 'noto-sans-latin-ext-700-normal.woff'),
  telugu: font('@fontsource/noto-sans-telugu', 'noto-sans-telugu-telugu-400-normal.woff'),
  teluguBold: font('@fontsource/noto-sans-telugu', 'noto-sans-telugu-telugu-700-normal.woff'),
};

const TELUGU = /[ఀ-౿]/;
/** Characters the basic Latin font lacks but Latin Extended has: accented letters and currency signs such as the rupee ₹. */
const EXTENDED = /[Ā-ɏḀ-ỿ₠-⃏]/;
const MARGIN = 36;
const ROW_H = 20;

export type Face = 'telugu' | 'latin' | 'ext';

/** Text split into runs by the font that has the letters: Telugu, basic Latin, or Latin Extended (for example the rupee sign). */
// @req RPT-006
export function scriptRuns(text: string): { text: string; face: Face }[] {
  const runs: { text: string; face: Face }[] = [];
  for (const ch of text) {
    // Only spaces and the zero-width joiners of Telugu stay with the run before them; digits and punctuation always use the Latin font,
    // because the Telugu and Extended fonts do not contain them.
    const sticky = /[\s‌‍]/.test(ch);
    const face: Face = TELUGU.test(ch) ? 'telugu' : EXTENDED.test(ch) ? 'ext' : sticky ? (runs.at(-1)?.face ?? 'latin') : 'latin';
    const last = runs.at(-1);
    if (last && last.face === face) last.text += ch;
    else runs.push({ text: ch, face });
  }
  return runs;
}

// @req RPT-003
const fmt = (v: CellValue, kind: ColumnKind): string => {
  if (v === null || v === '') return '';
  if (typeof v === 'string') return v;
  if (kind === 'liters') return v.toFixed(1);
  if (kind === 'money') return v.toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  return String(v);
};

/** An A4 portrait PDF: the app name, report title and month on every page, a repeating table header, a total row and page numbers. */
// @req RPT-003, RPT-004, RPT-006
export function renderPdf(report: ReportDoc): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    const doc = new PDFDocument({ size: 'A4', margin: MARGIN, bufferPages: true, info: { Title: `${report.appName} - ${report.title} - ${report.month}`, Author: report.appName, Creator: report.appName } });
    const chunks: Buffer[] = [];
    doc.on('data', (c: Buffer) => chunks.push(c));
    doc.on('end', () => resolve(Buffer.concat(chunks)));
    doc.on('error', reject);
    for (const [name, file] of Object.entries(FONTS)) doc.registerFont(name, file);

    const width = doc.page.width - MARGIN * 2;
    const sum = report.weights.reduce((a, b) => a + b, 0);
    const colW = report.weights.map((w) => (w / sum) * width);
    const fontFor = (face: Face, bold: boolean) => (bold ? `${face}Bold` : face) as keyof typeof FONTS;

    const measure = (text: string, size: number, bold: boolean) => scriptRuns(text).reduce((w, r) => w + doc.font(fontFor(r.face, bold)).fontSize(size).widthOfString(r.text), 0);

    /** Draws [text] inside a cell: slightly smaller if it does not fit, then shortened with "…"; aligned left, right or centre. */
    const draw = (text: string, x: number, y: number, w: number, o: { bold?: boolean; size?: number; align?: 'left' | 'right' | 'center'; color?: string }) => {
      const bold = o.bold ?? false;
      let size = o.size ?? 10;
      let t = text;
      const minSize = Math.max(6, size - 3);
      while (size > minSize && measure(t, size, bold) > w - 6) size -= 0.5;
      if (measure(t, size, bold) > w - 6) {
        const chars = [...t];
        while (chars.length > 1 && measure(`${chars.join('')}…`, size, bold) > w - 6) chars.pop();
        t = `${chars.join('')}…`;
      }
      const total = measure(t, size, bold);
      let cx = o.align === 'right' ? x + w - 3 - total : o.align === 'center' ? x + (w - total) / 2 : x + 3;
      doc.fillColor(o.color ?? '#000000');
      for (const r of scriptRuns(t)) {
        doc.font(fontFor(r.face, bold)).fontSize(size);
        doc.text(r.text, cx, y, { lineBreak: false });
        cx += doc.widthOfString(r.text);
      }
    };

    const pageHeader = (): number => {
      let y = MARGIN;
      draw(report.appName, MARGIN - 3, y, width, { bold: true, size: 16, color: '#1B6E3C' });
      y += 24;
      draw(`${report.title} - ${report.month}`, MARGIN - 3, y, width, { bold: true, size: 12 });
      y += 18;
      for (const line of report.lines) {
        draw(line, MARGIN - 3, y, width, { size: 10 });
        y += 14;
      }
      draw(report.generated, MARGIN - 3, y, width, { size: 8, color: '#666666' });
      return y + 20;
    };

    const tableHeader = (y: number): number => {
      doc.rect(MARGIN, y, width, ROW_H + 4).fill('#1B6E3C');
      let x = MARGIN;
      report.headers.forEach((h, i) => {
        draw(h, x, y + 6, colW[i], { bold: true, size: 9, align: report.kinds[i] === 'text' ? 'left' : 'right', color: '#FFFFFF' });
        x += colW[i];
      });
      return y + ROW_H + 4;
    };

    const bottom = doc.page.height - MARGIN - 24;
    let y = tableHeader(pageHeader());
    const drawRow = (cells: CellValue[], bold: boolean, shade: boolean) => {
      if (y + ROW_H > bottom) {
        doc.addPage();
        y = tableHeader(pageHeader());
      }
      if (shade) doc.rect(MARGIN, y, width, ROW_H).fill('#F2F6F3');
      let x = MARGIN;
      cells.forEach((v, i) => {
        draw(fmt(v, report.kinds[i] ?? 'text'), x, y + 5, colW[i], { bold, size: 9, align: (report.kinds[i] ?? 'text') === 'text' ? 'left' : 'right' });
        x += colW[i];
      });
      if (bold) doc.moveTo(MARGIN, y).lineTo(MARGIN + width, y).lineWidth(0.8).stroke('#000000');
      y += ROW_H;
    };
    report.rows.forEach((r, i) => drawRow(r, false, i % 2 === 1));
    if (report.total) drawRow(report.total, true, false);
    if (report.legend) {
      y += 8;
      if (y + 16 > bottom) {
        doc.addPage();
        y = pageHeader();
      }
      draw(report.legend, MARGIN - 3, y, width, { size: 8, color: '#666666' });
    }

    const pages = doc.bufferedPageRange();
    for (let i = 0; i < pages.count; i++) {
      doc.switchToPage(pages.start + i);
      draw(`${i + 1} / ${pages.count}`, MARGIN, doc.page.height - MARGIN - 8, width, { size: 8, align: 'right', color: '#666666' });
    }
    doc.end();
  });
}
