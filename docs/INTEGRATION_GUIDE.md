# Integration guide: Pilot EFB and the United Document Library (Team A)

This guide describes how the standalone Pilot EFB application (this repository) connects to Team A's United Document Library (UDL), what was validated, and how this repository relates to the unified application published by Team A. All data is synthetic.

## 1. Which repository does what
| | This repository (Team B) | Unified application (Team A repository `manojkmohan5/Pilot-UDL-EFB`) |
|---|---|---|
| Content | Pilot EFB only: Django back end, React app, sample data, tests, documentation | UDL, Pilot EFB, a front page and one start script, as one folder |
| Validated baseline | `7842413` (PRs #21-#25) | Team A's `f8e8d7e`, plus a local validation branch (see 7) |
| Connects to Team A by | Environment variables and a consumer token you issue in UDL | The same, plus a **consumer-key handoff**: UDL sends the key to Pilot EFB's back end by itself |
| Offline saving starts | Next page load (this repository's `main`) | At sign-in |
| Team A source code | **Not included** | Included (Team A's work) |
Features only in the unified build: the consumer-key handoff and the connection panel, the front page, and live refresh of the "New releases" list. Two independent fixes (Windows rename retry, offline saving at sign-in) are offered separately as the `backport/unified-fixes` branch of this repository.

## 2. Architecture
```
 UDL (Team A)  --- public API, Bearer consumer token --->  Pilot EFB back end (Django, SQLite or PostgreSQL)
 PostgreSQL        packages, events, forms, ack            udl_integration: poller, installer, forms
 admin portal                                               |  /api/integration/*  (signed-in, fleet-filtered)
                                                            v
                                                          Pilot app (React, service worker, offline store)
```
The browser never talks to UDL and never holds the consumer token. React does not parse XML: the back end validates, parses and serves JSON.

## 3. Standalone setup
See [README.md](../README.md#installation-and-local-development). Without `UDL_INTEGRATION_ENABLED=1`, the app runs on the synthetic sample set and the Forms page says "Forms are not available on this server."

## 4. Connecting to Team A (standalone)
Back-end process variables (the Django settings do not read `.env` files):
`UDL_INTEGRATION_ENABLED=1`, `UDL_BASE_URL=http://127.0.0.1:8000`, `UDL_EFB_TOKEN` (a consumer token issued in UDL, read from a mode-600 file), `UDL_POLL_INTERVAL=30`. Run `manage.py udl_sync --loop` for polling. Full procedure: [team-a-live-runbook.md](team-a-live-runbook.md) and [integrated-setup/](integrated-setup/README.md).

## 5. API contract used
Team A endpoints consumed (Bearer token): `GET /api/public/packages/`, `.../revisions/{id}/package.zip`, `.../events/?since=`, `.../documents/`, `.../documents/{docId}/manifest/`, `.../in-force/?on=`, `.../revisions/{id}/` and `/tree/`, `.../nodes/{nodeId}/`, `.../resolve/`, `GET /api/review/changes/`, `.../annotations/classify/`, `POST /api/public/ack/`, `GET /api/public/forms/`, `POST /api/public/forms/{id}/submissions/`. The unified build adds `POST /api/public/handoff/` (pairing-secret header) on the UDL side. Pilot EFB's own `/api/integration/` endpoints are listed in the [README](../README.md#team-a-integration-api).

## 6. Behaviour that matters
- **Package verification:** size limits; safe flat file names; `udl-release/1`; SHA-256 of every file against `manifest.sha256`; required files by content type; installation is one transaction and idempotent.
- **Publication events:** polled by cursor, stored exactly as received, de-duplicated by permanent ID.
- **Delivery acknowledgment:** sent only after a successful install; 201 first, 200 on repeat; not retried for a revision not released to this consumer.
- **Offline:** installed manuals are saved by the service worker; reading and search work without a network; offline notes sync when back online.
- **SSI and compliance:** SSI topics show a reader note ("Sensitive security information…"; implemented, not verified live). Compliance tags are stored as backend metadata and are **not rendered** in the pilot UI.

## 7. Validation results (by stage; not all suites were rerun at every stage)
| Result | Stage |
|---|---|
| 14 of 14 live acceptance tests | 30 Nov 2026, this repository at `7842413` against Team A `23e6090` |
| Backend 425 SQLite and 425 PostgreSQL; frontend 153; Playwright 38 + 28 | 30 Nov 2026, `7842413` |
| Unified build, local validation branch (1 Dec 2026): UDL backend 593 (PostgreSQL); EFB backend 438 on SQLite and 438 on PostgreSQL; UDL frontend 160; EFB frontend 157 | measured at `a9589aa` (Team A's `f8e8d7e` plus the sample-PDF restore). At `aff1878` only the EFB frontend suite was rerun: 160 (the 157 plus 3 new tests) |
| Playwright regression 38/38 (final run; 37/38 in one earlier run) and signed-in 27/28 | `aff1878` |
| 14 of 14 acceptance (combined evidence) | live API and UI checks on `a9589aa`/`aff1878`; #12 verified in the UI |
| Consumer-key handoff about 3 s; WOM Rev 8 install about 4.4 s; live "New releases" update about 8.5 s | live runs, 1 Dec 2026 (the 8.5 s figure after the fix at `aff1878`) |
| Backport branch: backend 427 OK, frontend 153 OK, `tsc` clean | `backport/unified-fixes` at its head |

## 8. Known limitations
- One signed-in test is date-dependent and fails from 1 Dec 2026 (FM-S100 Rev 3 became effective).
- Physical iPad testing was not independently completed (browser emulation only).
- Opening Bulletin 26-01 logs an expected `NO_PREVIOUS_REVISION` 404 (Rev 1 is the earliest revision).
- Offline annotation sync and pilot revision acknowledgment are covered by automated tests, not live validation.
- Connection status stays "connected" while Team A is down (unified build).
- Prototype consumer-token limitations: the consumer key is stored in plaintext in the back end's SQLite database (never sent to browsers); a token can read released revisions that were not allocated to it (Team A behaviour); there is no token expiry, only deactivation.
