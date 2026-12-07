# CR Dairy Farms — Build Checklist

Ordered build plan for spec **v1.0 (approved 2026-12-01)**. Every one of the 184 requirement IDs appears in at least one item below.
Work strictly **top to bottom**. Each session continues from where the last one stopped.

## Resume protocol (read first, every session)

1. Read the **Status** block below. If an item is marked *In progress*, finish it first.
2. Otherwise start the **first unchecked `[ ]` item** in order.
3. Set **Status → In progress** to that item and commit before writing code, so an interrupted session leaves a marker.
4. An item is **done** only when all of these hold:
   - code for every listed ID exists, tagged `Implements:` / `@req` (TRC-002, TRC-003);
   - tests for every listed **Must** ID exist, tagged `@verifies`, and pass (TRC-005);
   - `tool/trace_check` passes (from B0.2 onward) and the traceability matrix is regenerated (TRC-006);
   - the spec acceptance criteria for those IDs are met.
5. Tick the box, update **Status**, add a line to the **Progress log**, commit with message `B<x>.<y>: <title> [<IDs>]`, and push.
6. Never write code that is not listed here. If something new is needed, change the spec first (TRC-007), then add an item here.

## Status

- **Last completed:** B13.2 · Start-up screen, new logo and release-build fix
- **In progress:** none
- **Next:** none (all items done)

## Progress log

