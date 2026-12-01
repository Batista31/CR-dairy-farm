# CR Dairy Farms — Spec Overview for Approval

**Spec version:** 1.0 · **Date:** 2026-12-01 · **Status:** APPROVED by owner on 2026-12-01 · **Build:** see [BUILD-CHECKLIST](../BUILD-CHECKLIST.md)

## 1. What the app does

A Flutter phone app (Android + iPhone) on Firebase, used by **one admin** (the farm) and **many vendors** (clients who receive milk).

**Vendor**
1. Signs up with phone number + OTP → waits for admin approval.
2. Each day logs every delivery: picks a slot (Morning / Evening / up to 2 Extra) → takes a **live camera photo** (date/time/slot/name stamped on it, GPS recorded) → enters **liters** → submits.
3. Works without signal: entry is saved on the phone and uploads later.
4. Sees this month's total liters, day-by-day history for any month, and charts.
5. Can edit liters/photo of entries **in the current month only** — every edit flags the admin.
6. Gets reminders if Morning/Evening is not logged.

**Admin**
1. Approves or rejects (with reason) new vendors; edits, deactivates, reactivates vendors.
2. Sees liters per vendor per day and per month, farm totals, logged vs expected, missed slots.
3. Reviews every vendor edit (old vs new, side by side) and marks it reviewed.
4. Can log, edit or void an entry on a vendor's behalf (always recorded).
5. Optionally sets a price per liter per vendor — money is shown **only** if a price is set.
6. Exports monthly reports as PDF or Excel and shares them.
7. Sets reminder and "missed" times; app is in English and Telugu.

## 2. Requirement families

| Family | What it covers | Reqs | Must | Should | Could |
|---|---|---|---|---|---|
| GEN | App name, platforms, Firebase, liters, IST time | 7 | 7 | – | – |
| AUTH | Phone OTP login, roles, single admin, session | 8 | 8 | – | – |
| REG | Vendor sign-up, approval queue, reject with reason | 8 | 7 | 1 | – |
| VMG | Vendor list, edit, deactivate, log on behalf, audit log | 7 | 6 | 1 | – |
| LOG | Slots, logging flow, liters rules, void | 10 | 9 | – | 1 |
| PHO | Camera-only, stamp, GPS, compression, viewer | 9 | 8 | 1 | – |
| EDT | Vendor/admin edits, revisions, admin edit flags | 9 | 8 | 1 | – |
| OFF | Offline save, auto-sync, conflicts, late sync | 7 | 6 | 1 | – |
| VDB | Vendor home, monthly history, entry detail | 5 | 4 | 1 | – |
| ADB | Admin home, per-vendor table, daily view, missed slots | 8 | 6 | 2 | – |
| PRC | Price-per-liter placeholder (hidden if not set) | 6 | 2 | 3 | 1 |
| NTF | Reminders, admin alerts, alert center | 10 | 8 | 2 | – |
| RPT | Monthly & vendor reports, PDF/Excel, share | 6 | 5 | 1 | – |
| CHT | Vendor & admin charts (liters only) | 6 | 1 | 3 | 2 |
| SET | Reminder/cutoff times, language, logout | 5 | 3 | 2 | – |
| I18N | English + Telugu | 5 | 5 | – | – |
| UI | 27 screens + navigation + field-friendly design | 29 | 27 | 2 | – |
| SEC | Data isolation, server-side rules, privacy consent | 9 | 8 | 1 | – |
| DATA | Firestore collections, backups, retention | 13 | 10 | 3 | – |
| NFR | Speed, scale, low-end phones, tests | 9 | 4 | 4 | 1 |
| TRC | Every line of code tagged to a requirement; CI gate | 8 | 8 | – | – |
| **Total** | | **184** | **150** | **29** | **5** |

## 3. How "no code without a requirement" is enforced (TRC)

- Every file starts with `Implements: <IDs>`; every class/function/rule has `@req <ID>`; every test has `@verifies <ID>`.
- A CI tool fails the build if any code is untagged, tags an unknown ID, or any **Must** requirement has no code or no test.
- The [traceability matrix](traceability-matrix.md) lists all 184 IDs now; code/test columns fill in during the build phase.
- New features go into the spec first, then code.

## 4. Assumptions I made — please confirm or change

| ID | Assumption |
|---|---|
| A-01 | All days/months use Indian Standard Time. |
| A-02 | Liters: 0.1 to 9,999.9 per entry, one decimal place. |
| A-03 | The admin's phone number is fixed at setup; nobody can become admin from the app. |
| A-04 | Vendors log only for **today**; past dates only by admin "on behalf". |
| A-05 | Vendors cannot delete entries; admin can **void** with a reason. |
| A-06 | Admin "log on behalf": photo optional, note mandatory. |
| A-07 | Location permission required; if GPS can't get a fix in 20 s, entry allowed but flagged. |
| A-08 | Reminders and "missed" checks apply only to Morning and Evening, not extra slots. |
| A-09 | When a price is set, the **vendor also sees** their monthly amount. |
| A-10 | A vendor's phone number can't be changed; they re-register with the new number. |
| A-11 | Date and slot of an entry can't be edited (only liters and photo). |
| A-12 | All data and photos kept indefinitely for now. |
| A-13 | Up to 200 vendors. |

## 5. Not in this release

Separate dispatch log by the farm · payments/invoices/dues · multiple admins or staff · languages beyond English/Telugu · web/desktop app.

## 6. Approval checklist

- [x] Section 1 matches how the farm and vendors will use the app
- [x] Assumptions A-01 … A-13 accepted (or corrections listed)
- [x] Priorities (Must / Should / Could) acceptable
- [x] Out-of-scope list acceptable
- [x] Approved to start the build phase

Full detail: [README](README.md) · [Decisions & assumptions](00-decisions-and-assumptions.md) · [Requirements](requirements/) · [Traceability matrix](traceability-matrix.md)
