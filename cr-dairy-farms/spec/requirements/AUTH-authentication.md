# AUTH — Authentication & Roles

### AUTH-001 · Phone OTP sign-in
- **Requirement:** Users SHALL sign in with a mobile number and a one-time SMS code (Firebase Phone Auth).
- **Acceptance criteria:**
  1. Country code defaults to +91; the number field accepts exactly 10 digits.
  2. "Send OTP" is disabled until a valid number is entered.
  3. A correct 6-digit code signs the user in.
- **Priority:** Must · **Source:** D-04

### AUTH-002 · OTP errors and resend
- **Requirement:** The OTP screen SHALL show clear errors for wrong/expired codes and allow resending after 30 seconds.
- **Acceptance criteria:**
  1. Wrong code → "Incorrect code, try again"; code field cleared.
  2. Expired code → "Code expired, tap Resend".
  3. Resend is disabled with a visible countdown for 30 s after each send.
  4. Firebase rate-limit errors show "Too many attempts, try later".
- **Priority:** Must · **Source:** D-04

### AUTH-003 · Post-login routing
- **Requirement:** After sign-in, the app SHALL route the user by role and status.
- **Acceptance criteria:**
  1. Admin → Admin Home (UI-020).
  2. Vendor `active` → Vendor Home (UI-010).
  3. Vendor `pending` → Pending Approval screen (UI-005).
  4. Vendor `rejected` → Rejected screen with reason (UI-006).
  5. Vendor `deactivated` → Deactivated screen (UI-007).
  6. Number with no account → Sign-up form (UI-004).
- **Priority:** Must · **Source:** D-04, D-05

### AUTH-004 · Single admin bootstrap
- **Requirement:** The admin role SHALL be assigned only server-side to the pre-configured admin identity: the admin phone number and, optionally, the one backup admin e-mail address of AUTH-009. The app SHALL provide no way to become admin.
- **Acceptance criteria:**
  1. The admin phone number (and the optional admin e-mail) is stored in server configuration, not in the app.
  2. A server function sets the `role=admin` custom claim for that identity on first sign-in.
  3. Any attempt by a client to write `role` is rejected by security rules.
- **Priority:** Must · **Source:** A-03

### AUTH-005 · Persistent session
- **Requirement:** A signed-in user SHALL stay signed in across app restarts until they log out.
- **Acceptance criteria:**
  1. Killing and reopening the app lands on the user's home screen without OTP.
- **Priority:** Must · **Source:** usability

### AUTH-006 · Logout
- **Requirement:** Users SHALL be able to log out from Settings.
- **Acceptance criteria:**
  1. Logout returns to the login screen and clears cached data for that user.
  2. Logout with unsynced entries follows OFF-006.
- **Priority:** Must · **Source:** usability

### AUTH-007 · Server-side role enforcement
- **Requirement:** Role and status SHALL be enforced by Firebase custom claims and security rules, not only by the app UI.
- **Acceptance criteria:**
  1. A vendor token calling admin-only reads/writes directly against Firestore is denied.
- **Priority:** Must · **Source:** SEC-001

### AUTH-008 · Status re-check
- **Requirement:** The app SHALL re-check the user's status on every launch and resume, and immediately reflect changes (approval, rejection, deactivation).
- **Acceptance criteria:**
  1. A vendor deactivated while the app is open is moved to the Deactivated screen on next resume (or within 60 s while open), and can no longer submit entries.
- **Priority:** Must · **Source:** D-15

### AUTH-009 · Backup admin sign-in by e-mail
- **Requirement:** The admin SHALL be able to sign in with a second, configured identity: an e-mail address and password, for the case where the admin phone cannot receive SMS.
- **Acceptance criteria:**
  1. The login screen offers "Admin sign-in with e-mail", which opens an e-mail and password form; there is no sign-up for it in the app.
  2. The admin e-mail is stored in server configuration (`ADMIN_EMAIL`), not in the app. The farm creates that Firebase account itself and sets its password through the password-reset e-mail.
  3. A caller is admin by e-mail only if the server sees the configured address, verified, signed in with a password; any other e-mail account has no role and no access.
  4. An admin signed in by e-mail has exactly the powers of the phone admin and cannot register as a vendor.
  5. A wrong password, an unknown account, too many attempts and no connection each show their own clear message in the user's language.
- **Priority:** Must · **Source:** user request, 2026-12-08
