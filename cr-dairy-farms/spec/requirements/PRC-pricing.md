# PRC — Pricing Placeholder

> Display-only. No payments, invoices, dues or collections in this release.

### PRC-001 · Set rate per vendor
- **Requirement:** The admin SHALL be able to set a price per liter (INR, 2 decimals, > 0) for each vendor with an effective-from date (default today).
- **Acceptance criteria:**
  1. Rate form on vendor detail; validation errors for 0, negative or >2 decimals.
  2. Recorded in the audit log.
- **Priority:** Should · **Source:** D-11

### PRC-002 · Rate history
- **Requirement:** Rate changes SHALL be kept as history; each entry's amount SHALL use the rate effective on its business date.
- **Acceptance criteria:**
  1. Rate ₹50 from 1st and ₹55 from 16th → entries before the 16th priced at ₹50, after at ₹55.
- **Priority:** Should · **Source:** D-11

### PRC-003 · Hide money when not fully priced
- **Requirement:** An amount SHALL be shown for a vendor's month only if every non-voided entry in that month has an applicable rate; otherwise only liters SHALL be shown.
- **Acceptance criteria:**
  1. Vendor with no rate ever: no amount anywhere (screens, charts, reports).
  2. Admin sees a small note "Rate missing for some days" for partly priced months; vendor sees nothing.
- **Priority:** Must · **Source:** D-11

### PRC-004 · End a rate
- **Requirement:** The admin SHALL be able to end a vendor's rate from a date, after which entries are unpriced.
- **Acceptance criteria:**
  1. Recorded in rate history and audit log.
- **Priority:** Could · **Source:** D-11

### PRC-005 · Vendor sees amount
- **Requirement:** When PRC-003 allows, the vendor SHALL see their month amount and rate.
- **Acceptance criteria:**
  1. See VDB-004.
- **Priority:** Should · **Source:** A-09

### PRC-006 · No payment features
- **Requirement:** The system SHALL NOT record payments, dues or invoices in this release.
- **Acceptance criteria:**
  1. No payment screens or fields exist.
- **Priority:** Must · **Source:** D-11
