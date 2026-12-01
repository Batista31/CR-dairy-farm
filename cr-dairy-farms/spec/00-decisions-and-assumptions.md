# Decisions and Assumptions

## Owner decisions (confirmed 2026-12-01)

| ID | Topic | Decision |
|---|---|---|
| D-01 | App name | **CR Dairy Farms** |
| D-02 | Platform | Flutter, one codebase for Android and iOS |
| D-03 | Backend | Firebase (Authentication, Firestore, Storage, Cloud Functions, Cloud Messaging) |
| D-04 | Login | Phone number + SMS OTP for admin and vendors |
| D-05 | Onboarding | Vendors self-register; admin approves or rejects |
| D-06 | "Milk sent" figure | Comes only from vendor logs. Admin's per-vendor totals = sum of that vendor's entries. No separate dispatch log. |
| D-07 | Entries per day | Morning slot + Evening slot, plus up to 2 extra slots per day (max 4) |
| D-08 | Editing | Vendor can change their entries; admin is flagged on every change |
| D-09 | Edit window | Vendor can edit only entries in the current calendar month |
| D-10 | Photo | Camera only (no gallery), date/time stamped on the photo, GPS location recorded |
| D-11 | Pricing | Placeholder: admin can set a price per liter for each vendor. If no price is set, no money is shown anywhere — liters only. |
| D-12 | Languages | English and Telugu, switchable |
| D-13 | Extras | Daily log reminders to vendors; alerts to admin; PDF/Excel export; charts on dashboards |
| D-14 | Offline | Entries are saved on the phone without signal and synced automatically later |
| D-15 | Admin tools | Deactivate/reactivate vendors, log on a vendor's behalf, edit vendor profile, reject signups with a reason |
| D-16 | Timings | Admin sets reminder and "missed" times in settings. Defaults: morning reminder 09:00, evening reminder 20:00, missed cutoff 23:59 |
| D-17 | Phase | Specification delivered first, then build |
| D-18 | Approval | Spec v1.0 approved by owner on 2026-12-01, including assumptions A-01 … A-13 |

## Assumptions — accepted with spec approval (D-18)

Each assumption is used by the requirements shown. If you change one, those requirements are updated.

| ID | Assumption | Used by |
|---|---|---|
| A-01 | All day and month boundaries use Indian Standard Time (Asia/Kolkata), regardless of the phone's time zone. | GEN-006, GEN-007 |
| A-02 | Liters are entered with up to 1 decimal place, from 0.1 to 9,999.9 per entry. | LOG-004 |
| A-03 | The single admin's phone number is set once at installation (server-side). Nobody can make themselves admin from the app. | AUTH-004 |
| A-04 | A vendor can log only for today's date. Past dates can be logged only by the admin "on behalf". (Offline entries keep the date they were captured.) | LOG-005, OFF-003 |
| A-05 | Vendors cannot delete entries. The admin can **void** an entry with a reason; voided entries are excluded from totals but stay visible. | LOG-009 |
| A-06 | When the admin logs on a vendor's behalf, a photo is optional but a note is mandatory. | VMG-005 |
| A-07 | Location permission is required to log. If GPS cannot get a fix within 20 seconds, the entry is still allowed but flagged "GPS unavailable" for the admin. | PHO-004 |
| A-08 | Reminders and "missed" checks apply only to Morning and Evening slots, not the extra slots. | NTF-002, ADB-005 |
| A-09 | When a price is set, the vendor also sees their monthly amount (not only the admin). | PRC-005, VDB-004 |
| A-10 | A vendor's phone number cannot be changed (it is their login). To change it, the old account is deactivated and the vendor registers again. | VMG-002 |
| A-11 | Date and slot of an entry cannot be edited; only liters and photo. A wrong slot is fixed by the admin voiding and re-entering. | EDT-009 |
| A-12 | All data and photos are kept indefinitely in this release; a retention policy can be added later. | DATA-012 |
| A-13 | Scale: up to 200 vendors. | NFR-003 |
