# NFR — Non-Functional Requirements

### NFR-001 · Screen load time
- **Requirement:** Home and dashboard screens SHALL show cached data immediately and fresh data within 2 s on a 4G connection.
- **Priority:** Must · **Source:** usability

### NFR-002 · Submission time
- **Requirement:** An online entry submission (≤500 KB photo) SHALL complete within 10 s on 4G.
- **Priority:** Must · **Source:** usability

### NFR-003 · Scale
- **Requirement:** The system SHALL support up to 200 vendors × 4 entries/day without degrading NFR-001/002.
- **Priority:** Must · **Source:** A-13

### NFR-004 · Low-end devices
- **Requirement:** The app SHALL run smoothly on Android phones with 2 GB RAM.
- **Priority:** Should · **Source:** field users

### NFR-005 · Usability
- **Requirement:** A first-time vendor SHALL be able to log a delivery in under 60 seconds without training.
- **Priority:** Should · **Source:** usability

### NFR-006 · Accessibility
- **Requirement:** Screens SHALL remain usable with system font size up to 130%.
- **Priority:** Should · **Source:** usability

### NFR-007 · App size
- **Requirement:** The Android download size SHALL be under 40 MB.
- **Priority:** Could · **Source:** field users

### NFR-008 · Crash reporting
- **Requirement:** The app SHALL report crashes to Firebase Crashlytics without personal data.
- **Priority:** Should · **Source:** quality

### NFR-009 · Automated tests
- **Requirement:** Every Must requirement SHALL have at least one automated test (unit, widget, integration or security-rules test).
- **Priority:** Must · **Source:** TRC-006