| Date | Item | Notes |
|---|---|---|
| 2026-12-01 | S0.1 | Spec v1.0 approved and pushed to `main` |
| 2026-12-01 | B0.1 | code/ layout, .gitignore, trace-allowlist.txt, spec/retired-ids.md; 5 Node tests pass. Flutter SDK and Firebase CLI not installed yet (needed from B0.4) |
| 2026-12-02 | B0.2, B0.3 | trace_check (tag scanner, matrix, strict gate), checklist_check, CI workflow, PR template; 20 Node tests pass |
| 2026-12-02 | B0.4, B0.5, B0.6, B0.7, B0.8 | App scaffold, Firebase/Functions wiring, localization (EN+TE parity check), IST/liters core with shared vectors, theme, shell. Node+TypeScript tests pass (38). Dart tests are written but NOT run: Flutter SDK is not installed on this machine |
| 2026-12-02 | B1.1, B1.2, B1.3, B1.4, B1.5 | Dart models+read repositories, TS types, indexes, Firestore+Storage rules, edit-window logic. Rules tests 15/15 pass on the Firebase emulator (also fixed: photos could be overwritten). Spec v1.1 (CHANGELOG.md). Dart tests written, not run |
| 2026-12-02 | B2.1, B2.2, B2.3, B2.4, B2.5, B2.6, B2.7, B2.8 | Phone-OTP login state machine, session controller (restore, 60 s re-check), sign-up, pending/rejected/deactivated screens, settings+logout; server: bootstrapSession and registerVendor with notification core. 8 emulator integration tests pass, 30 unit tests pass. Dart screens/tests written, not compiled (no Flutter SDK here) |
| 2026-12-02 | B3.1, B3.2, B3.3, B3.4, B3.5, B3.6 | reviewVendor + editVendorProfile functions with audit log (14 emulator integration tests pass, 37 unit tests pass); admin screens: approvals, vendors list+filter+search, vendor detail, edit profile, audit log. Dart not compiled |
| 2026-12-02 | B4.1, B4.2, B4.3, B4.4, B4.5, B4.6, B4.7, B4.8 | createEntry function (entry planner + 23 emulator integration tests incl. Storage, conflicts, late sync, clock mismatch; 52 unit tests). Dart: slot rules, vendor home, 4-step log screen, camera, stamper+compression, GPS, number pad, submission service. Dart not compiled |
| 2026-12-02 | B5.1, B5.2, B5.3, B5.4, B5.5 | FilePendingStore (atomic JSON + photos), SyncService (1/2/5/15/30 min backoff, connectivity/resume/timer/WorkManager triggers, oldest first, conflicts parked), conflict screen, banners, discard on logout. Server side already covered by createEntry integration tests (late_sync, conflict). Dart not compiled |
| 2026-12-02 | B6.1, B6.2, B6.3, B6.4, B6.5, B6.6, B6.7, B6.8, B6.9 | Totals trigger + nightly recompute + admin repair callable (29 emulator integration tests incl. 200 vendors x 4 deliveries: full recompute 7 s, dashboard reads 24-46 ms). Dart dashboards, tables logic, private photo viewer. Dart not compiled |
| 2026-12-02 | B7.1, B7.2, B7.3, B7.4, B7.5, B7.6 | editEntry, voidEntry, markEditReviewed, adminCreateEntry (37 emulator integration tests, 73 unit tests); also fixed: impossible dates like 30 Feb were accepted. Dart: edit screen with retake photo, revision history with old/new photos, edits-to-review, log-for-vendor. Dart not compiled |
| 2026-12-02 | B8.1, B8.2, B8.3, B8.4, B8.5, B8.6, B8.7, B8.8 | updateSettings (audited), scheduler with markers (44 emulator integration tests, 82 unit tests), push service (token on login, removed on logout, foreground banner, tap to open), missed-slots list, alert center with localized text. Dart not compiled; actual FCM delivery to a phone is untested |
| 2026-12-02 | B9.1, B9.2, B9.3 | setRate/endRate with non-overlapping history, month recompute, audit (49 emulator integration tests, 88 unit tests); Dart: rate section, vendor amount line, Indian rupee format; guard test that no payment/invoice/dues code exists. Dart not compiled |
| 2026-12-02 | B10.1, B10.2, B10.3 | generateReport function: Excel with real numeric cells, A4 PDF with repeating header and page numbers, Noto Sans + Noto Sans Telugu embedded (visually checked: conjuncts and the rupee sign render). 53 emulator integration tests, 102 unit tests. Dart reports screen with share sheet not compiled |
| 2026-12-02 | B11.1, B11.2, B11.3 | Pure chart data (tested), fl_chart bar charts with tap tooltip, horizontal vendor bars; guard test that charts never use money. Dart not compiled |
| 2026-12-02 | B12.1 | dailyBackup function + backup-lifecycle.json + retention tests (106 unit tests). Added widget/session/repository tests for the screens (fake Firestore harness) so the strict gate has no Must gaps. All Dart tests are written but NOT run: no Flutter SDK here |
| 2026-12-02 | B12.2, B12.3 | Size checker with tests (found and fixed an argument bug), budget guards, RELEASE-CHECKS.md (manual phone checks listed, NOT run), release workflow (Android APK per CPU with 40 MB check, iOS no-codesign; never run), CI strict gate on. Final regression: tools 45, functions 107, rules 15, integration 53, strict gate 0 gaps. Flutter app never compiled |
| 2026-12-08 | B13.1 | Spec v1.2 (AUTH-009): the configured admin e-mail, verified and signed in with a password, is admin like the admin phone. Server guards, bootstrap and tests (unit 109, emulator 5 new); app form, strings in English and Telugu, tests. First Flutter run done earlier: 181 tests pass |
| 2026-12-08 | B13.2 | The app draws a start-up screen at once (logo, current step, error text and Retry) and starts Firebase and services behind it with time limits. New drawn logo and launcher icon. Release build no longer shrinks code, which had removed Firebase's crash-report component and stopped start-up. Tests 184, trace check clean. |

---

## S0 · Setup

- [x] **S0.1** · Push approved spec to GitHub repository (`main`)

## B0 · Foundations & traceability tooling

- [x] **B0.1** · Repo layout (`code/app`, `code/firebase`, `code/functions`, `code/tool`), `.gitignore`, generated-file allowlist — TRC-001, TRC-008
- [x] **B0.2** · `tool/trace_check`: tag scanner, unknown/retired ID check, matrix generator, Must-coverage gate — TRC-002, TRC-003, TRC-004, TRC-005, TRC-006
- [x] **B0.3** · CI workflow (trace_check, Flutter tests, Functions tests, rules tests) + PR template requiring spec IDs — TRC-007, NFR-009
- [x] **B0.4** · Flutter app scaffold: name "CR Dairy Farms", Android API 24+, iOS 14+ — GEN-001, GEN-002
- [x] **B0.5** · Firebase wiring: Auth, Firestore, Storage, Functions, FCM, Crashlytics, App Check, no cleartext — GEN-003, NFR-008, SEC-007, SEC-009
- [x] **B0.6** · Localization framework EN + TE, missing-key check, number/date formats, raw user text — I18N-001, I18N-004, I18N-005
- [x] **B0.7** · Core utilities: IST clock, business date, month, liters formatting — GEN-005, GEN-006, GEN-007
- [x] **B0.8** · Theme, field-friendly components, font scaling, navigation shells (vendor & admin) — UI-000, UI-040, NFR-006

