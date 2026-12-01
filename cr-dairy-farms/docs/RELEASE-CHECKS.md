# Release checks

Everything the build can prove automatically is proved by CI (`node code/tool/trace_check.mjs --strict`, the Node, TypeScript, emulator and
Flutter test suites). The items below need a real phone or a real Firebase project, so they are done by a person before each release.
Tick them in the release pull request.

## Before the very first build

- [ ] Create the Firebase project (Blaze plan: Cloud Functions and scheduled jobs need it) and choose **Mumbai (asia-south1)** for Firestore and Storage.
- [ ] Turn on Authentication > Phone. Add the farm's test phone numbers while developing.
- [ ] Set the admin phone number for the Functions: `code/functions/.env.<project-id>` with `ADMIN_PHONE=+91XXXXXXXXXX` (exactly one number; nobody else can become admin).
- [ ] `firebase deploy --only firestore:rules,firestore:indexes,storage,functions` from `code/firebase`.
- [ ] Create the backup bucket `<project>-firestore-backups` and apply `code/firebase/backup-lifecycle.json`
      (`gcloud storage buckets update gs://<project>-firestore-backups --lifecycle-file=backup-lifecycle.json`).
      Give the Functions service account **Cloud Datastore Import Export Admin** and write access to that bucket.
- [ ] Turn on App Check (Play Integrity for Android, App Attest for iPhone) and enforce it on Firestore, Storage and Functions (SEC-007).
- [ ] Run `flutterfire configure` and `flutter create` as described in `code/app/README.md`, then `flutter test`.

## Checks on real phones (not automated)

| Requirement | Check | Pass when |
|---|---|---|
| NFR-004 | Run the app on an Android phone with 2 GB RAM; log a delivery, open History and Charts, switch language | No stutter or crash; the photo step finishes within a few seconds |
| NFR-005 | Give the phone to someone who has never seen the app; ask them to log a delivery | Done in under 60 seconds without help |
| NFR-006 | Set the system font size to the largest "130%" setting; open every screen | Nothing is cut off or unreachable |
| NFR-007 | `node code/tool/check_app_size.mjs build/app/outputs/flutter-apk/*-release.apk --max-mb 40` | Every APK is under 40 MB (the release workflow runs this) |
| NFR-001 | Open Home on a 4G connection | Saved numbers appear at once; fresh numbers within 2 seconds |
| NFR-002 | Submit a delivery on 4G | Confirmed within 10 seconds |
| PHO-002 | Look for any way to pick a photo from the gallery | There is none; only the live camera |
| PHO-003 | Open a delivery photo | The date, time (IST), delivery and vendor name are written on the image |
| PHO-004 | Deny location, then allow; also switch the phone's location off | Logging is blocked with an explanation and a button to the settings; a missing fix after 20 seconds still lets the vendor submit |
| OFF-001/002 | Switch on airplane mode, log a delivery, switch it off | "Saved on your phone", then it uploads by itself and the badge disappears |
| NTF-001..NTF-010 | Sign in as a vendor and as the admin on two phones; sign up a vendor, edit an entry, leave Morning empty | Pushes arrive in the user's language and tapping one opens the right screen |
| RPT-005/006 | Create a PDF and an Excel report in English and Telugu; share to WhatsApp | The files open; Telugu looks right on a phone without Telugu fonts |
| SEC-006 | Try to open a photo address without signing in | Access is denied |
| UI-040 | Use the app outdoors in daylight | Text and buttons are readable and easy to hit |

## Known limits of this release

- iPhone: background upload runs when the app is opened (iOS does not allow periodic background work in this setup). Android uploads
  every ~15 minutes in the background as well.
- Reports and totals are built on the server; the app needs a connection to create a report.
- Photos and records are kept indefinitely; only the nightly database backups expire after 30 days.
