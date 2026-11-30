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
| `EFB_READING_REQUIRES_SIGN_IN` | on | Off serves every manual to anonymous callers. Only the browser tests (`config/settings_e2e.py`) turn it off |
| `EFB_FLEET_APPLICABILITY` | `{"fleet_1": "SAMPLE-100", "fleet_2": "SAMPLE-200"}` | Account fleet to XML `<applicability>` value, as JSON |
| `EFB_HISTORY_ROLES` | `admin` | Roles that open superseded revisions, comma-separated |
| `EFB_OVERLAP_POLICY` | `show-upcoming` | `show-upcoming` lists a released revision as upcoming before its effective date, as Team A's v1.0 specification describes. `current-only` hides it from readers without history access |

## On the device

When a different account signs in on the same iPad, the app first removes the previous account's saved manuals, PDFs, offline search index and saved pages (`frontend/src/offline/deviceOwner.ts`). Notes stay, because they are stored per owner. The same pilot signing in again keeps the saved manuals, so emergency reading after a session expires still works.

A signed-out device still shows the last account's saved manuals offline. That is the emergency-reading rule: the copies belong to the last signed-in account until another account signs in.

## Limits

- Accounts are the prototype's demo accounts, not production SSO.
- Tokens are signed and expire after `EFB_SESSION_DAYS`. There is no server-side revocation.

## Admin portal integration endpoints

`/api/integration/packages/`, `/api/integration/events/` and package download requests follow the same fleet rule. Management and administrators see every package and event. A pilot sees those for manuals with an installed revision in the pilot's fleet or for all fleets, so a new revision of a manual the pilot reads is visible before it is installed. Team A's package list carries no applicability, so a manual never installed here stays hidden from pilots until an administrator installs it. Adding `applicability` to the package list, or reading it from the documents list, is an open item with Team A.
