# SET — Settings

### SET-001 · Reminder and cutoff times (admin)
- **Requirement:** The admin SHALL be able to set the morning reminder time, evening reminder time and missed cutoff time (IST).
- **Acceptance criteria:**
  1. Defaults: 09:00, 20:00, 23:59.
  2. Validation: morning reminder < evening reminder ≤ missed cutoff.
- **Priority:** Must · **Source:** D-16

### SET-002 · Reminder on/off (admin)
- **Requirement:** The admin SHALL be able to turn vendor reminders on or off for all vendors.
- **Acceptance criteria:**
  1. Default on.
- **Priority:** Should · **Source:** D-13

### SET-003 · Settings take effect
- **Requirement:** Changes to SET-001/SET-002 SHALL apply from the next scheduled check (scheduler runs every 15 minutes).
- **Acceptance criteria:**
  1. Changing the evening reminder from 20:00 to 19:00 at 18:00 sends that day's reminder at 19:00–19:15.
- **Priority:** Must · **Source:** D-16

### SET-004 · Common user settings
- **Requirement:** Every user SHALL have a Settings screen with language switch, notification permission status, app version and logout.
- **Acceptance criteria:**
  1. Language change applies immediately without restart.
- **Priority:** Must · **Source:** D-12

### SET-005 · Settings audit
- **Requirement:** Admin setting changes SHALL be written to the audit log (VMG-007).
- **Acceptance criteria:**
  1. Before/after values recorded.
- **Priority:** Should · **Source:** D-16
