# Traceability Matrix

Generated from `requirements/`. In phase 2 the Code and Tests columns are filled automatically by `tool/trace_check` (TRC-006). A **Must** row with an empty Code or Tests cell blocks release.

| ID | Title | Priority | Code | Tests |
|---|---|---|---|---|
| GEN-001 | App name | Must | — | — |
| GEN-002 | Mobile platforms | Must | — | — |
| GEN-003 | Backend services | Must | — | — |
| GEN-004 | Roles | Must | — | — |
| GEN-005 | Unit of measure | Must | — | — |
| GEN-006 | Business time zone | Must | — | — |
| GEN-007 | Month definition | Must | — | — |
| AUTH-001 | Phone OTP sign-in | Must | — | — |
| AUTH-002 | OTP errors and resend | Must | — | — |
| AUTH-003 | Post-login routing | Must | — | — |
| AUTH-004 | Single admin bootstrap | Must | — | — |
| AUTH-005 | Persistent session | Must | — | — |
| AUTH-006 | Logout | Must | — | — |
| AUTH-007 | Server-side role enforcement | Must | — | — |
| AUTH-008 | Status re-check | Must | — | — |
| REG-001 | Sign-up form | Must | — | — |
| REG-002 | Submit sign-up | Must | — | — |
| REG-003 | Pending state | Must | — | — |
| REG-004 | Approval queue | Must | — | — |
| REG-005 | Approve | Must | — | — |
| REG-006 | Reject with reason | Must | — | — |
| REG-007 | Resubmit after rejection | Should | — | — |
| REG-008 | One account per phone number | Must | — | — |
| VMG-001 | Vendor list | Must | — | — |
| VMG-002 | Edit vendor profile | Must | — | — |
| VMG-003 | Deactivate vendor | Must | — | — |
| VMG-004 | Reactivate vendor | Must | — | — |
| VMG-005 | Log on vendor's behalf | Must | — | — |
| VMG-006 | Vendor sees admin entries | Must | — | — |
| VMG-007 | Admin audit log | Should | — | — |
| LOG-001 | Delivery slots | Must | — | — |
| LOG-002 | Today's slots on Vendor Home | Must | — | — |
| LOG-003 | Log delivery flow | Must | — | — |
| LOG-004 | Liters validation | Must | — | — |
| LOG-005 | Today only (vendor) | Must | — | — |
| LOG-006 | Entry contents | Must | — | — |
| LOG-007 | Submit confirmation | Must | — | — |
| LOG-008 | Slot uniqueness enforced by server | Must | — | — |
| LOG-009 | No delete; admin void | Must | — | — |
| LOG-010 | Unusual quantity warning | Could | — | — |
| PHO-001 | Photo mandatory for vendor entries | Must | — | — |
| PHO-002 | Camera only | Must | — | — |
| PHO-003 | Date/time stamp on photo | Must | — | — |
| PHO-004 | GPS location | Must | — | — |
| PHO-005 | Photo compression | Must | — | — |
| PHO-006 | Photo storage and access | Must | — | — |
| PHO-007 | Photo viewer | Must | — | — |
| PHO-008 | Retake before submit | Must | — | — |
| PHO-009 | Clock tamper check | Should | — | — |
| EDT-001 | Vendor edit | Must | — | — |
| EDT-002 | Previous months locked for vendors | Must | — | — |
| EDT-003 | Admin edit | Must | — | — |
| EDT-004 | Immutable revisions | Must | — | — |
| EDT-005 | Admin flagged on vendor edit | Must | — | — |
| EDT-006 | Edit review list | Must | — | — |
| EDT-007 | Revision history view | Should | — | — |
| EDT-008 | Totals follow latest value | Must | — | — |
| EDT-009 | Date and slot immutable | Must | — | — |
| OFF-001 | Save offline | Must | — | — |
| OFF-002 | Automatic sync | Must | — | — |
| OFF-003 | Original capture time kept | Must | — | — |
| OFF-004 | Sync conflict | Must | — | — |
| OFF-005 | Late sync flag | Must | — | — |
| OFF-006 | Unsynced data protection | Must | — | — |
| OFF-007 | Offline viewing | Should | — | — |
| VDB-001 | Vendor Home summary | Must | — | — |
| VDB-002 | Monthly history | Must | — | — |
| VDB-003 | Entry detail (vendor) | Must | — | — |
| VDB-004 | Amount (when priced) | Should | — | — |
| VDB-005 | Own data only | Must | — | — |
| ADB-001 | Admin Home summary | Must | — | — |
| ADB-002 | Per-vendor monthly table | Must | — | — |
| ADB-003 | Vendor detail (admin) | Must | — | — |
| ADB-004 | Daily view | Must | — | — |
| ADB-005 | Missed slots list | Must | — | — |
| ADB-006 | Flag filter | Should | — | — |
| ADB-007 | Money columns only when priced | Should | — | — |
| ADB-008 | Server-maintained totals | Must | — | — |
| PRC-001 | Set rate per vendor | Should | — | — |
| PRC-002 | Rate history | Should | — | — |
| PRC-003 | Hide money when not fully priced | Must | — | — |
| PRC-004 | End a rate | Could | — | — |
| PRC-005 | Vendor sees amount | Should | — | — |
| PRC-006 | No payment features | Must | — | — |
| NTF-001 | Push channel | Must | — | — |
| NTF-002 | Vendor daily reminders | Must | — | — |
| NTF-003 | Admin alert: new sign-up | Must | — | — |
| NTF-004 | Admin alert: vendor edit | Must | — | — |
| NTF-005 | Admin alert: missed slots digest | Must | — | — |
| NTF-006 | Admin alert: sync conflict | Should | — | — |
| NTF-007 | Vendor account & entry notifications | Must | — | — |
| NTF-008 | Admin alert center | Must | — | — |
| NTF-009 | Deep links | Should | — | — |
| NTF-010 | Language of notifications | Must | — | — |
| RPT-001 | Monthly summary report | Must | — | — |
| RPT-002 | Vendor detail report | Must | — | — |
| RPT-003 | Formats | Must | — | — |
| RPT-004 | Report header and rules | Must | — | — |
| RPT-005 | Share/save | Must | — | — |
| RPT-006 | Report language | Should | — | — |
| CHT-001 | Vendor: daily chart | Should | — | — |
| CHT-002 | Vendor: 6-month trend | Could | — | — |
| CHT-003 | Admin: daily farm total | Should | — | — |
| CHT-004 | Admin: vendor comparison | Should | — | — |
| CHT-005 | Admin: single vendor daily chart | Could | — | — |
| CHT-006 | Liters only | Must | — | — |
| SET-001 | Reminder and cutoff times (admin) | Must | — | — |
| SET-002 | Reminder on/off (admin) | Should | — | — |
| SET-003 | Settings take effect | Must | — | — |
| SET-004 | Common user settings | Must | — | — |
| SET-005 | Settings audit | Should | — | — |
| I18N-001 | Two languages | Must | — | — |
| I18N-002 | Choosing language | Must | — | — |
| I18N-003 | Server messages localized | Must | — | — |
| I18N-004 | Numbers and dates | Must | — | — |
| I18N-005 | User text not translated | Must | — | — |
| UI-000 | Navigation structure | Must | — | — |
| UI-040 | Field-friendly design | Must | — | — |
| UI-001 | Splash | Must | — | — |
| UI-002 | Language picker | Must | — | — |
| UI-003 | Login (phone + OTP) | Must | — | — |
| UI-004 | Sign-up form | Must | — | — |
| UI-005 | Pending approval | Must | — | — |
| UI-006 | Rejected | Must | — | — |
| UI-007 | Deactivated | Must | — | — |
| UI-010 | Vendor Home | Must | — | — |
| UI-011 | Log delivery | Must | — | — |
| UI-012 | History | Must | — | — |
| UI-013 | Entry detail | Must | — | — |
| UI-014 | Vendor charts | Should | — | — |
| UI-015 | Settings | Must | — | — |
| UI-016 | Sync conflict | Must | — | — |
| UI-020 | Admin Home | Must | — | — |
| UI-021 | Vendors | Must | — | — |
| UI-022 | Vendor detail | Must | — | — |
| UI-023 | Approvals | Must | — | — |
| UI-024 | Edits to review | Must | — | — |
| UI-025 | Daily view | Must | — | — |
| UI-026 | Missed slots | Must | — | — |
| UI-027 | Alerts | Must | — | — |
| UI-028 | Reports | Must | — | — |
| UI-029 | Admin settings | Must | — | — |
| UI-030 | Log on behalf | Must | — | — |
| UI-031 | Audit log | Should | — | — |
| UI-032 | Entry detail (admin) | Must | — | — |
| SEC-001 | Data isolation | Must | — | — |
| SEC-002 | Only active vendors write | Must | — | — |
| SEC-003 | Server-side edit window | Must | — | — |
| SEC-004 | Protected fields | Must | — | — |
| SEC-005 | Immutable audit data | Must | — | — |
| SEC-006 | Private photos | Must | — | — |
| SEC-007 | App Check | Should | — | — |
| SEC-008 | Privacy notice and consent | Must | — | — |
| SEC-009 | Transport security | Must | — | — |
| DATA-001 | users/{uid} | Must | — | — |
| DATA-002 | vendors/{uid} | Must | — | — |
| DATA-003 | entries/{vendorId_yyyyMMdd_slot} | Must | — | — |
| DATA-004 | entries/{id}/revisions/{n} | Must | — | — |
| DATA-005 | totals | Must | — | — |
| DATA-006 | rates/{vendorId}/history/{id} | Should | — | — |
| DATA-007 | settings/app | Must | — | — |
| DATA-008 | alerts/{id} | Must | — | — |
| DATA-009 | auditLog/{id} | Should | — | — |
| DATA-010 | Local pending store | Must | — | — |
| DATA-011 | Backups | Should | — | — |
| DATA-012 | Retention | Must | — | — |
| DATA-013 | Indexes | Must | — | — |
| NFR-001 | Screen load time | Must | — | — |
| NFR-002 | Submission time | Must | — | — |
| NFR-003 | Scale | Must | — | — |
| NFR-004 | Low-end devices | Should | — | — |
| NFR-005 | Usability | Should | — | — |
| NFR-006 | Accessibility | Should | — | — |
| NFR-007 | App size | Could | — | — |
| NFR-008 | Crash reporting | Should | — | — |
| NFR-009 | Automated tests | Must | — | — |
| TRC-001 | Permanent IDs | Must | — | — |
| TRC-002 | File header | Must | — | — |
| TRC-003 | Unit tags | Must | — | — |
| TRC-004 | No untraced code | Must | — | — |
| TRC-005 | Test tags | Must | — | — |
| TRC-006 | Generated matrix and coverage gate | Must | — | — |
| TRC-007 | Spec first | Must | — | — |
| TRC-008 | Excluded files | Must | — | — |
