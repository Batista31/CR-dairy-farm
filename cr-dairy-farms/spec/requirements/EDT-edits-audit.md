# EDT — Entry Edits & Audit Trail

### EDT-001 · Vendor edit
- **Requirement:** A vendor SHALL be able to change the liters and/or retake the photo of their own non-voided entries whose business date is in the current month.
- **Acceptance criteria:**
  1. "Edit" button on entry detail for eligible entries.
  2. Same validation as LOG-004 and PHO-002/003/004.
  3. Optional "reason for change" text (≤200 chars).
- **Priority:** Must · **Source:** D-08, D-09

### EDT-002 · Previous months locked for vendors
- **Requirement:** Entries in earlier months SHALL NOT be editable by vendors.
- **Acceptance criteria:**
  1. No Edit button for prior-month entries.
  2. Server rejects vendor edits where the entry month ≠ current IST month by server time.
- **Priority:** Must · **Source:** D-09

### EDT-003 · Admin edit
- **Requirement:** The admin SHALL be able to edit liters/photo of any entry in any month, with a mandatory reason.
- **Acceptance criteria:**
  1. Reason ≥5 chars required.
  2. Vendor is notified (NTF-007).
- **Priority:** Must · **Source:** D-08

### EDT-004 · Immutable revisions
- **Requirement:** Every create, edit and void SHALL write an immutable revision record.
- **Acceptance criteria:**
  1. Revision contains: revision number, before values, after values, editor (vendor/admin + ID), server timestamp, reason, photo path(s).
  2. Revisions cannot be updated or deleted by any client (SEC-005).
- **Priority:** Must · **Source:** D-08

### EDT-005 · Admin flagged on vendor edit
- **Requirement:** Every vendor edit SHALL set an open `edited` flag on the entry and create an admin alert.
- **Acceptance criteria:**
  1. Entry shows "Edited – needs review" to the admin.
  2. Admin receives an alert (NTF-004).
  3. Further edits while the flag is open keep one open flag but add revisions.
- **Priority:** Must · **Source:** D-08

### EDT-006 · Edit review list
- **Requirement:** The admin SHALL have an "Edits to review" list showing each flagged entry with old vs new values and photos, and a "Mark reviewed" action.
- **Acceptance criteria:**
  1. Old and new liters and photos side by side.
  2. "Mark reviewed" closes the flag, recording reviewer time.
  3. Badge on Admin Home = number of open edit flags.
- **Priority:** Must · **Source:** D-08

### EDT-007 · Revision history view
- **Requirement:** Entry detail SHALL show the revision history to the admin; the vendor SHALL see an "Edited" label and their own revision history.
- **Acceptance criteria:**
  1. History lists revisions newest first with who/when/what changed.
- **Priority:** Should · **Source:** D-08

### EDT-008 · Totals follow latest value
- **Requirement:** All totals, charts and reports SHALL use the latest revision of each non-voided entry.
- **Acceptance criteria:**
  1. Editing 10.0 L to 12.0 L changes the month total by +2.0 L everywhere.
- **Priority:** Must · **Source:** D-06

### EDT-009 · Date and slot immutable
- **Requirement:** The business date and slot of an entry SHALL NOT be editable.
- **Acceptance criteria:**
  1. Edit screen shows date and slot read-only; server rejects changes to them.
- **Priority:** Must · **Source:** A-11
