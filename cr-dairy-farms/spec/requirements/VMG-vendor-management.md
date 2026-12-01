# VMG — Vendor Management (Admin)

### VMG-001 · Vendor list
- **Requirement:** The admin SHALL see a list of all vendors with filter by status and search.
- **Acceptance criteria:**
  1. Status filter: All, Active, Pending, Rejected, Deactivated.
  2. Search matches name, shop name or phone (partial, case-insensitive).
  3. Each row shows name, shop, phone, status and current month total liters.
- **Priority:** Must · **Source:** D-15

### VMG-002 · Edit vendor profile
- **Requirement:** The admin SHALL be able to edit a vendor's name, shop name, address and area. The phone number SHALL NOT be editable.
- **Acceptance criteria:**
  1. Same validation as REG-001.
  2. Change is recorded in the admin audit log (VMG-007).
- **Priority:** Must · **Source:** D-15, A-10

### VMG-003 · Deactivate vendor
- **Requirement:** The admin SHALL be able to deactivate an active vendor with an optional reason.
- **Acceptance criteria:**
  1. Confirmation dialog before deactivating.
  2. Status becomes `deactivated`; vendor can no longer create or edit entries (SEC-002) and sees the Deactivated screen.
  3. All past entries stay visible to the admin and are included in reports.
  4. Deactivated vendors receive no reminders and are excluded from missed-slot checks.
- **Priority:** Must · **Source:** D-15

### VMG-004 · Reactivate vendor
- **Requirement:** The admin SHALL be able to reactivate a deactivated vendor.
- **Acceptance criteria:**
  1. Status becomes `active`; vendor notified; logging works again.
- **Priority:** Must · **Source:** D-15

### VMG-005 · Log on vendor's behalf
- **Requirement:** The admin SHALL be able to create an entry for any active or deactivated vendor, for any date up to today, for any free slot.
- **Acceptance criteria:**
  1. Admin selects vendor, date, slot, liters, and a note (required, ≥5 chars).
  2. Photo is optional; if added it must be taken with the camera (PHO-002).
  3. Entry is marked `enteredBy = admin` and carries the `admin_entered` flag.
  4. A slot already used by that vendor on that date cannot be selected.
- **Priority:** Must · **Source:** D-15, A-06

### VMG-006 · Vendor sees admin entries
- **Requirement:** Admin-entered entries SHALL be visible to the vendor with an "Entered by admin" label, and the vendor SHALL be notified.
- **Acceptance criteria:**
  1. Label visible in history and entry detail.
  2. Notification sent (NTF-007).
- **Priority:** Must · **Source:** D-15

### VMG-007 · Admin audit log
- **Requirement:** Every admin action on vendors, entries, rates and settings SHALL be recorded in an immutable audit log.
- **Acceptance criteria:**
  1. Logged actions: approve, reject, edit profile, deactivate, reactivate, log on behalf, edit entry, void entry, set/end rate, change settings.
  2. Each record has action, target, before/after values, server timestamp.
  3. The admin can view the log filtered by vendor.
- **Priority:** Should · **Source:** D-08, D-15
