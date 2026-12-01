# PHO — Photo Evidence

### PHO-001 · Photo mandatory for vendor entries
- **Requirement:** Every vendor-created entry SHALL include one photo of the milk received.
- **Acceptance criteria:**
  1. Submit stays disabled without a photo.
  2. Server rejects vendor entries without a photo path.
- **Priority:** Must · **Source:** problem statement

### PHO-002 · Camera only
- **Requirement:** Photos SHALL be captured live with the in-app camera; choosing from gallery or files SHALL NOT be possible.
- **Acceptance criteria:**
  1. No gallery/file picker is shown anywhere in the app.
  2. The photo file is created by the in-app camera during the logging flow.
- **Priority:** Must · **Source:** D-10

### PHO-003 · Date/time stamp on photo
- **Requirement:** Before saving, the app SHALL burn a stamp into the bottom of the image showing date (DD-MM-YYYY), time (HH:mm IST), slot and vendor name.
- **Acceptance criteria:**
  1. Stamp is part of the image pixels (visible when the photo is viewed or exported anywhere).
  2. Stamp text is legible on light and dark images (text on a semi-opaque dark band).
- **Priority:** Must · **Source:** D-10

### PHO-004 · GPS location
- **Requirement:** The app SHALL record GPS latitude, longitude and accuracy at photo capture.
- **Acceptance criteria:**
  1. Location permission is requested on first logging; if denied, logging is blocked with an explanation and a button to open phone settings.
  2. If no GPS fix within 20 s, the vendor may still submit; the entry is flagged `gps_unavailable`.
  3. Admin sees the location as coordinates with a "View on map" link.
- **Priority:** Must · **Source:** D-10, A-07

### PHO-005 · Photo compression
- **Requirement:** Photos SHALL be saved as JPEG, longest edge 1600 px, quality 80, target size ≤500 KB.
- **Acceptance criteria:**
  1. A 12 MP capture is stored at ≤1600 px longest edge.
- **Priority:** Must · **Source:** NFR-002

### PHO-006 · Photo storage and access
- **Requirement:** Photos SHALL be stored at `photos/{vendorId}/{yyyy}/{MM}/{entryId}_r{revision}.jpg`, readable only by that vendor and the admin.
- **Acceptance criteria:**
  1. Another vendor's request for the photo is denied.
  2. Older revision photos are kept (EDT-004).
- **Priority:** Must · **Source:** SEC-006

### PHO-007 · Photo viewer
- **Requirement:** Vendor and admin SHALL be able to open an entry's photo full screen with pinch-to-zoom.
- **Acceptance criteria:**
  1. Tapping the thumbnail in entry detail opens the full-screen viewer.
- **Priority:** Must · **Source:** problem statement

### PHO-008 · Retake before submit
- **Requirement:** The vendor SHALL be able to retake the photo any number of times before submitting.
- **Acceptance criteria:**
  1. "Retake" on the preview discards the previous capture.
- **Priority:** Must · **Source:** usability

### PHO-009 · Clock tamper check
- **Requirement:** When an entry is uploaded online at capture time, if the phone's capture time differs from server time by more than 10 minutes, the entry SHALL be flagged `time_mismatch`.
- **Acceptance criteria:**
  1. A phone clock set 1 hour ahead produces a `time_mismatch` flag visible to the admin.
  2. Entries synced from offline are not checked this way (they get OFF-005 handling).
- **Priority:** Should · **Source:** D-10
