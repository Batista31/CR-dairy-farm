# LOG — Daily Delivery Logging (Vendor)

### LOG-001 · Delivery slots
- **Requirement:** Each vendor SHALL have four slots per business date — Morning, Evening, Extra 1, Extra 2 — with at most one entry per slot.
- **Acceptance criteria:**
  1. A fifth entry for the same date is impossible.
  2. Extra 2 can be used only after Extra 1 is used.
- **Priority:** Must · **Source:** D-07

### LOG-002 · Today's slots on Vendor Home
- **Requirement:** Vendor Home SHALL show today's slots with their state.
- **Acceptance criteria:**
  1. Morning and Evening are always shown; Extra 1/Extra 2 shown once used, plus an "Add extra delivery" button while an extra slot is free.
  2. States: Not logged, Logged (liters shown), Pending sync, Edited.
  3. Tapping a logged slot opens entry detail (UI-013).
- **Priority:** Must · **Source:** D-07

### LOG-003 · Log delivery flow
- **Requirement:** A vendor SHALL log a delivery in this order: choose slot → take photo → enter liters → review → submit.
- **Acceptance criteria:**
  1. Only free slots can be chosen; tapping a "Not logged" slot on Home pre-selects it.
  2. Submit is disabled until a photo and valid liters exist.
  3. Review step shows photo, slot, liters and date before submitting.
- **Priority:** Must · **Source:** problem statement

### LOG-004 · Liters validation
- **Requirement:** The liters field SHALL accept a number from 0.1 to 9,999.9 with at most one decimal place.
- **Acceptance criteria:**
  1. Numeric keypad with decimal point.
  2. 0, negatives, blank, more than one decimal, or >9,999.9 show an inline error.
- **Priority:** Must · **Source:** A-02

### LOG-005 · Today only (vendor)
- **Requirement:** A vendor SHALL log only for the current business date; the business date SHALL be derived from the photo capture time in IST.
- **Acceptance criteria:**
  1. No date picker is shown to the vendor.
  2. The server rejects vendor-created entries whose business date does not match the capture time (offline handling in OFF-003).
- **Priority:** Must · **Source:** A-04

### LOG-006 · Entry contents
- **Requirement:** Every entry SHALL store: vendor ID, business date, slot, liters, photo path, device capture time, server receive time, GPS (lat, lng, accuracy) or GPS-unavailable marker, entered-by, status, flags.
- **Acceptance criteria:**
  1. All fields present on every created entry (see DATA-003).
- **Priority:** Must · **Source:** D-10

### LOG-007 · Submit confirmation
- **Requirement:** After submitting, the app SHALL confirm success and update totals immediately.
- **Acceptance criteria:**
  1. Confirmation shows slot and liters.
  2. Today's slot card and month total on Vendor Home update without manual refresh.
- **Priority:** Must · **Source:** usability

### LOG-008 · Slot uniqueness enforced by server
- **Requirement:** The entry ID SHALL be `{vendorId}_{yyyyMMdd}_{slot}` so the server guarantees one entry per slot and repeated syncs are idempotent.
- **Acceptance criteria:**
  1. Creating an entry with an existing ID fails with "already logged" (handled per OFF-004).
- **Priority:** Must · **Source:** LOG-001

### LOG-009 · No delete; admin void
- **Requirement:** Vendors SHALL NOT delete entries. The admin SHALL be able to void an entry with a mandatory reason.
- **Acceptance criteria:**
  1. No delete control for vendors; security rules deny deletes.
  2. Void requires a reason ≥5 chars; voided entry is excluded from all totals, reports and charts, shown struck-through with reason; the slot becomes free again.
  3. Void is recorded as a revision (EDT-004) and in the audit log.
- **Priority:** Must · **Source:** A-05

### LOG-010 · Unusual quantity warning
- **Requirement:** If entered liters are more than 2× the vendor's average per-entry liters over the last 30 days, the app SHALL ask the vendor to confirm.
- **Acceptance criteria:**
  1. Warning shows the average and asks "Is X L correct?"; vendor can confirm or correct.
  2. No warning when the vendor has fewer than 5 entries in the last 30 days.
- **Priority:** Could · **Source:** data quality