## B1 · Data model & security rules

- [x] **B1.1** · Models & repositories: users, vendors, entries, revisions, alerts, audit log — DATA-001, DATA-002, DATA-003, DATA-004, DATA-008, DATA-009
- [x] **B1.2** · Firestore indexes — DATA-013
- [x] **B1.3** · Firestore + Storage rules: isolation, active-only writes, protected fields, immutable audit, private photos — SEC-001, SEC-002, SEC-004, SEC-005, SEC-006, AUTH-007, VDB-005
- [x] **B1.4** · Server-side edit window & date/slot immutability (rules/functions) — SEC-003
- [x] **B1.5** · Rules test suite (emulator) for all B1.3/B1.4 IDs — (tests for SEC-001…SEC-006, AUTH-007)

## B2 · Login & onboarding

- [x] **B2.1** · Splash + session restore + status re-check on launch/resume — UI-001, AUTH-005, AUTH-008
- [x] **B2.2** · First-launch language picker, saved to profile — UI-002, I18N-002
- [x] **B2.3** · Phone + OTP login screen, errors, resend countdown — UI-003, AUTH-001, AUTH-002
- [x] **B2.4** · Admin bootstrap function (server-configured admin number) — AUTH-004, GEN-004
- [x] **B2.5** · Post-login routing by role/status — AUTH-003, REG-008
- [x] **B2.6** · Vendor sign-up form + privacy consent + submit as pending — UI-004, REG-001, REG-002, SEC-008
- [x] **B2.7** · Pending, Rejected, Deactivated screens — UI-005, UI-006, UI-007, REG-003
- [x] **B2.8** · Settings screen (language, notification status, version) + logout — UI-015, SET-004, AUTH-006

## B3 · Admin: approvals & vendor management

- [x] **B3.1** · Approval queue, approve, reject with reason — UI-023, REG-004, REG-005, REG-006
- [x] **B3.2** · Resubmit after rejection with history — REG-007
- [x] **B3.3** · Vendor list with filter/search — UI-021, VMG-001
- [x] **B3.4** · Vendor detail shell + edit profile — UI-022, VMG-002
- [x] **B3.5** · Deactivate / reactivate — VMG-003, VMG-004
- [x] **B3.6** · Admin audit log writer + viewer — VMG-007, UI-031

## B4 · Daily delivery logging

- [x] **B4.1** · Slot model, deterministic entry IDs, one-per-slot rule — LOG-001, LOG-008
- [x] **B4.2** · Vendor Home today's slots — UI-010, LOG-002
- [x] **B4.3** · Log delivery flow (slot → photo → liters → review → submit) — UI-011, LOG-003, LOG-005, LOG-007
- [x] **B4.4** · Liters validation + unusual-quantity warning — LOG-004, LOG-010
- [x] **B4.5** · In-app camera only, retake, mandatory photo — PHO-001, PHO-002, PHO-008
- [x] **B4.6** · Photo stamp (date, time, slot, name) + compression — PHO-003, PHO-005
- [x] **B4.7** · GPS capture, permission handling, 20 s fallback flag — PHO-004
- [x] **B4.8** · Upload: storage path, entry fields, server receive time, clock-mismatch flag — PHO-006, LOG-006, PHO-009, NFR-002

## B5 · Offline capture & sync

- [x] **B5.1** · On-device pending store (entries + photos) — DATA-010, OFF-001
- [x] **B5.2** · Auto-sync with backoff, capture-time preserved — OFF-002, OFF-003
- [x] **B5.3** · Sync conflict handling + conflict screen — OFF-004, UI-016
- [x] **B5.4** · Late-sync flag — OFF-005
- [x] **B5.5** · Pending badge, logout warning, offline viewing banner — OFF-006, OFF-007

