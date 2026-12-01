# VDB — Vendor Dashboard & History

### VDB-001 · Vendor Home summary
- **Requirement:** Vendor Home SHALL show the current month's total liters as the main figure, plus today's slots (LOG-002), days logged this month, and the "Log delivery" button.
- **Acceptance criteria:**
  1. Month total equals the sum of the vendor's non-voided entries this month (pending-sync entries shown separately as "+X L pending").
  2. "Log delivery" button is the primary action and is hidden when all 4 slots are used.
- **Priority:** Must · **Source:** problem statement

### VDB-002 · Monthly history
- **Requirement:** The vendor SHALL be able to pick any month since they joined and see each day's entries and the month total.
- **Acceptance criteria:**
  1. Month picker defaults to the current month.
  2. Per day: liters per slot and day total; days with no entries shown as "—".
  3. Month total shown at top.
- **Priority:** Must · **Source:** problem statement

### VDB-003 · Entry detail (vendor)
- **Requirement:** The vendor SHALL see entry details: photo, liters, slot, date, capture time, upload status, labels (Edited, Entered by admin, Voided).
- **Acceptance criteria:**
  1. Edit button shown only when EDT-001 allows.
- **Priority:** Must · **Source:** problem statement

### VDB-004 · Amount (when priced)
- **Requirement:** If a rate applies to the whole month (PRC-003), Vendor Home and History SHALL show the month amount in INR; otherwise no money SHALL be shown.
- **Acceptance criteria:**
  1. No rate → no ₹ symbol or amount anywhere on vendor screens.
- **Priority:** Should · **Source:** D-11, A-09

### VDB-005 · Own data only
- **Requirement:** A vendor SHALL see only their own entries, totals and photos.
- **Acceptance criteria:**
  1. Enforced by security rules (SEC-001).
- **Priority:** Must · **Source:** SEC-001
