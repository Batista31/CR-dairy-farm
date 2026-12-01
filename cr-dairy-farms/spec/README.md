# CR Dairy Farms — Requirements Specification

**Version:** 1.1 · **Date:** 2026-12-02 · **Status:** v1.0 APPROVED 2026-12-01; v1.1 adds implementation detail only, see [CHANGELOG.md](CHANGELOG.md). Build order: [../BUILD-CHECKLIST.md](../BUILD-CHECKLIST.md)

## 1. Purpose

CR Dairy Farms supplies milk to several client vendors every day. This app lets:

- **Vendors** log every delivery they receive (a live photo of the milk + liters received), and see how much they have received in a month.
- **The Admin** (one farm owner/manager) see how many liters went to each vendor, per day and per month, review vendor changes, and manage vendors.

## 2. Document map

| File | Contents |
|---|---|
| [OVERVIEW.md](OVERVIEW.md) | One-page summary for owner approval |
| [00-decisions-and-assumptions.md](00-decisions-and-assumptions.md) | Decisions taken with the owner (D-xx) and assumptions awaiting confirmation (A-xx) |
| [01-glossary.md](01-glossary.md) | Terms used in this spec |
| [requirements/](requirements/) | One file per requirement family (below) |
| [CHANGELOG.md](CHANGELOG.md) | Every change to the spec after approval |
| [retired-ids.md](retired-ids.md) | Registry of retired requirement IDs (TRC-001) |
| [traceability-matrix.md](traceability-matrix.md) | Every requirement ID → code → tests (code/tests columns filled in phase 2) |

## 3. Requirement families

| Prefix | Family | File |
|---|---|---|
| GEN | General & platform | [GEN-general.md](requirements/GEN-general.md) |
| AUTH | Authentication & roles | [AUTH-authentication.md](requirements/AUTH-authentication.md) |
| REG | Vendor self-registration & approval | [REG-registration.md](requirements/REG-registration.md) |
| VMG | Vendor management (admin) | [VMG-vendor-management.md](requirements/VMG-vendor-management.md) |
| LOG | Daily delivery logging | [LOG-delivery-logging.md](requirements/LOG-delivery-logging.md) |
| PHO | Photo evidence (camera, stamp, GPS) | [PHO-photo-evidence.md](requirements/PHO-photo-evidence.md) |
| EDT | Entry edits & audit trail | [EDT-edits-audit.md](requirements/EDT-edits-audit.md) |
| OFF | Offline capture & sync | [OFF-offline-sync.md](requirements/OFF-offline-sync.md) |
| VDB | Vendor dashboard & history | [VDB-vendor-dashboard.md](requirements/VDB-vendor-dashboard.md) |
| ADB | Admin dashboard & monitoring | [ADB-admin-dashboard.md](requirements/ADB-admin-dashboard.md) |
| PRC | Pricing placeholder | [PRC-pricing.md](requirements/PRC-pricing.md) |
| NTF | Notifications & alerts | [NTF-notifications.md](requirements/NTF-notifications.md) |
| RPT | Reports & export | [RPT-reports.md](requirements/RPT-reports.md) |
| CHT | Charts | [CHT-charts.md](requirements/CHT-charts.md) |
| SET | Settings | [SET-settings.md](requirements/SET-settings.md) |
| I18N | Languages (English + Telugu) | [I18N-localization.md](requirements/I18N-localization.md) |
| UI | Screens & navigation | [UI-screens.md](requirements/UI-screens.md) |
| SEC | Security & privacy | [SEC-security.md](requirements/SEC-security.md) |
| DATA | Data model & retention | [DATA-data-model.md](requirements/DATA-data-model.md) |
| NFR | Non-functional (performance, quality) | [NFR-non-functional.md](requirements/NFR-non-functional.md) |
| TRC | Traceability rules (spec ↔ code) | [TRC-traceability.md](requirements/TRC-traceability.md) |

## 4. Requirement format

Every requirement is written as:

```
### <FAMILY>-<NNN> · <Title>
- Requirement: one testable "SHALL" statement
- Acceptance criteria: numbered, verifiable checks
- Priority: Must | Should | Could
- Source: D-xx (owner decision) or A-xx (assumption) or derived requirement ID
```

- **Must** — required for first release. CI blocks release if not implemented and tested.
- **Should** — planned for first release; may slip with owner approval.
- **Could** — nice to have.

IDs are permanent. A removed requirement is marked **Retired**, never deleted or renumbered (TRC-001).

## 5. Out of scope (this release)

- Recording quantity dispatched by the farm separately from vendor logs (D-05).
- Payments, invoices, collections, GST (PRC is a display-only placeholder, D-10).
- Multiple admins / staff roles (GEN-004).
- Languages other than English and Telugu (D-12).
- Web or desktop versions.
