# Spec Changelog

Changes made after approval of v1.0 (TRC-007: the spec changes first, then the code).

## v1.1 · 2026-12-02 · implementation detail found while building B1 (no change to approved behaviour)

| Requirement | Change | Why |
|---|---|---|
| DATA-003 | Entry also stores `clientRequestId`, `editReviewedAt`, `lastEditedAt`, `voidedAt` | An upload retried after a dropped connection must be recognised as the same entry (LOG-008, OFF-002); EDT-006 records the reviewer time |
| DATA-005 | Monthly totals also store `amount`, `pricedEntries`, `unpricedEntries`; farm totals list their fields | Needed to show money only when every entry is priced (PRC-003) without reading every entry; dashboards read totals only (ADB-008) |
| DATA-009 | Audit record also stores nullable `vendorId` | VMG-007 requires viewing the log filtered by vendor |
| DATA-014 (new) | Scheduler markers collection | The scheduler runs every 15 minutes (SET-003); markers make each reminder and digest send once (NTF-002, NTF-005) |
| NTF-002 | Acceptance criterion 2 reworded | A server cannot know whether a phone holds an unsent entry; the app suppresses the local reminder instead |

Approved assumptions A-01 … A-13 and all other requirements are unchanged.