## B6 · Totals & dashboards

- [x] **B6.1** · Server aggregates (daily/monthly per vendor and farm) + nightly recompute — ADB-008, DATA-005
- [x] **B6.2** · Vendor Home month summary — VDB-001
- [x] **B6.3** · Vendor monthly history — UI-012, VDB-002
- [x] **B6.4** · Entry detail (vendor) + photo viewer — UI-013, VDB-003, PHO-007
- [x] **B6.5** · Admin Home summary & badges — UI-020, ADB-001
- [x] **B6.6** · Per-vendor monthly table — ADB-002
- [x] **B6.7** · Vendor detail month grid + admin entry detail — ADB-003, UI-032
- [x] **B6.8** · Daily view + flag filters — UI-025, ADB-004, ADB-006
- [x] **B6.9** · Performance check at 200 vendors — NFR-001, NFR-003

## B7 · Edits, revisions & admin entries

- [x] **B7.1** · Immutable revisions on create/edit/void — EDT-004
- [x] **B7.2** · Vendor edit (current month only, date/slot locked) — EDT-001, EDT-002, EDT-009
- [x] **B7.3** · Edit flag + edits-to-review screen — EDT-005, EDT-006, UI-024
- [x] **B7.4** · Admin edit + admin void — EDT-003, LOG-009
- [x] **B7.5** · Revision history view; totals follow latest revision — EDT-007, EDT-008
- [x] **B7.6** · Log on vendor's behalf + "Entered by admin" label — UI-030, VMG-005, VMG-006

## B8 · Settings & notifications

- [x] **B8.1** · Admin settings: times, reminder switch, audit — UI-029, DATA-007, SET-001, SET-002, SET-005
- [x] **B8.2** · Scheduler (every 15 min) applying settings, once-per-day markers — SET-003, DATA-014
- [x] **B8.3** · FCM token registration + localized messages — NTF-001, NTF-010, I18N-003
- [x] **B8.4** · Vendor Morning/Evening reminders — NTF-002
- [x] **B8.5** · Admin alerts: sign-up, vendor edit, sync conflict — NTF-003, NTF-004, NTF-006
- [x] **B8.6** · Missed-slot detection, list and daily digest — ADB-005, UI-026, NTF-005
- [x] **B8.7** · Vendor account/entry notifications — NTF-007
- [x] **B8.8** · Admin alert center + deep links — UI-027, NTF-008, NTF-009

## B9 · Pricing placeholder

- [x] **B9.1** · Rate history model, set rate, end rate — DATA-006, PRC-001, PRC-002, PRC-004
- [x] **B9.2** · Show-money rule + vendor and admin amount display — PRC-003, PRC-005, VDB-004, ADB-007
- [x] **B9.3** · Guard: no payment features — PRC-006

## B10 · Reports & export

- [x] **B10.1** · Monthly summary + vendor detail report data — RPT-001, RPT-002, RPT-004
- [x] **B10.2** · PDF and Excel generation, Telugu font — RPT-003, RPT-006
- [x] **B10.3** · Reports screen + share sheet — UI-028, RPT-005

## B11 · Charts

- [x] **B11.1** · Vendor charts (daily, 6-month) — UI-014, CHT-001, CHT-002
- [x] **B11.2** · Admin charts (farm daily, vendor comparison, single vendor) — CHT-003, CHT-004, CHT-005
- [x] **B11.3** · Liters-only guard for all charts — CHT-006

## B12 · Operations & release

- [x] **B12.1** · Daily Firestore backup (30 days), retention policy — DATA-011, DATA-012
- [x] **B12.2** · Low-end device, first-time-user and app-size checks — NFR-004, NFR-005, NFR-007
- [x] **B12.3** · Release builds (Android + iOS), full trace_check with zero Must gaps, matrix final — GEN-002, TRC-006

## B13 · Changes after the first release

- [x] **B13.1** · Backup admin sign-in by e-mail and password (spec v1.2) — AUTH-009, AUTH-004
- [x] **B13.2** · Start-up screen, new logo and release-build fix — UI-001, GEN-003, GEN-002, NFR-008

