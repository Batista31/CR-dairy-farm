# OFF — Offline Capture & Sync

### OFF-001 · Save offline
- **Requirement:** If there is no internet or the upload fails, the entry (data + stamped photo) SHALL be saved on the phone and marked "Pending sync".
- **Acceptance criteria:**
  1. In airplane mode, a vendor can complete the logging flow and sees "Saved – will upload when online".
  2. The slot shows "Pending sync" on Vendor Home.
- **Priority:** Must · **Source:** D-14

### OFF-002 · Automatic sync
- **Requirement:** Pending entries SHALL upload automatically when connectivity returns, on app open, and in the background, retrying with backoff.
- **Acceptance criteria:**
  1. Turning airplane mode off uploads pending entries without user action.
  2. Retries at 1, 2, 5, 15, 30 min, then every 30 min.
  3. Repeated uploads never create duplicates (LOG-008).
- **Priority:** Must · **Source:** D-14

### OFF-003 · Original capture time kept
- **Requirement:** Offline entries SHALL keep the business date and slot from their capture time, not the upload time.
- **Acceptance criteria:**
  1. Entry captured 22:00 on 5th, uploaded 07:00 on 6th, is recorded for the 5th.
- **Priority:** Must · **Source:** D-14, A-04

### OFF-004 · Sync conflict
- **Requirement:** If the slot already has an entry on the server when a pending entry uploads, the server copy SHALL be kept, the vendor SHALL be shown the conflict, and the admin SHALL be alerted.
- **Acceptance criteria:**
  1. Vendor sees "This slot was already logged" with both values and the option to use a free slot (same date) instead.
  2. Admin alert created; the server entry gets a `sync_conflict` flag.
- **Priority:** Must · **Source:** D-14

### OFF-005 · Late sync flag
- **Requirement:** An entry uploaded more than 24 hours after capture, or after its month has ended, SHALL be accepted and flagged `late_sync`.
- **Acceptance criteria:**
  1. Admin sees the flag with capture time and upload time.
  2. Month totals for the capture month are updated.
- **Priority:** Must · **Source:** D-09, D-14

### OFF-006 · Unsynced data protection
- **Requirement:** The app SHALL show a pending-upload count and SHALL warn before logout if any entries are not uploaded.
- **Acceptance criteria:**
  1. Pending count badge visible on Vendor Home when >0.
  2. Logout with pending entries shows "N entries not uploaded. They will be lost." with Cancel as default.
- **Priority:** Must · **Source:** D-14

### OFF-007 · Offline viewing
- **Requirement:** Vendors and the admin SHALL be able to view previously loaded data while offline.
- **Acceptance criteria:**
  1. Home and History show last-synced data with a "You are offline" banner.
- **Priority:** Should · **Source:** D-14
