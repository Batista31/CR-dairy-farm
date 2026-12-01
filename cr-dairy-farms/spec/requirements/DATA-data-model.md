# DATA — Data Model & Retention

All timestamps are Firestore server timestamps unless stated. Dates as `yyyy-MM-dd` in IST.

### DATA-001 · users/{uid}
- **Requirement:** The system SHALL store per user: `role` (admin|vendor), `phone`, `language` (en|te), `fcmTokens[]`, `createdAt`.
- **Priority:** Must · **Source:** AUTH-003, I18N-002, NTF-001

### DATA-002 · vendors/{uid}
- **Requirement:** The system SHALL store per vendor: `name`, `shopName`, `address`, `area`, `phone`, `status` (pending|active|rejected|deactivated), `statusReason`, `statusHistory[]` (status, reason, at), `consentAt`, `createdAt`, `approvedAt`.
- **Priority:** Must · **Source:** REG-001…REG-007, VMG-002…VMG-004

### DATA-003 · entries/{vendorId_yyyyMMdd_slot}
- **Requirement:** The system SHALL store per entry: `vendorId`, `date`, `month` (yyyy-MM), `slot` (morning|evening|extra1|extra2), `liters`, `photoPath` (nullable for admin entries), `capturedAt` (device), `receivedAt` (server), `gps` {lat, lng, accuracy} or null, `enteredBy` (vendor|admin), `note`, `status` (active|voided), `voidReason`, `flags[]`, `editFlagOpen` (bool), `editReviewedAt`, `lastEditedAt`, `voidedAt`, `revision` (int), `clientRequestId` (the phone's unique id for the submission, so a repeated upload of the same entry is recognised as the same entry and not as a conflict).
- **Priority:** Must · **Source:** LOG-006, LOG-008

### DATA-004 · entries/{id}/revisions/{n}
- **Requirement:** The system SHALL store immutable revisions: `n`, `action` (create|edit|void), `before`, `after`, `byRole`, `byUid`, `reason`, `photoPath`, `at`.
- **Priority:** Must · **Source:** EDT-004

### DATA-005 · totals
- **Requirement:** The system SHALL maintain server-side aggregates `dailyTotals/{vendorId_date}` and `monthlyTotals/{vendorId_month}` (liters, entryCount, daysLogged, lastEntryAt, openFlags; monthly also `amount`, `pricedEntries`, `unpricedEntries`, see PRC-003) and farm-wide `farmDaily/{date}` (date, month, liters, entryCount, vendorsLogged), `farmMonthly/{month}` (month, liters, entryCount).
- **Priority:** Must · **Source:** ADB-008

### DATA-006 · rates/{vendorId}/history/{id}
- **Requirement:** The system SHALL store rate history: `ratePerLiter`, `effectiveFrom`, `effectiveTo` (nullable), `setAt`.
- **Priority:** Should · **Source:** PRC-001, PRC-002, PRC-004

### DATA-007 · settings/app
- **Requirement:** The system SHALL store a single settings document: `morningReminder`, `eveningReminder`, `missedCutoff` (HH:mm), `remindersEnabled`.
- **Priority:** Must · **Source:** SET-001, SET-002

### DATA-008 · alerts/{id}
- **Requirement:** The system SHALL store admin alerts: `type`, `vendorId`, `entryId`, `payload`, `read`, `createdAt`.
- **Priority:** Must · **Source:** NTF-008

### DATA-009 · auditLog/{id}
- **Requirement:** The system SHALL store admin audit records: `action`, `targetType`, `targetId`, `vendorId` (nullable, for filtering by vendor), `before`, `after`, `at`.
- **Priority:** Should · **Source:** VMG-007

### DATA-010 · Local pending store
- **Requirement:** The app SHALL keep pending (unsynced) entries and photos in an on-device store that survives app restarts.
- **Priority:** Must · **Source:** OFF-001

### DATA-011 · Backups
- **Requirement:** A scheduled job SHALL export Firestore daily to a backup bucket, keeping 30 days of exports.
- **Priority:** Should · **Source:** data safety

### DATA-012 · Retention
- **Requirement:** All records and photos SHALL be kept indefinitely in this release.
- **Priority:** Must · **Source:** A-12

### DATA-013 · Indexes
- **Requirement:** Firestore composite indexes SHALL exist for: entries by vendorId+month, entries by date, entries by flag+editFlagOpen, vendors by status.
- **Priority:** Must · **Source:** NFR-001

### DATA-014 · schedulerMarkers/{key}
- **Requirement:** The system SHALL record a marker document for every reminder or digest the scheduler sends (for example `2026-12-02_morning_reminder`, `2026-12-02_missed_digest`) so that each is sent at most once per day even though the scheduler runs every 15 minutes.
- **Acceptance criteria:**
  1. A second scheduler run for the same day and kind sends nothing.
  2. Markers are written only by Cloud Functions and are not readable by clients.
- **Priority:** Must · **Source:** NTF-002, NTF-005, SET-003

