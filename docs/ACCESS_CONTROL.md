# Read access control

The server decides who may read each document and revision. The frontend never filters for access. Code: `backend/documents/access.py`. Tests: `backend/documents/test_access.py`.

## Accounts

| Account | Role | Fleet | Reads |
|---|---|---|---|
| P-100 | pilot | fleet_1 | SAMPLE-100 manuals and ALL manuals; current and upcoming revisions |
| P-200 | pilot | fleet_2 | SAMPLE-200 manuals and ALL manuals; current and upcoming revisions |
| M-001 | management | none | Every fleet; current and upcoming revisions |
| A-001 | admin | none | Every fleet; every revision, including superseded ones |

Django accounts used with DRF tokens take their role from Django. The publish permission makes an administrator. A group named `management` makes a manager. A group named after a fleet, such as `fleet_1`, makes a pilot of that fleet. Any other Django account reads only ALL manuals.

## Where it is enforced

Library, search, offline search index, navigation, topics, deep-link resolution, revision comparisons, PDF outline, PDF file, whole-manual offline package, annotation sync and annotation status.

A document or revision the caller may not read is answered as not found, so a pilot cannot discover another fleet's manuals. A missing deep-link node names only the revisions the caller may open.

A pilot may compare a revision with the one just before it, which the change bars need. Older history needs history access.

Annotation sync rejects a change to a manual the account cannot read. Notes on a manual the account can no longer read are kept on the server but not returned.

## Settings

| Setting | Default | Meaning |
|---|---|---|
| `EFB_READING_REQUIRES_SIGN_IN` | on, always | Not settable by environment variable. Only the browser-test settings module (`config/settings_e2e.py`) and the test runner turn it off |
| `EFB_FLEET_APPLICABILITY` | `{"fleet_1": "SAMPLE-100", "fleet_2": "SAMPLE-200"}` | Account fleet to XML `<applicability>` value, as JSON |
| `EFB_HISTORY_ROLES` | `admin` | Roles that open superseded revisions, comma-separated |
| `EFB_OVERLAP_POLICY` | `show-upcoming` | `show-upcoming` lists a released revision as upcoming before its effective date, as Team A's v1.0 specification describes. `current-only` hides it from readers without history access |

## Sign-in, session and emergency reading

Verified by the signed-in browser tests (`frontend/e2e-auth/`, `npx playwright test --config playwright.auth.config.ts`).

| Situation | What happens |
|---|---|
| Not signed in, online | The app sends the reader to sign in. The API refuses every manual (401), including PDFs |
| Signed in, reload or app restart | Still signed in. The session is kept on the device until it expires |
| Session length | `EFB_SESSION_DAYS` on the server, 30 by default. The token and the device session expire together |
| Session expires offline (in flight) | Manuals saved on the iPad stay readable, including a cold start with no network. Notes stay visible and editable |
| Session expired, back online | Saved manuals and the saved library still open. A banner asks the pilot to sign in to get updates. The app sends no token, so the server serves nothing new, and the refused update check removes nothing from the device |
| A manual that is not saved, session expired, online | The app sends the reader to sign in |
| Another fleet's manual | Not listed, and a direct link shows "Document unavailable" (404 from the server) |

Emergency reading never depends on the server: it uses only the copies on the device, which the account was allowed to read when they were saved.

## On a shared iPad

| Situation | What happens |
|---|---|
| A different account signs in | Before the session starts, the previous account's saved manuals, PDFs, saved library, offline search index and saved pages are removed (`frontend/src/offline/deviceOwner.ts`). If removal fails, sign-in stops with an error |
| The same account signs in again | Saved manuals are kept |
| Notes, highlights, bookmarks | Stored per account. Each account sees and syncs only its own, including notes still waiting to sync. Another account's pending notes are never sent under the wrong name |
| After sign-out | The last account's notes are hidden and nothing new is attributed to it. They reappear, and sync, when that account signs in again |
| A signed-out device, offline | Still shows the last account's saved manuals, for emergency reading. The copies belong to that account until another account signs in |

## SSI: outstanding stakeholder decision

SSI access protection is **not** complete. No authoritative pilot-side SSI policy exists yet from Team A or United Airlines.

What the app does: it shows an SSI marking on topics the admin portal marks SSI, and keeps those markings current.

What it deliberately does not do until the policy is confirmed:

- restrict who may read an SSI topic: no role, including administrator or management, is assumed to hold SSI clearance, and fleet authorization is unchanged;
- protect SSI topics differently in offline storage (encryption, expiry or wipe);
- handle whole-manual SSI, which the package does not carry yet;
- log individual SSI topic views.

Decisions needed from Team A and the client: who may read SSI on the pilot side; whether SSI may be stored offline and how; how whole-manual SSI is carried; whether SSI views must be audited. Until then, use only synthetic, non-sensitive content and present SSI as marked, not restricted. See `docs/team-a-live-runbook.md`, section 9.

## Limits

- Accounts are the prototype's demo accounts, not production SSO.
- Tokens are signed and expire after `EFB_SESSION_DAYS`. There is no server-side revocation.

## Admin portal integration endpoints

`/api/integration/packages/`, `/api/integration/events/` and package download requests follow the same fleet rule. Management and administrators see every package and event. A pilot sees those for manuals in the pilot's fleet or for all fleets. The fleet is judged from installed revisions and from the applicability that Team A's documents list (`GET /api/public/documents/`) gives, which each sync stores on the package. If that list cannot be read, a manual never installed here stays hidden from pilots.
- The session lasts `EFB_SESSION_DAYS`. A pilot whose session expires on a long trip keeps reading saved manuals, but gets no updates until they sign in.
