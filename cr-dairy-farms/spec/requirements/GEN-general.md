# GEN — General & Platform

### GEN-001 · App name
- **Requirement:** The app SHALL be named "CR Dairy Farms" on the phone launcher, splash screen, login screen and report headers.
- **Acceptance criteria:**
  1. Android launcher label and iOS display name read "CR Dairy Farms".
  2. Splash and login screens show "CR Dairy Farms".
  3. Every exported PDF/Excel report header shows "CR Dairy Farms".
- **Priority:** Must · **Source:** D-01

### GEN-002 · Mobile platforms
- **Requirement:** The app SHALL be built from a single Flutter codebase that runs on Android 7.0 (API 24) and later, and iOS 14 and later.
- **Acceptance criteria:**
  1. Release builds are produced for Android (APK/AAB) and iOS (IPA) from the same source tree.
  2. All Must requirements pass on one Android and one iOS test device.
- **Priority:** Must · **Source:** D-02

### GEN-003 · Backend services
- **Requirement:** The system SHALL use Firebase Authentication, Cloud Firestore, Cloud Storage, Cloud Functions and Firebase Cloud Messaging as its backend.
- **Acceptance criteria:**
  1. No other server or database is required to run the system.
- **Priority:** Must · **Source:** D-03

### GEN-004 · Roles
- **Requirement:** The system SHALL support exactly two roles: Admin and Vendor, with exactly one Admin account.
- **Acceptance criteria:**
  1. Every signed-in user has exactly one role.
  2. A second admin cannot be created from the app.
- **Priority:** Must · **Source:** problem statement, A-03

### GEN-005 · Unit of measure
- **Requirement:** All milk quantities SHALL be in liters and displayed with one decimal place followed by "L".
- **Acceptance criteria:**
  1. 12 is displayed as "12.0 L"; 12.25 cannot be entered (see LOG-004).
- **Priority:** Must · **Source:** problem statement, A-02

### GEN-006 · Business time zone
- **Requirement:** The system SHALL compute all dates, days, months, reminder times and cutoffs in IST (Asia/Kolkata), regardless of the phone's time-zone setting.
- **Acceptance criteria:**
  1. A phone set to UTC capturing a photo at 20:00 UTC on 31 Jan records business date 1 Feb.
- **Priority:** Must · **Source:** A-01

### GEN-007 · Month definition
- **Requirement:** A "month" SHALL be the IST calendar month (1st 00:00 to last day 23:59:59 IST).
- **Acceptance criteria:**
  1. Month totals include exactly the non-voided entries whose business date falls in that month.
- **Priority:** Must · **Source:** problem statement, A-01
