# code/

Intentionally empty. Code is written only after the specification in [../spec](../spec/README.md) is approved.

Rules that will apply to everything placed here are defined in [TRC — Traceability](../spec/requirements/TRC-traceability.md). In short:

- Every file starts with an `Implements:` header listing requirement IDs.
- Every class, function, widget, security-rule block and Cloud Function carries an `@req <ID>` tag.
- Every test carries a `@verifies <ID>` tag.
- A CI check fails the build if any code has no valid requirement tag, or any **Must** requirement has no code or no test.

Planned layout (phase 2):

```
code/
  app/            Flutter app (Android + iOS)
  firebase/       Firestore rules, Storage rules, indexes
  functions/      Cloud Functions (TypeScript)
  tool/           trace_check (TRC-004, TRC-006)
```
