# UI — Screens & Navigation

Each screen is a requirement; the behavior inside it is specified by the linked requirements.

## Navigation

### UI-000 · Navigation structure
- **Requirement:** Vendors SHALL have a bottom navigation with Home, History, Charts, Settings. The admin SHALL have a bottom navigation with Home, Vendors, Daily, Reports, Settings.
- **Acceptance criteria:**
  1. Approvals, Edits to review, Missed slots and Alerts open from Admin Home badges.
- **Priority:** Must · **Source:** problem statement

## Common screens

| ID | Screen | Contents / behavior | Requirements | Priority |
|---|---|---|---|---|
| UI-001 | Splash | App name, logo; checks session & status | GEN-001, AUTH-005, AUTH-008 | Must |
| UI-002 | Language picker | English / తెలుగు, first launch only | I18N-002 | Must |
| UI-003 | Login (phone + OTP) | Phone entry, OTP entry, resend countdown | AUTH-001, AUTH-002 | Must |
| UI-004 | Sign-up form | Vendor details + consent | REG-001, REG-002, SEC-008 | Must |
| UI-005 | Pending approval | Submitted details, Refresh | REG-003 | Must |
| UI-006 | Rejected | Reason, Edit and resubmit | REG-006, REG-007 | Must |
| UI-007 | Deactivated | Message to contact the farm | VMG-003 | Must |

## Vendor screens

| ID | Screen | Contents / behavior | Requirements | Priority |
|---|---|---|---|---|
| UI-010 | Vendor Home | Month total, today's slots, pending-sync badge, Log delivery button, amount if priced | VDB-001, LOG-002, OFF-006, VDB-004 | Must |
| UI-011 | Log delivery | Slot → camera (stamp + GPS) → liters → review → submit | LOG-003, LOG-004, LOG-010, PHO-001…PHO-005, PHO-008, OFF-001 | Must |
| UI-012 | History | Month picker, day-by-day list, month total | VDB-002 | Must |
| UI-013 | Entry detail | Photo, liters, labels, Edit, revision history | VDB-003, PHO-007, EDT-001, EDT-007 | Must |
| UI-014 | Vendor charts | Daily chart, 6-month trend | CHT-001, CHT-002 | Should |
| UI-015 | Settings | Language, notifications, version, logout | SET-004, AUTH-006 | Must |
| UI-016 | Sync conflict | Both values, choose free slot | OFF-004 | Must |

## Admin screens

| ID | Screen | Contents / behavior | Requirements | Priority |
|---|---|---|---|---|
| UI-020 | Admin Home | Today/month totals, logged vs expected, badges, charts | ADB-001, CHT-003, CHT-004 | Must |
| UI-021 | Vendors | List, filter, search | VMG-001 | Must |
| UI-022 | Vendor detail | Profile, actions, month grid, rate, chart | ADB-003, VMG-002…VMG-005, PRC-001, CHT-005 | Must |
| UI-023 | Approvals | Pending queue, approve/reject | REG-004…REG-006 | Must |
| UI-024 | Edits to review | Old vs new, mark reviewed | EDT-006 | Must |
| UI-025 | Daily view | Date picker, all vendors' slots | ADB-004, ADB-006 | Must |
| UI-026 | Missed slots | Vendor/date/slot list | ADB-005 | Must |
| UI-027 | Alerts | Alert center | NTF-008 | Must |
| UI-028 | Reports | Type, month, vendor, PDF/Excel, share | RPT-001…RPT-005 | Must |
| UI-029 | Admin settings | Times, reminder switch + common settings | SET-001…SET-004 | Must |
| UI-030 | Log on behalf | Vendor, date, slot, liters, note, optional photo | VMG-005 | Must |
| UI-031 | Audit log | Filter by vendor | VMG-007 | Should |
| UI-032 | Entry detail (admin) | Photo, GPS map link, timestamps, flags, revisions, Edit, Void | ADB-003, EDT-003, LOG-009, PHO-004 | Must |

### UI-040 · Field-friendly design
- **Requirement:** Screens SHALL use large touch targets (≥48 dp), high-contrast colors readable outdoors, and a large numeric keypad for liters.
- **Acceptance criteria:**
  1. Passes Flutter accessibility guideline tests for tap target size and contrast.
- **Priority:** Must · **Source:** NFR-005
