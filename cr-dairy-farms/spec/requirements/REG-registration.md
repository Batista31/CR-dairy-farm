# REG — Vendor Self-Registration & Approval

### REG-001 · Sign-up form
- **Requirement:** A verified phone number with no account SHALL be shown a sign-up form.
- **Acceptance criteria:**
  1. Fields: Full name (required, 2–60 chars), Shop/business name (required, 2–80 chars), Address (required, 5–200 chars), Area/locality (optional, ≤60 chars), Preferred language (English/Telugu, default = current app language).
  2. Phone number is pre-filled from the OTP login and cannot be edited.
  3. Consent checkbox for camera and location use (SEC-008) must be ticked to submit.
- **Priority:** Must · **Source:** D-05

### REG-002 · Submit sign-up
- **Requirement:** Submitting the form SHALL create a vendor record with status `pending` and alert the admin.
- **Acceptance criteria:**
  1. Vendor record created with `status = pending`, `createdAt` = server time.
  2. Admin receives a "New vendor sign-up" alert (NTF-003).
  3. The vendor is taken to the Pending Approval screen.
- **Priority:** Must · **Source:** D-05

### REG-003 · Pending state
- **Requirement:** A pending vendor SHALL see an "Awaiting approval" screen and SHALL NOT be able to log entries.
- **Acceptance criteria:**
  1. Screen shows submitted details and a Refresh button.
  2. Security rules deny entry creation for pending vendors (SEC-002).
- **Priority:** Must · **Source:** D-05

### REG-004 · Approval queue
- **Requirement:** The admin SHALL see a queue of pending sign-ups, oldest first.
- **Acceptance criteria:**
  1. Each item shows name, shop, address, area, phone, sign-up date/time.
  2. Badge count on Admin Home equals the number of pending sign-ups.
- **Priority:** Must · **Source:** D-05

### REG-005 · Approve
- **Requirement:** The admin SHALL be able to approve a pending vendor, making them `active`.
- **Acceptance criteria:**
  1. Status changes to `active`; `approvedAt` recorded.
  2. Vendor receives an "Account approved" notification (NTF-007) and lands on Vendor Home at next open/refresh.
- **Priority:** Must · **Source:** D-05

### REG-006 · Reject with reason
- **Requirement:** The admin SHALL be able to reject a pending vendor and MUST enter a reason.
- **Acceptance criteria:**
  1. Reject is disabled until a reason of at least 5 characters is entered.
  2. Status changes to `rejected`; reason stored.
  3. Vendor is notified and sees the reason on the Rejected screen.
- **Priority:** Must · **Source:** D-15

### REG-007 · Resubmit after rejection
- **Requirement:** A rejected vendor SHALL be able to correct their details and resubmit.
- **Acceptance criteria:**
  1. Rejected screen has "Edit and resubmit", opening the sign-up form pre-filled.
  2. Resubmission sets status back to `pending` and alerts the admin.
  3. Previous rejection reasons are kept in the vendor's history visible to the admin.
- **Priority:** Should · **Source:** D-05, D-15

### REG-008 · One account per phone number
- **Requirement:** The system SHALL allow only one account per phone number.
- **Acceptance criteria:**
  1. Signing in with a number that already has an account never shows the sign-up form.
- **Priority:** Must · **Source:** D-04
