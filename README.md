# Pilot EFB

Pilot EFB is a prototype of an iPad-friendly web app (a PWA) in which pilots read aviation manuals in XML and PDF. It was built for a university consulting project as "Team B", the pilot app, alongside Team A's admin portal. It uses **synthetic (entirely fictional) data only**.

> **Status:** a working prototype. Pilots sign in, read their fleet's manuals as structured XML or PDF, search, follow permanent-ID deep links, annotate with notes that survive revisions and sync across devices, and keep reading offline. The server enforces fleet and role access. The app can receive released manuals, alerts and forms from Team A's admin portal; that connection is tested with mocked responses and still has to be run against Team A's live portal.

## Contents

- [Project overview](#project-overview)
- [Features](#features)
- [Technology stack](#technology-stack)
- [Architecture](#architecture)
- [Folder structure](#folder-structure)
- [How to run the project](#how-to-run-the-project)
- [Configuration](#configuration)
- [REST API](#rest-api)
- [XML ingestion workflow](#xml-ingestion-workflow)
- [Frontend architecture](#frontend-architecture)
- [Testing and validation](#testing-and-validation)
- [Known limitations](#known-limitations)
- [Detailed documentation](#detailed-documentation)

## Project overview

### In plain language

- **What "EFB" means.** An Electronic Flight Bag is the tablet a pilot carries in place of paper manuals. "Pilot EFB" is this project's name for a manual reader that runs in a tablet browser.
- **Who it is for.** Pilots reading manuals on an iPad, and the project client and evaluators assessing whether this approach works.
- **The problem.** Manuals are long (the main sample manual has 1,193 topics and about 1,080 PDF pages) and are revised regularly. Pilots need to find the right passage quickly, be sure they are reading the revision that is in force, and follow links that still work after the manual is renumbered.
- **Why XML and PDF both matter.** XML is the structured source: it knows what is a chapter, a caution or a checklist, so the app can show clean, navigable content. PDF is the familiar printed-page rendition, and some small documents (the sample bulletins) exist only as PDF.
- **Why deep links and revisions matter.** Every chapter, section, topic and content block in the XML has a permanent `id`. Its `number` (for example `03.10.2`) is only a position and changes when content moves. A link, bookmark or note must point at the `id`, or it breaks at the next revision. During the overlap when a new revision is approved but not yet effective, the reader must make it obvious which revision is current.

### Technically

The Django backend validates XML against the client's XSD with lxml, extracts metadata, hierarchy and content, and stores it in SQLite (or PostgreSQL). A Django REST Framework API serves the library, navigation, topics, PDFs, search, deep-link resolution, revision comparisons, offline packages and annotation sync, and checks every request against the signed-in account. The React and TypeScript frontend never parses XML. It caches manuals in IndexedDB behind a service worker for offline use. A separate Django app, `udl_integration`, talks server to server to Team A's admin portal: it polls for publish events, downloads and verifies release packages, installs them through the same XML pipeline, and acknowledges delivery.

## Features

| Feature | Description | Main files |
|---|---|---|
| Document library | The manuals the signed-in account may read, with revision status (current, upcoming, superseded) and date labels | `backend/documents/views.py`, `frontend/src/components/DocumentLibrary.tsx` |
| XML reader | Chapter, section and topic navigation; notes, cautions, warnings, lists, tables, cross-references | `frontend/src/components/ApiReader.tsx`, `ContentBlocks.tsx` |
| Interactive checklists | Tick and reset checklist items in a topic, and a standalone Checklists section in the library | `frontend/src/components/ChecklistSection.tsx` |
| PDF reader | PDF renditions with page navigation, zoom, find, and a jump back to the XML topic | `frontend/src/components/PdfPrintView.tsx`, `backend/documents/pdf_rendition.py` |
| PDF-only documents | Bulletins that exist only as PDF, ingested with permanent IDs | `backend/documents/pdf_only.py` |
| Search | Non-generative text search, online and offline | `backend/documents/search.py`, `frontend/src/components/SearchPage.tsx` |
| Deep links | Open any chapter, section, topic or block by permanent ID, by revision or by date (`on=`) | `backend/documents/views.py` (`resolve_node`), `frontend/src/components/OpenNodeRoute.tsx` |
| Revision comparison | Change bars per topic and a full compare page | `backend/documents/revision_diff.py`, `frontend/src/components/ComparePage.tsx` |
| Revision alerts | New revision banner with local acknowledgment; admin portal release alerts | `frontend/src/components/RevisionAlert.tsx`, `AdminPortalReleases.tsx` |
| Annotations | Highlights, notes and bookmarks anchored to permanent IDs; carried forward across revisions (unchanged, changed, moved, removed) | `backend/documents/annotations.py`, `frontend/src/utils/annotationStore.ts` |
| Sync across devices | Notes sync per account, including notes written offline | `backend/documents/annotation_views.py` |
| Offline PWA | Installable app; saved manuals, PDFs and search index; works with no network | `frontend/sw/`, `frontend/src/offline/`, `docs/OFFLINE.md` |
| Sign-in | Signed session tokens, persistent sessions, emergency reading after expiry | `backend/documents/auth_*.py`, `frontend/src/auth/` |
| Access control | Fleet, role, history and overlap rules on the server; shared-iPad isolation on the device | `backend/documents/access.py`, `docs/ACCESS_CONTROL.md` |
| Team A integration | Events, packages (automatic and pilot-requested), SHA-256 and ZIP safety checks, install, acknowledgment, file fallback, marking-only updates, sync lock | `backend/udl_integration/`, `docs/team-a-integration.md` |
| Forms | Team A forms: list, fill in, send once, with the account as submitter | `backend/udl_integration/forms.py`, `frontend/src/components/FormsPage.tsx` |
| SSI marking | Topics Team A marks SSI are labelled. **Not restricted**: no SSI policy exists yet | `docs/ACCESS_CONTROL.md` |
| Authoring and audit | Draft editing and an audit log, off by default (`EFB_AUTHORING_ENABLED`); Team A owns authoring | `backend/documents/authoring*.py`, `audit*.py` |

## Technology stack

Details in [docs/TECH_STACK.md](docs/TECH_STACK.md).

| Layer | Technology | Version used | Purpose |
|---|---|---|---|
| Backend | Python | 3.14 (3.11+ required) | Language |
| Backend | Django, Django REST Framework | 5.2, 3.18 | Web framework, ORM, JSON API |
| Backend | lxml, pypdf | 6.2, 6.x | XML parsing and XSD validation; PDF outlines and text |
| Database | SQLite (default) or PostgreSQL via psycopg 3 | psycopg 3.3.6 | Storage; PostgreSQL by environment variables |
| Frontend | React, React Router, TypeScript, Vite | 19, 7, 5.7, 6 | UI, routing, typing, build |
| Frontend | pdfjs-dist | 4.10 | PDF rendering |
| Frontend | Service worker, IndexedDB, Cache Storage | Browser APIs | Offline app and data |
| Tests | Django test runner, Vitest with Testing Library, Playwright | Playwright 1.64 | Backend, unit and browser tests |
| CI | GitHub Actions | | SQLite and PostgreSQL backend jobs, frontend checks, both browser suites |

## Architecture

```mermaid
flowchart LR
  subgraph TeamA["Team A: admin portal"]
    ABE["Admin portal back end<br/>(port 8000 locally)"]
  end
  subgraph TeamB["Team B: Pilot EFB (this repository)"]
    PWA["React PWA<br/>service worker + IndexedDB<br/>(port 5173 in development)"]
    PBE["Django back end (port 8001)<br/>documents: XML pipeline, API, access<br/>udl_integration: sync, install, forms"]
    DB[("SQLite or PostgreSQL")]
    PWA -- "/api, pilot sign-in token" --> PBE
    PBE --> DB
  end
  PBE -- "server to server, Bearer consumer token<br/>events, packages, ack, forms" --> ABE
```

- The browser never talks to Team A, and the consumer token never leaves the pilot app's server.
- Every read is checked on the server against the account's fleet and role (`docs/ACCESS_CONTROL.md`).
- With the Team A connection off (the default), the app runs on the synthetic sample data loaded with `ingest_xml` and `ingest_pdf`.

The end-to-end sequence from publishing to reading is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Folder structure

```text
pilot-efb/
├── backend/
│   ├── config/                Settings (plus browser-test settings), URLs, database selection, test runner
│   ├── documents/             XML and PDF pipeline, models, read API, access control, annotations, search, auth, tests
│   ├── udl_integration/       Team A admin portal client, sync, installer, forms, commands, tests
│   ├── generate_demo_accounts.py
│   ├── requirements.txt, .env.example
├── frontend/
│   ├── src/                   App, components, api clients, auth, offline, annotations, utils
│   ├── sw/                    Service worker and its Vite plugin
│   ├── e2e/                   Playwright regression tests (sign-in off)
│   ├── e2e-auth/              Playwright signed-in tests and a stand-in Team A portal
│   └── playwright*.config.ts
├── contracts/                 Provisional JSON contract shared by frontend and backend
├── docs/                      Guides, access control, offline, Team A integration and runbook
├── sample-data/               Synthetic client dataset: XML, PDFs, XSD, revision keys, deep-link samples
├── scripts/                   Browser-test backends
└── .github/workflows/         CI
```

## How to run the project

**Prerequisites:** Python 3.11 or newer, Node.js 20 or newer with npm, and Git. No environment variables are required for the default SQLite setup.

### Backend

Run these from the **repository root**.

```sh
python3 -m venv backend/.venv
source backend/.venv/bin/activate        # Windows: backend\.venv\Scripts\activate
python -m pip install -r backend/requirements.txt
python backend/manage.py migrate
for f in sample-data/xml/*.xml; do python backend/manage.py ingest_xml "$f"; done
for f in sample-data/pdf-only/*.pdf; do python backend/manage.py ingest_pdf "$f"; done
(cd backend && EFB_DEMO_PASSWORD='choose-a-local-demo-password' python generate_demo_accounts.py)
EFB_ANNOTATION_SYNC_ENABLED=1 EFB_DEVICE_AUDIT_ENABLED=1 python backend/manage.py runserver 127.0.0.1:8001
```

- `migrate` creates `backend/db.sqlite3`, which is ignored by Git.
- The pilot app's backend listens on port 8001, because Team A's admin portal uses 8000 in local development. The Vite development server (port 5173) forwards `/api` to it; set `API_PROXY_TARGET` to point elsewhere.
- `generate_demo_accounts.py` writes `backend/auth_data/demo_accounts.json` (ignored by Git) with the synthetic accounts P-100 (fleet 1 pilot), P-200 (fleet 2 pilot), M-001 (management) and A-001 (administrator), all with that password.
- Reading needs a signed-in account. Who sees which manual and revision is decided on the server; see [docs/ACCESS_CONTROL.md](docs/ACCESS_CONTROL.md).
- To use PostgreSQL instead, export `POSTGRES_DB` (with `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_HOST`, `POSTGRES_PORT`) or `DATABASE_URL` before these commands. Without them the backend uses SQLite. Setup steps are in [docs/DEVELOPMENT_GUIDE.md](docs/DEVELOPMENT_GUIDE.md).
- `ingest_xml` loads one manual revision. Add `--replace` to re-ingest a revision that is already stored.
- The admin portal (Team A) connection, including forms and release alerts, is off unless `UDL_INTEGRATION_ENABLED=1` with `UDL_BASE_URL` and `UDL_EFB_TOKEN` set; see [docs/team-a-live-runbook.md](docs/team-a-live-runbook.md). Never commit or share the token.
- Run the backend tests with `(cd backend && python manage.py test)`. Run from the repository root without `cd`, Django finds no tests.

### Frontend

Run these from the **`frontend/` directory**, in a second terminal.

```sh
npm install
VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npm run dev   # http://127.0.0.1:5173, sign in as P-100
npm test           # unit tests
npx tsc -b         # type check only
npm run build      # type check, then production build into frontend/dist/
npm run test:e2e   # browser tests; start their own servers on ports 8100, 5200 and 5201
npx playwright test --config playwright.auth.config.ts   # signed-in browser tests; ports 8102 and 5203
```

Without `VITE_DATA_SOURCE=api` the frontend reads mock data and runs without the backend.

### How the `/api` proxy works

`frontend/vite.config.ts` makes the Vite server (`npm run dev` on 5173, and `vite preview`) forward every `/api` request to the pilot backend at `http://127.0.0.1:8001`, or to `API_PROXY_TARGET` when set. The browser talks only to Vite, so the app uses relative URLs such as `/api/documents/` with no cross-origin setup. A production deployment needs a web server doing the same forwarding.

Full setup notes and troubleshooting are in [docs/DEVELOPMENT_GUIDE.md](docs/DEVELOPMENT_GUIDE.md).

## Configuration

All settings are environment variables. None is required for the default SQLite setup with sample data. See `backend/.env.example`.

| Variable | Default | Purpose |
|---|---|---|
| `EFB_SESSION_DAYS` | 30 | How long a sign-in lasts |
| `EFB_ANNOTATION_SYNC_ENABLED` | off | Annotation sync endpoint |
| `EFB_DEVICE_AUDIT_ENABLED` | off | Device audit upload |
| `EFB_AUTHORING_ENABLED` | off | Draft authoring endpoints |
| `EFB_FLEET_APPLICABILITY` | `{"fleet_1": "SAMPLE-100", "fleet_2": "SAMPLE-200"}` | Account fleet to XML applicability |
| `EFB_HISTORY_ROLES` | `admin` | Roles that open superseded revisions |
| `EFB_OVERLAP_POLICY` | `show-upcoming` | Or `current-only` |
| `EFB_ACCOUNTS_FILE` | `backend/auth_data/demo_accounts.json` | Sign-in accounts |
| `EFB_REVISION_TIME_ZONE` | `America/Chicago` | Where effective dates change |
| `POSTGRES_*` or `DATABASE_URL` | unset | Use PostgreSQL |
| `UDL_INTEGRATION_ENABLED` | off | Team A admin portal connection, forms and release alerts |
| `UDL_BASE_URL` | unset | Team A back end, for example `http://<host>:8000` |
| `UDL_EFB_TOKEN` | unset | Team A consumer token. Secret: never commit it |
| `UDL_POLL_INTERVAL` | 45 | Seconds between sync cycles (`udl_sync --loop`); 30 for the live run |

Sign-in is always required for reading in a normal install; only the browser-test settings turn it off.

## REST API

Every endpoint except `/api/health/` and `/api/auth/login/` needs `Authorization: Token <token>` from `POST /api/auth/login/`. Errors use one shape: `{"error": {"code": "...", "message": "..."}}`. A manual or revision the account may not read answers 404.

| Area | Endpoints |
|---|---|
| Sign-in | `POST /api/auth/login/`, `GET /api/auth/me/`, `POST /api/auth/logout/` |
| Library and reading | `GET /api/documents/`; `.../revisions/{rev}/navigation/`; `.../revisions/{rev}/topics/{topicId}/`; `.../revisions/{rev}/pdf/` and `pdf/outline/` |
| Deep links | `GET /api/documents/{docId}/resolve-node/?nodeId=&revision=` or `&on=YYYY-MM-DD` |
| Revisions | `GET /api/documents/{docId}/changes/?from=&to=`, `.../changes/nodes/{nodeId}/` |
| Offline | `GET .../revisions/{rev}/offline-package/`, `GET /api/search/index/` |
| Search | `GET /api/search/?q=` |
| Annotations | `POST /api/annotations/sync/`, `POST .../revisions/{rev}/annotation-status/` |
| Audit and authoring | `/api/audit/events/`, `/api/audit/verify/`, `/api/documents/{docId}/draft/...` (off by default) |
| Team A integration | `GET /api/integration/status/`, `packages/`, `POST packages/{id}/download/`, `events/`, `forms/`, `forms/{id}/`, `POST forms/{id}/submissions/` |

Response shapes are in [docs/BACKEND_GUIDE.md](docs/BACKEND_GUIDE.md) and [docs/team-a-integration.md](docs/team-a-integration.md).

## XML ingestion workflow

The pipeline was built in small steps. "Step 5A" to "Step 5I" are milestone names from the project plan. They are not identifiers in the code: no module, function or command is named after a step. The mapping of each name to a module follows the build order in [docs/PROJECT_RULES.md](docs/PROJECT_RULES.md) and the order of the merged pull requests.

| Step | What it does | Module |
|---|---|---|
| 5A | Validate the XML against `sample-data/schema/sample-fltpub.xsd` with a parser that blocks external entities, DTDs and network access | `backend/documents/xml_validation.py` |
| 5B | Extract root identity and the ten `meta` fields; reject a root `id`/`docType` that disagrees with `meta` | `backend/documents/xml_metadata.py` |
| 5C | Extract chapters, sections and topics in source order with permanent IDs and parent links | `backend/documents/xml_hierarchy.py` |
| 5D | Extract each topic's content blocks, check for duplicate IDs and unresolved cross-references | `backend/documents/xml_content.py` |
| 5E | Assemble one normalized payload plus an ingestion report | `backend/documents/xml_normalization.py` |
| 5F | Write document, version and nodes in one atomic transaction, then verify the stored tree | `backend/documents/ingestion.py` |

Key guarantees: permanent IDs are stored exactly as they appear in the XML and are never generated; a failed ingestion writes nothing; a revision already stored is refused unless `--replace` is given; and every read of a version re-checks tree integrity. Details are in [docs/BACKEND_GUIDE.md](docs/BACKEND_GUIDE.md#xml-processing-pipeline).

## Frontend architecture

- **Modes:** `VITE_DATA_SOURCE=api` reads the Django API; without it the app shows built-in mock data. `VITE_AUTH_MODE=api` turns on sign-in, as a normal install needs.
- **Routes** (`src/App.tsx`): `/` library, `/reader/:docId/:revision` reader, `/open?doc=&node=` deep links, `/compare/:docId`, `/search`, `/forms` and `/forms/:formId`, `/sign-in`, plus `/author/:docId` and `/audit` for administrators.
- **Reader** (`ApiReader.tsx`, `ReaderLayout.tsx`): contents tree, topic, "On this page", your annotations (including notes removed by a revision), change bars and revision alerts; interactive and PDF views.
- **Offline** (`src/offline/`, `sw/`): the service worker keeps the app; IndexedDB keeps every current and upcoming revision the account may read, its PDF and the search index. Details in [docs/OFFLINE.md](docs/OFFLINE.md).
- **Accounts on one iPad** (`src/offline/deviceOwner.ts`, `src/utils/annotationStore.ts`): a different account clears saved manuals; notes stay private per account.
- **Layout:** tablet-first CSS, light and dark themes.

## Testing and validation

Results on the final integration commit, 30 November 2026, locally (macOS, Python 3.14, Chrome) and in GitHub Actions:

| Suite | Command | Result |
|---|---|---|
| Backend, SQLite | `cd backend && python manage.py test` | 419 passed |
| Backend, PostgreSQL | Same, with `POSTGRES_*` set | 419 passed |
| Frontend unit | `npm test` | 138 passed |
| Browser, regression | `npm run test:e2e` | 38 passed |
| Browser, signed in, including forms against a stand-in portal | `npx playwright test --config playwright.auth.config.ts` | 14 passed |
| Type check, build | `npx tsc -b`, `npm run build` | Clean |
| Django checks | `manage.py check`, `manage.py makemigrations --check` | No issues |

**Not tested:** a physical iPad (browser tests use desktop Chrome), the live Team A portal, performance under load, a full accessibility audit, and production deployment. The iPad procedure is in [docs/IPAD_ACCEPTANCE_CHECKLIST.md](docs/IPAD_ACCEPTANCE_CHECKLIST.md).

## Known limitations

- **Live Team A connection** not yet run; see [docs/team-a-live-runbook.md](docs/team-a-live-runbook.md).
- **SSI** is marked, not restricted; the access and offline-storage policy is an open decision.
- **Accounts** are local demo accounts, not production SSO; tokens cannot be revoked before they expire.
- **Reader acknowledgment** is stored on the device only ([proposal](docs/READER_ACKNOWLEDGMENT_PROPOSAL.md)).
- **XSD:** the client's sample XSD refuses `compliance=` and `ssi=` attributes that Team A's spec allows; Team A's XSD is awaited.
- **`melItem` blocks** are skipped during ingestion.
- **Production:** no deployment configuration, HTTPS setup or web server; offline mode on an iPad needs HTTPS.

## Detailed documentation

| Document | Contents |
|---|---|
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | As-built architecture and end-to-end sequence with Team A |
| [docs/ACCESS_CONTROL.md](docs/ACCESS_CONTROL.md) | Fleet, role and revision access, sessions, emergency reading, shared iPads, SSI |
| [docs/OFFLINE.md](docs/OFFLINE.md) | Offline reading, search, PDF and notes sync |
| [docs/team-a-integration.md](docs/team-a-integration.md) | Team A adapter: what it does, endpoints, settings, open items |
| [docs/team-a-live-runbook.md](docs/team-a-live-runbook.md) | Live connection and the 14 acceptance tests |
| [docs/IPAD_ACCEPTANCE_CHECKLIST.md](docs/IPAD_ACCEPTANCE_CHECKLIST.md) | Physical iPad test procedure |
| [docs/BACKEND_GUIDE.md](docs/BACKEND_GUIDE.md) | Django architecture, XML pipeline, data model, API |
| [docs/FRONTEND_GUIDE.md](docs/FRONTEND_GUIDE.md) | React architecture and components |
| [docs/DEVELOPMENT_GUIDE.md](docs/DEVELOPMENT_GUIDE.md) | Setup, commands, Git workflow, troubleshooting |
| [docs/SECURITY.md](docs/SECURITY.md) | Security notes |
| [docs/INTEGRATION_TRACKER.md](docs/INTEGRATION_TRACKER.md) | Final integration merge log and fixes |
| [docs/READER_ACKNOWLEDGMENT_PROPOSAL.md](docs/READER_ACKNOWLEDGMENT_PROPOSAL.md) | Proposed server-side reader acknowledgment (not built) |
| [docs/REPOSITORY_GUIDE.md](docs/REPOSITORY_GUIDE.md), [docs/TECH_STACK.md](docs/TECH_STACK.md) | Repository map and technology details (written earlier in the project; parts predate the final integration) |
| [docs/PROJECT_RULES.md](docs/PROJECT_RULES.md), [docs/xml-inspection.md](docs/xml-inspection.md) | Engineering rules; dataset inspection |
| [contracts/provisional-contract.md](contracts/provisional-contract.md) | Provisional JSON contract |
| [sample-data/README.md](sample-data/README.md) | The client's synthetic dataset |
| [docs/external/](docs/external/) | Team 1's DMS guide v2, kept as received; superseded by Team A's v1.0 specification |
