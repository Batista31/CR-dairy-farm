# NTF — Notifications & Alerts

### NTF-001 · Push channel
- **Requirement:** The app SHALL receive push notifications via Firebase Cloud Messaging and register each device's token against the signed-in user.
- **Acceptance criteria:**
  1. Notification permission requested after first successful login.
  2. Token removed on logout.
- **Priority:** Must · **Source:** D-13

### NTF-002 · Vendor daily reminders
- **Requirement:** An active vendor SHALL get a reminder at the morning reminder time if Morning is not logged, and at the evening reminder time if Evening is not logged.
- **Acceptance criteria:**
  1. Times from SET-001 (defaults 09:00 and 20:00 IST).
  2. No reminder if the slot is already logged. (A phone cannot be asked whether it has an unsent entry; a reminder may therefore still arrive for an entry that is pending sync, and the app suppresses it locally when it holds a pending entry for that slot.)
  3. No reminders when the global reminder switch is off (SET-002), or for non-active vendors.
- **Priority:** Must · **Source:** D-13, D-16, A-08

### NTF-003 · Admin alert: new sign-up
- **Requirement:** The admin SHALL be alerted when a vendor signs up or resubmits.
- **Acceptance criteria:**
  1. Push + alert center item; tapping opens the approval queue.
- **Priority:** Must · **Source:** D-05, D-13

### NTF-004 · Admin alert: vendor edit
- **Requirement:** The admin SHALL be alerted every time a vendor edits an entry.
- **Acceptance criteria:**
  1. Alert shows vendor, date, slot, old → new liters; tapping opens the edit review.
- **Priority:** Must · **Source:** D-08

### NTF-005 · Admin alert: missed slots digest
- **Requirement:** At the missed cutoff time each day, the admin SHALL receive one digest alert listing vendors who missed Morning or Evening.
- **Acceptance criteria:**
  1. No alert when nothing was missed.
  2. Tapping opens the missed slots list (ADB-005).
- **Priority:** Must · **Source:** D-13, D-16

### NTF-006 · Admin alert: sync conflict
- **Requirement:** The admin SHALL be alerted when an offline upload conflicts with an existing entry (OFF-004).
- **Acceptance criteria:**
  1. Tapping opens the entry.
- **Priority:** Should · **Source:** D-14

### NTF-007 · Vendor account & entry notifications
- **Requirement:** A vendor SHALL be notified when their account is approved, rejected, deactivated or reactivated, and when the admin enters, edits or voids one of their entries.
- **Acceptance criteria:**
  1. Notification text includes reason where one exists.
- **Priority:** Must · **Source:** D-15

### NTF-008 · Admin alert center
- **Requirement:** The admin SHALL have an in-app alert list (newest first, read/unread) containing every admin alert, so nothing is lost if push is disabled.
- **Acceptance criteria:**
  1. Unread count badge on Admin Home.
  2. "Mark all read".
- **Priority:** Must · **Source:** D-13

### NTF-009 · Deep links
- **Requirement:** Tapping any notification SHALL open the related screen.
- **Acceptance criteria:**
  1. Works from app closed, background and foreground.
- **Priority:** Should · **Source:** usability

### NTF-010 · Language of notifications
- **Requirement:** Notifications SHALL be sent in the recipient's chosen language (I18N-003).
- **Acceptance criteria:**
  1. A Telugu-preference vendor receives the reminder in Telugu.
- **Priority:** Must · **Source:** D-12
