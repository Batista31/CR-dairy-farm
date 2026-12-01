# code/

All code of CR Dairy Farms. Every line traces to a requirement in [../spec](../spec/README.md) (rules in [TRC](../spec/requirements/TRC-traceability.md)):

- Every file starts with an `Implements:` header listing requirement IDs.
- Every class, function, widget, security-rule block and Cloud Function carries an `@req <ID>` tag.
- Every test carries a `@verifies <ID>` tag.
- `node code/tool/trace_check.mjs --strict` fails if any code is untagged, or any **Must** requirement has no code or no test.

```
code/
  app/        Flutter app (Android + iPhone): screens, local storage, camera, offline sync   -> app/README.md
  functions/  Cloud Functions (TypeScript): all writes, totals, reminders, reports, backups
  firebase/   Firestore + Storage security rules, indexes, backup lifecycle, rules tests
  contract/   Test vectors shared by the app (Dart) and the functions (TypeScript)
  tool/       trace_check, checklist_check, platform setup, app-size check (Node, no dependencies)
```

## Running the checks

```powershell
cd cr-dairy-farms
node --test "code/tool/test/*.test.mjs"                 # tools, translations, guards          (no install needed)
node code/tool/trace_check.mjs --strict --check         # every requirement has code and a test; matrix is current

cd code/functions; npm ci; npm run typecheck; npm run build; npm test                       # server logic (TypeScript)
cd ../firebase;    npm ci
npx firebase emulators:exec --only firestore,storage --project demo-crdairy "npm test"       # security rules
npx firebase emulators:exec --only auth,functions,firestore,storage --project demo-crdairy "npm --prefix ../functions run test:integration"   # the real functions

cd ../app; flutter test                                                                      # the app (needs the Flutter SDK)
```

The emulator tests need Java (17 works; 21 is recommended). Before a first release see [docs/RELEASE-CHECKS.md](../docs/RELEASE-CHECKS.md).
