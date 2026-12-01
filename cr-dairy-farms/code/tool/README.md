<!-- Implements: TRC-001, TRC-008 -->
# code/tool

Build tooling written in Node.js, with no external dependencies.

| File | Purpose | Requirement |
|---|---|---|
| `trace-allowlist.txt` | Generated and third-party files that are excluded from tag checks | TRC-008 |
| `test/` | Tests for the tooling, run from `cr-dairy-farms/` with `node --test "code/tool/test/*.test.mjs"` | TRC-005 |
| `trace_check` | Tag scanner, matrix generator and coverage gate (checklist item B0.2) | TRC-002…TRC-006 |

The registry of retired requirement IDs is kept in `spec/retired-ids.md` (TRC-001).
