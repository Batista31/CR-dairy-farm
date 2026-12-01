# SEC — Security & Privacy

### SEC-001 · Data isolation
- **Requirement:** Firestore and Storage security rules SHALL let a vendor read only their own user, vendor, entry, revision, total and photo data; the admin SHALL be able to read all.
- **Acceptance criteria:**
  1. Rules unit tests prove vendor A cannot read vendor B's entries or photos.
- **Priority:** Must · **Source:** D-03

### SEC-002 · Only active vendors write
- **Requirement:** Security rules SHALL deny entry create/edit for vendors whose status is not `active`.
- **Acceptance criteria:**
  1. Pending, rejected and deactivated tokens are denied in rules tests.
- **Priority:** Must · **Source:** D-05, D-15

### SEC-003 · Server-side edit window
- **Requirement:** The current-month edit window and date/slot immutability SHALL be enforced on the server using server time.
- **Acceptance criteria:**
  1. Changing the phone date does not allow editing an older month.
- **Priority:** Must · **Source:** D-09

### SEC-004 · Protected fields
- **Requirement:** Clients SHALL NOT be able to set or change `role`, `status`, `enteredBy`, server timestamps, flags, totals or revision numbers; these are set by Cloud Functions or validated by rules.
- **Acceptance criteria:**
  1. A vendor writing `flags: []` to clear an edit flag is denied.
- **Priority:** Must · **Source:** D-08

### SEC-005 · Immutable audit data
- **Requirement:** Revisions and audit-log records SHALL NOT be updatable or deletable by any client.
- **Acceptance criteria:**
  1. Rules deny update/delete for both admin and vendor tokens.
- **Priority:** Must · **Source:** D-08

### SEC-006 · Private photos
- **Requirement:** Photos SHALL be accessible only through authenticated Storage access; no public download URLs SHALL be stored or shared.
- **Acceptance criteria:**
  1. Unauthenticated request for a photo path is denied.
- **Priority:** Must · **Source:** D-10

### SEC-007 · App Check
- **Requirement:** Firebase App Check SHALL be enforced on Firestore, Storage and Functions.
- **Acceptance criteria:**
  1. Requests without a valid App Check token are rejected in production.
- **Priority:** Should · **Source:** security

### SEC-008 · Privacy notice and consent
- **Requirement:** The sign-up screen SHALL show a short privacy notice explaining that name, shop, address, phone, delivery photos and location are collected to record deliveries, and require consent.
- **Acceptance criteria:**
  1. Consent time stored on the vendor record.
- **Priority:** Must · **Source:** D-10

### SEC-009 · Transport security
- **Requirement:** All network traffic SHALL use TLS (Firebase default); the app SHALL NOT allow cleartext HTTP.
- **Acceptance criteria:**
  1. Android network security config disallows cleartext.
- **Priority:** Must · **Source:** security
