# Final integration record: integration/final-2026-11-29

Base: `origin/main` b9fb976. Coordinator: one session; merges done only here. Synthetic data only.

## Merge log

| Step | Source | Result |
|---|---|---|
| 1 | `origin/Hriday-offline` 28e785f | Merge commit ed1f163. Clean. Already contains integration/test-ui-hardening, sakshi-final-ui, Ian's sign-in-frontend and Brendan's feature/backend-auth, so those were not merged again |
| 2 | `origin/feature/postgresql-support` 5b58b23 | Merge commit 2928398. Conflicts in `backend/requirements.txt` (kept pypdf and psycopg) and `docs/TECH_STACK.md` (kept the PostgreSQL rows). SQLite stays the default |
| 3 | `origin/docs/dms-integration-guide-v2` 8aad99c | Merge commit 758dada. Clean. Marked superseded by Team A's v1.0 specification of 24 November 2026 in 6fa492f |
| 4 | `origin/feature/xml-reader-step-6c` bff8940 | Nothing ported. Its open-current-revision behaviour and test already exist in Sakshi's redesign (f277cad). The branch was not merged, so the redesign is untouched |
| 5 | `feature/team-a-integration` bf7b133 | Merge commit feeb6ed. Team A adapter, built in a separate session. Conflict in `backend/config/settings.py`; kept both blocks |
| 6 | `feature/team-a-acceptance-completion` fceb067, then bdcacfe | Merge commits a931f8d and 2a460a1. Forms backend, marking-only updates, sync lock, live runbook. Clean |

`CLAUDE.md` and `.github/copilot-instructions.md` stay removed (PR #18). No history was rewritten and no branch was deleted.

## Work added on this branch

| Commit | Change |
|---|---|
| e03ba28 | Server-side fleet, history and overlap read access on every read and annotation endpoint (`docs/ACCESS_CONTROL.md`) |
| bd2ef6f | A different account signing in on the same iPad first clears the previous account's saved manuals |
| f69ab73, fd8058d | Fleet access on the admin portal integration endpoints, with package applicability read from the portal's documents list |
| b1869da | Offline revision status uses America/Chicago, like the server |

## Phase 2 (30 November 2026): acceptance checks and gap closure

| Defect or gap | Fix |
|---|---|
| PostgreSQL CI job failed: jsonb reordered metadata keys | Metadata served in one order on every database. Verified on a local PostgreSQL server: 381 tests, ingestion, signed-in API |
| An expired session online locked pilots out of manuals saved on the iPad | The sign-in guard counts saved revisions and the saved library |
| After sign-out, the last pilot's notes stayed visible and new notes were attributed to them | Notes belong only to the signed-in account |
| Orphaned notes (topic removed in the new revision) were never shown | Listed in the side panel with Keep as note / Discard |
| Pilots lost change bars because superseded revisions are hidden | The server picks the previous revision |
| SQLite "database is locked" (500) delayed reconnect sync | IMMEDIATE transactions with a busy timeout |
| Offline audit actions refused by the server | Added to the allowed device actions |
| Sign-in could be turned off by an environment variable | Only the browser-test settings can |
| Browser-test expectations would change on 1 December | Browser-test server day fixed at 2026-11-29 |
| Team A: deep links by date, SSI, date labels, release alerts and user downloads, new-manual applicability, repeated refused acknowledgment | Built; see `docs/team-a-integration.md` |
| CI ran no frontend unit tests, type check or build | Added, with the signed-in Playwright suite |

## Verification

Results are in the README, under Testing and validation. The integration was merged to `main` through pull request #21.
