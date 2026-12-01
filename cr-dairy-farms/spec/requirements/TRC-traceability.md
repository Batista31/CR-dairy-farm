# TRC — Traceability (Spec ↔ Code)

These rules guarantee that all code maps to a requirement and every requirement is implemented and tested.

### TRC-001 · Permanent IDs
- **Requirement:** Every requirement SHALL have a unique ID `<FAMILY>-<NNN>`. IDs SHALL never be reused or renumbered; removed requirements are marked **Retired**.
- **Priority:** Must · **Source:** owner instruction

### TRC-002 · File header
- **Requirement:** Every source file (Dart, TypeScript, rules, config written by us) SHALL start with a comment `Implements: <ID>, <ID>…`.
- **Priority:** Must · **Source:** owner instruction

### TRC-003 · Unit tags
- **Requirement:** Every class, top-level function, widget, Cloud Function and security-rule `match` block SHALL carry an `@req <ID>[, <ID>]` comment.
- **Priority:** Must · **Source:** owner instruction

### TRC-004 · No untraced code
- **Requirement:** A CI check (`tool/trace_check`) SHALL fail the build if any file or unit lacks a tag, or a tag references an ID not in the spec or marked Retired.
- **Priority:** Must · **Source:** owner instruction

### TRC-005 · Test tags
- **Requirement:** Every automated test SHALL carry `@verifies <ID>` for each requirement it verifies.
- **Priority:** Must · **Source:** owner instruction

### TRC-006 · Generated matrix and coverage gate
- **Requirement:** `tool/trace_check` SHALL regenerate [traceability-matrix.md](../traceability-matrix.md) (requirement → files → tests) and fail CI if any **Must** requirement has no code reference or no test.
- **Priority:** Must · **Source:** owner instruction

### TRC-007 · Spec first
- **Requirement:** New behavior SHALL be added to the spec (new or changed requirement, approved) before code for it is written.
- **Priority:** Must · **Source:** owner instruction

### TRC-008 · Excluded files
- **Requirement:** Tool-generated or third-party files (lock files, generated localization/Firebase option files, platform scaffolding) SHALL be excluded only via an explicit allowlist file that itself carries `Implements: TRC-008`.
- **Priority:** Must · **Source:** owner instruction
