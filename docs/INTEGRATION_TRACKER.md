# Final integration tracker: integration/final-2026-11-29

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

## Consultants

| Consultant | Assigned task | Implementation found | Commits and branch | Test evidence | Remaining defects | Status |
|---|---|---|---|---|---|---|
| Hriday Agrawal | Search, offline, PWA, PDF, annotation sync | Offline packages and service worker, search and offline index, revision comparison, PDF controls, annotation sync and the demo walkthrough | 15 commits, e.g. 372a530, 2256616, 28e785f; `Hriday-offline` | `frontend/e2e/offline.e2e.ts`; backend `test_offline.py`, `test_search.py`, `test_revision_diff.py` | Offline copies were shared between accounts on one device (fixed in bd2ef6f). Offline status used UTC (fixed in b1869da) | Integrated |
| Sakshi Katolkar | Reader UI and design | Library and reader redesign, checklists, revision alert, local reader acknowledgment, offline and server-down messages, browser tests | 38 commits, e.g. f277cad, c4b454a, 6852c6a; `sakshi-final-ui` (inside `Hriday-offline`) | `frontend/e2e/reader-ui.e2e.ts`, most of `regression.e2e.ts`, `App.test.tsx` | Reader acknowledgment is stored on the device only; there is no server-side acknowledgment endpoint | Integrated |
| Ian Hsu | Sign-in frontend | Sign-in page, session storage and expiry, account menu, token on API and PDF requests, saved-reading fallback | 2 commits: 0eaab02, 4a39367; `sign-in-frontend` (inside `Hriday-offline`) | `frontend/src/auth/*.test.ts(x)` | Relied on server fleet filtering that did not exist (added in e03ba28) | Integrated |
| Brendan | Backend authentication | Demo account generator, signed session tokens, login, me and logout endpoints | 3 commits: 6aa78ad, 86dad5e, a53c026; `feature/backend-auth` (inside `Hriday-offline`) | Exercised by `test_offline.py` signed-token tests and the new `test_access.py` | Accounts are demo accounts in a local file, not production SSO. No token revocation | Integrated |
| Leon | Not confirmed | No commits under any author name or email in the repository | None found | None | Contribution pending clarification. Not attributed to anyone else | Pending clarification |
| Kanishka Gupta | Coordination, backend foundation, PostgreSQL, DMS guide, final integration | XML parser and API foundation, write-endpoint protection, PDF-only bulletins, browser regression CI, PostgreSQL option, DMS guide, Team A adapter, this integration | e.g. f254c9c, 684166c, e1cd569, 4685f57, bf7b133, e03ba28; several branches | Backend suites; `config/tests.py`; `udl_integration/tests` | PostgreSQL not run against a server locally; relies on the CI job | Integrated |

Inherited work is counted once, under the author of each commit, not under the branch that carried it.

## Verification

Results are in the pull request description.
