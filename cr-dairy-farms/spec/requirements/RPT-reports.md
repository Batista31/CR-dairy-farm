# RPT — Reports & Export (Admin)

### RPT-001 · Monthly summary report
- **Requirement:** The admin SHALL be able to export a monthly summary for a selected month listing every vendor with entries: name, shop, total liters, days logged, entry count, and amount (only where PRC-003 allows).
- **Acceptance criteria:**
  1. Grand total liters row.
  2. Numbers match the per-vendor table (ADB-002) for the same month.
- **Priority:** Must · **Source:** D-13

### RPT-002 · Vendor detail report
- **Requirement:** The admin SHALL be able to export, for one vendor and month, a day-by-day list with per-slot liters, day totals and month total.
- **Acceptance criteria:**
  1. Edited entries marked "*"; admin-entered marked "A".
- **Priority:** Must · **Source:** D-13

### RPT-003 · Formats
- **Requirement:** Both reports SHALL be available as PDF and Excel (.xlsx).
- **Acceptance criteria:**
  1. Excel cells for liters/amount are numeric, not text.
  2. PDF fits A4 portrait for up to 60 vendors per page set.
- **Priority:** Must · **Source:** D-13

### RPT-004 · Report header and rules
- **Requirement:** Reports SHALL show "CR Dairy Farms", report type, month, and generation date/time (IST); voided entries SHALL be excluded.
- **Acceptance criteria:**
  1. Header present in both formats.
- **Priority:** Must · **Source:** GEN-001

### RPT-005 · Share/save
- **Requirement:** Generated reports SHALL open the phone's share sheet so the admin can save or send them (WhatsApp, email, Drive, etc.).
- **Acceptance criteria:**
  1. File name: `CRDairy_<type>_<yyyy-MM>[_<vendor>].pdf|xlsx`.
- **Priority:** Must · **Source:** D-13

### RPT-006 · Report language
- **Requirement:** Reports SHALL use the admin's current app language, with a Telugu-capable font embedded in PDFs.
- **Acceptance criteria:**
  1. Telugu PDF renders correctly on a device without Telugu fonts.
- **Priority:** Should · **Source:** D-12
