# ADB — Admin Dashboard & Monitoring

### ADB-001 · Admin Home summary
- **Requirement:** Admin Home SHALL show: today's total liters (all vendors), month-to-date total liters, number of active vendors, today's Morning/Evening slots logged vs expected, and badges for pending sign-ups, edits to review, missed slots and unread alerts.
- **Acceptance criteria:**
  1. Expected = 2 × number of active vendors.
  2. Each badge opens its list.
- **Priority:** Must · **Source:** problem statement

### ADB-002 · Per-vendor monthly table
- **Requirement:** The admin SHALL see, for a selected month, a table of every vendor with: month total liters, days logged, entry count, last entry time, open flags.
- **Acceptance criteria:**
  1. Month picker defaults to the current month.
  2. Sortable by name and by total liters.
  3. Grand total row.
  4. Includes deactivated vendors that have entries in that month.
- **Priority:** Must · **Source:** problem statement, D-06

### ADB-003 · Vendor detail (admin)
- **Requirement:** Tapping a vendor SHALL show their profile, status, month total, a day-by-day grid of slot liters for the selected month, and actions (edit profile, deactivate/reactivate, set rate, log on behalf).
- **Acceptance criteria:**
  1. Tapping a cell opens entry detail with photo, GPS link, timestamps, flags and revision history.
- **Priority:** Must · **Source:** problem statement

### ADB-004 · Daily view
- **Requirement:** The admin SHALL be able to pick a date and see all vendors' entries for that date with per-slot liters and the day total.
- **Acceptance criteria:**
  1. Defaults to today; vendors without entries are listed with "—".
- **Priority:** Must · **Source:** problem statement

### ADB-005 · Missed slots list
- **Requirement:** The admin SHALL see active vendors whose Morning or Evening slot was not logged by the missed cutoff.
- **Acceptance criteria:**
  1. List shows vendor, date, slot; filter by date (default: yesterday and today).
  2. A slot logged later (e.g. by admin on behalf) disappears from the list.
- **Priority:** Must · **Source:** D-13, D-16, A-08

### ADB-006 · Flag filter
- **Requirement:** The admin SHALL be able to filter entries by flag: edited, admin_entered, gps_unavailable, time_mismatch, late_sync, sync_conflict.
- **Acceptance criteria:**
  1. Filter available on the daily view and the vendor detail.
- **Priority:** Should · **Source:** D-08, D-10, D-14

### ADB-007 · Money columns only when priced
- **Requirement:** Amount columns SHALL appear only for vendors/months where PRC-003 allows money to be shown.
- **Acceptance criteria:**
  1. Vendors without a rate show liters only; amount cell blank (not ₹0).
- **Priority:** Should · **Source:** D-11

### ADB-008 · Server-maintained totals
- **Requirement:** Daily and monthly totals per vendor SHALL be maintained server-side so dashboards do not need to read every entry.
- **Acceptance criteria:**
  1. Totals update within 10 s of an entry create/edit/void.
  2. A nightly job recomputes and corrects totals from entries.
- **Priority:** Must · **Source:** NFR-001
