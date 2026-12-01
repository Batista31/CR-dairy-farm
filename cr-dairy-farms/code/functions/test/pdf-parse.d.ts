// Verifies: RPT-003
// Minimal type for the PDF text reader used by the report tests.
declare module 'pdf-parse/lib/pdf-parse.js' {
  const parse: (data: Buffer) => Promise<{ numpages: number; text: string }>;
  export default parse;
}
