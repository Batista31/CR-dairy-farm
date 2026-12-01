# CR Dairy Farms

Mobile app (Android and iPhone) for CR Dairy Farms. Each client vendor photographs the milk they receive and logs the liters every day; the
farm admin sees how much went to each vendor, per day and per month.

| Folder | Contents |
|---|---|
| [spec/](spec/README.md) | The approved requirements (185 in 21 families). Single source of truth. Start with [OVERVIEW](spec/OVERVIEW.md). |
| [code/](code/README.md) | The application. Every line traces to a requirement ([traceability matrix](spec/traceability-matrix.md)). |
| [docs/](docs/RELEASE-CHECKS.md) | What a person must check on real phones and in the Firebase project before a release. |
| [BUILD-CHECKLIST.md](BUILD-CHECKLIST.md) | The build plan and the log of what was done, item by item. |

## Status

All 76 checklist items are built. The strict coverage gate passes: every one of the 151 **Must** requirements has code and a test.

What has been **run** in the build environment: the Node tools and guards, the TypeScript server logic (106 tests), the security rules
(15 tests on the Firebase emulator) and the real Cloud Functions against the Auth, Firestore, Storage and Functions emulators
(53 tests, including 200 vendors x 4 deliveries and the PDF/Excel reports).

What has **not** been run: the Flutter app. The Flutter SDK was not installed there, so the Dart code and its widget tests have never
been compiled. Expect to fix small compile errors on the first `flutter test`. See [code/app/README.md](code/app/README.md).
