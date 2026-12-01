# Pilot EFB — Technical Handover and Access Guide (public version)

**For:** a technical team member taking over the integrated prototype, who needs to access, run, test, troubleshoot and maintain it without help from the original author.
**Prepared:** 30 November 2026, after the feature freeze (8:10 PM CST). Final client meeting: 2 December 2026.
**Scope:** a local prototype deployment, with synthetic data only. It is not an airline production system.

> **Public version.** No passwords, tokens, credential locations, machine-specific paths or private-repository details. Section 7 explains how to obtain authorized access.

## Status labels used in this guide

- **Verified:** checked against the code, GitHub or a run.
- **Reported:** from a terminal or test report, not re-run while writing this guide.
- **Unconfirmed:** could not be checked.

---

## 1. Project overview

Pilot EFB (Team B) is an iPad-friendly progressive web app for reading synthetic aviation manuals in XML and PDF. It was built for a university consulting engagement with an airline client. It works together with Team A's document management system ("UDL" admin portal). Team A handles authoring, review, publication and distribution; Pilot EFB handles the pilot's reading experience.

### Technical objectives (original technical plan)

1. Validate client XML against the XSD.
2. Parse it into a hierarchy that keeps permanent node IDs.
3. Serve it as JSON through a REST API.
4. Render it natively in React.
5. Provide PDF reading.
6. Sign-in and fleet assignment.
7. Revision status.
8. Search.
9. Deep links.
10. Revision-safe annotations.
11. Offline reading with sync.
12. Comparison.
13. Checklists.
14. An iPad PWA.

### Delivered

All of the above is in place, plus the Team A specification v1.0 integration: events, packages, SHA-256 checks, acknowledgment, forms, file fallback and marking refresh. The integration passed **14 of 14** formal acceptance tests live against Team A's application.

**Remaining limits:**
- no validation on a physical iPad;
- prototype authentication instead of SSO;
- SSI shown as a marking, not access control;
- compliance filtering not built.

---

## 2. Final system architecture

Two independent applications, each with its own back end and database. They are connected **only** by Team A's HTTP API, called server to server, plus an optional file-based fallback. **No database or back end is shared.** A shared-backend proposal is recorded as a pending decision and is not implemented.

### 2.1 Overall architecture

```mermaid
flowchart LR
  subgraph TeamA["Team A: Pilot-DMS (add/fixes 23e6090)"]
    AFE["Admin portal<br/>React + Vite :5174"]
    ABE["Django + DRF back end :8000"]
    ADB[("PostgreSQL 17 :5433")]
    AOUT[/"File outbox"/]
    AFE --> ABE --> ADB
    ABE --> AOUT
  end
  subgraph TeamB["Team B: Pilot EFB (main 7842413)"]
    POLL["Polling process<br/>udl_sync --loop (30 s)"]
    BBE["Django + DRF back end :8001"]
    BDB[("SQLite (demo)<br/>or PostgreSQL")]
    STORE[/"udl_store/<br/>packages, pdf, staging"/]
    BFE["Pilot app PWA<br/>vite preview :5173"]
    SW["Service worker + IndexedDB<br/>(browser)"]
    BFE --> BBE --> BDB
    POLL --> BDB
    POLL --> STORE
    BFE --- SW
  end
  POLL -- "HTTPS/HTTP + Bearer consumer token<br/>/api/public/events, packages, ack, forms" --> ABE
  BBE -- "forms, download requests<br/>(Bearer consumer token)" --> ABE
  AOUT -. "udl_import (file fallback)" .-> STORE
```

### 2.2 Publication to pilot

```mermaid
sequenceDiagram
  participant Author as Team A author / reviewer / approver
  participant A as Team A back end
  participant P as Pilot EFB polling
  participant B as Pilot EFB back end + DB
  participant App as Pilot app (iPad)
  Author->>A: upload, review, approve, publish (effective date)
  Author->>A: release to consumer "Team B pilot app"
  P->>A: GET /api/public/events/?since=cursor (Bearer)
  A-->>P: events + next (cursor stored)
  P->>A: GET /api/public/packages/
  alt download = automatic
    P->>A: GET package ZIP
    P->>P: safe extraction + SHA-256 per manifest
    P->>B: install DocumentVersion (permanent node IDs)
    P->>A: POST /api/public/ack/ {revision}
    A-->>P: 201 (repeat: 200, same deliveredAt)
  else download = user
    P->>B: record "offered"; wait for the pilot
    App->>B: POST /api/integration/packages/<id>/download/
    B->>A: download, verify, install, ack
  end
  App->>B: GET /api/integration/events/ (alerts)
  B-->>App: New release (Current / Upcoming)
```

### 2.3 Authentication and authorization

```mermaid
flowchart TD
  U["Pilot enters ID + password"] --> L["POST /api/auth/login/"]
  L --> F["auth_accounts.py:<br/>hash check against auth_data/demo_accounts.json"]
  F -->|ok| T["auth_tokens.py:<br/>signed token (30 days)"]
  T --> S["Browser session (src/auth/session.ts)"]
  S --> R["Each API call: Authorization: Token ..."]
  R --> AC["documents/access.py reader_for()"]
  AC --> FL{"Role"}
  FL -->|pilot| P1["Fleet applicability + ALL;<br/>no superseded revisions"]
  FL -->|management| M1["All fleets; no history"]
  FL -->|admin| A1["All fleets + history"]
  P1 & M1 & A1 --> RES["Allowed: 200 / not allowed: 404"]
  X["Team A consumer token"] -. "server env only (UDL_EFB_TOKEN)<br/>never sent to browsers" .-> TA["Team A API"]
```

### 2.4 Annotation synchronization

```mermaid
sequenceDiagram
  participant UI as Reader (XML)
  participant IDB as IndexedDB (per account)
  participant API as /api/annotations/sync/
  UI->>IDB: highlight / note / bookmark anchored to node ID
  Note over IDB: queued while offline
  IDB->>API: on reconnect: push queued changes (signed-in account)
  API-->>IDB: server state (account-private)
  UI->>API: GET .../annotation-status/ for a revision
  API-->>UI: unchanged / changed / moved / removed
```

### 2.5 Offline architecture

```mermaid
flowchart LR
  SW["sw.js (built app only)"] -->|"network-first pages;<br/>hashed assets"| Cache[("Cache Storage")]
  OP["offlinePackages.ts"] -->|"GET .../offline-package/<br/>whole manual"| IDB[("IndexedDB<br/>offlineStore.ts")]
  IDB --> Reader["Reader, search, revision status (Chicago)"]
  Owner["deviceOwner.ts"] -->|"different account signs in → clear"| IDB
  Reader -->|"offline edits"| Q["Pending sync queue"] -->|reconnect| Sync["/api/annotations/sync/"]
```

### 2.6 Revision lifecycle

```mermaid
stateDiagram-v2
  [*] --> Draft: Team A upload
  Draft --> InReview: submit
  InReview --> Approved: reviewer
  Approved --> Published: approver + effective date
  Published --> Released: release to consumer
  Released --> Installed: Pilot EFB verifies + installs
  Installed --> Upcoming: effective date in the future (Chicago)
  Installed --> Current: effective date reached
  Upcoming --> Current: midnight America/Chicago
  Current --> Superseded: next revision becomes current
  Superseded --> [*]: administrators only
```

---

## 3. Technology stack (verified against project files and installed packages)

| Layer | Technology | Purpose | Repository location |
|---|---|---|---|
| Team B back end | Python 3.14.6; Django 5.2.19 (`>=5.2,<6.0`); Django REST Framework 3.18.3 | API, ingestion, access control | `backend/requirements.txt` |
| Team B XML | lxml 6.2.1 | XSD validation, parsing | `backend/documents/xml_*.py` |
| Team B PDF | pypdf 6.21.4 | PDF outline and renditions | `backend/documents/pdf_*.py` |
| Team B database | SQLite (default, used in the demo); PostgreSQL 17 optional via psycopg 3.3.6 | Storage | `backend/config/settings.py`, `config/database.py` |
| Team B front end | React 19.3.0; react-router-dom 7.18.4; TypeScript 5.7.3; Vite 6.4.4 | PWA | `frontend/package.json` |
| Team B PDF viewer | pdfjs-dist 4.10.38 | PDF rendering in the browser | `frontend/src/components/PdfPrintView.tsx` |
| Team B offline | Service worker; IndexedDB | Offline reading | `frontend/sw/vitePlugin.ts` (generates `sw.js` at build time); `frontend/src/offline/`; `frontend/public/manifest.webmanifest` |
| Team B tests | Django test runner; Vitest 4.1.11; Playwright 1.64.1 (Chromium) | Automated tests | `backend/*/tests`, `frontend/src/**/*.test.ts(x)`, `frontend/e2e`, `frontend/e2e-auth` |
| CI | GitHub Actions; Ubuntu; Python 3.14; Node 22; `postgres:17` service | Pull request and `main` checks | `.github/workflows/backend-tests.yml`, `browser-tests.yml` |
| Local Node | Node 22.23.3 | Build and preview | — |
| Team A system | Django and Django REST Framework back end; PostgreSQL 17; React admin portal | Document management, publication, distribution | Team A's private repository |

---

## 4. Repository access

| Repository | Location | Visibility | Validated branch / commit |
|---|---|---|---|
| Team B, Pilot EFB | https://github.com/kanishkagupta88666/pilot-efb | **Public** | `main` at `7842413f76f28b1b4bb59a05671f79ef8ce98399` |
| Team A, Pilot DMS (admin portal) | Private; the location is shared by Team A with authorized members | **Private** | `add/fixes` at `23e6090` |

Use Team A's `add/fixes` branch at `23e6090`; a later feature branch that lacked the forms API and the compliance-enabled XSD was found incompatible.

### Access

- **Team B:** anyone can clone. To push, ask the repository owner for collaborator access. Direct pushes to `main` are against project rules; use a branch and a pull request.
- **Team A:** request read access from Team A's repository owner. Do not copy Team A's code into this repository.

### Team B structure (`main`)

```
backend/
  config/            settings.py (all EFB_* and UDL_* settings), urls.py, database.py
  documents/         ingestion, XML validation/parsing, access, auth, annotations, audit, search, diff, PDF
  udl_integration/   Team A client, sync, installer, package checks, markings, locking, forms, commands
  generate_demo_accounts.py, requirements.txt, .env.example
frontend/
  src/               App.tsx (routes), components/, auth/, offline/, annotations/, api/, config/, utils/
  e2e/               Playwright regression (offline, reader-ui, regression)
  e2e-auth/          signed-in Playwright tests (access, carryforward, device, forms, session, welcome, library-layout)
sample-data/         synthetic XML, PDF, XSD, revision keys, deep-link samples
docs/                architecture, guides, integration runbooks, DEMO_RUNBOOK, final-delivery/
contracts/           JSON contract (historical reference)
.github/workflows/   backend-tests.yml, browser-tests.yml
```

### Clone and configure

```sh
git clone https://github.com/kanishkagupta88666/pilot-efb.git
git clone <Team A repository URL, from Team A>     # needs access
cd <Team A checkout> && git checkout 23e6090        # or the add/fixes branch
```

Then follow [docs/DEMO_RUNBOOK.md](../DEMO_RUNBOOK.md). It covers PostgreSQL, Team A's configuration, migrations, sample loading, the consumer, Pilot EFB accounts, the back end, polling and the built app.
---

## 5. Local environment and directory structure

The demonstration runs on one computer, with the two repositories checked out side by side and runtime data kept **outside both repositories**:

| Item | Description |
|---|---|
| Pilot EFB checkout | Runs the back end (8001), polling and the built app (5173). Holds the SQLite database, the package store (`backend/udl_store/`: `packages/`, `pdf/`, `staging/`) and the Git-ignored accounts file |
| Pilot EFB Python environment | A virtual environment with `backend/requirements.txt` installed |
| Team A checkout | Runs Team A's back end (8000) and admin portal (5174), with its own environment and Git-ignored configuration |
| Team A runtime data | PostgreSQL data folder, Team A logs, outbox files, a data baseline |
| Local control script | Starts, checks and stops all services (section 8). Not in any repository |
| Logs | One log file per service, kept with the control script |
| Secrets | Restricted-permission files outside both repositories (section 7) |

**Portable setup:** PostgreSQL 17, Python 3.14, Node 22 and both repositories, then follow [docs/DEMO_RUNBOOK.md](../DEMO_RUNBOOK.md).
---

## 6. Application access

| Service | Port | URL or connection | Purpose | Startup method |
|---|---|---|---|---|
| Team A PostgreSQL 17 | 5433 | `127.0.0.1:5433`, database `udl` | Team A data | `demo.sh start` (pg_ctl) |
| Team A back end | 8000 | `http://127.0.0.1:8000` | Team A API (`/api/public/…`) | `demo.sh start` (`manage.py runserver`) |
| Team A admin portal | 5174 | `http://127.0.0.1:5174` | Authoring, review, publication, distribution, forms inbox | `demo.sh start` (Vite, `--strictPort`) |
| Pilot EFB back end | 8001 | `http://127.0.0.1:8001/api/` | Pilot EFB API | `demo.sh start` (`runserver --noreload`, with `EFB_ANNOTATION_SYNC_ENABLED=1`, `EFB_DEVICE_AUDIT_ENABLED=1`, `UDL_*`) |
| Pilot EFB polling | — | Outbound to 8000 | `udl_sync --loop` every 30 s in the demo (default `UDL_POLL_INTERVAL` is 45 s) | `demo.sh start` |
| Pilot EFB app | 5173 | `http://127.0.0.1:5173` | Built PWA (`vite preview`), proxying `/api` to 8001 | `demo.sh start`; rebuild with `demo.sh build` |

All services listen on **127.0.0.1 only** (verified on 30 Nov).

### Access from an iPad or another device (not yet done)

- **Binding.** Services bound to 127.0.0.1 can't be reached from another device. The app would need to be served on the LAN address.
- **Secure context.** A service worker (offline use) registers only on `localhost`, `127.0.0.1` or **HTTPS**. `http://<laptop-ip>:5173` loads, but offline use won't work. Use HTTPS with a certificate the iPad trusts (for example mkcert with its root CA installed and trusted on the iPad) or a TLS reverse proxy.
- **Team A is never called by the iPad.** Only Pilot EFB's server calls Team A, so the iPad never needs Team A's address or token.
- **Checklist.** Follow [docs/IPAD_ACCEPTANCE_CHECKLIST.md](../IPAD_ACCEPTANCE_CHECKLIST.md).

---

## 7. User accounts and permissions

### 7.1 Pilot EFB accounts (synthetic)

| ID | Display name | Role | Fleet → applicability | Reads | Superseded revisions |
|---|---|---|---|---|---|
| P-100 | Pilot 100 | pilot | `fleet_1` → `SAMPLE-100` | FM-S100, MEL-S100, plus ALL (FOM, WOM, Bulletins 26-01 and 26-02) | No |
| P-200 | Pilot 200 | pilot | `fleet_2` → `SAMPLE-200` | FM-S200, plus ALL | No |
| M-001 | Management | management | all | All documents | No |
| A-001 | Administrator | admin | all | All documents | **Yes** (`EFB_HISTORY_ROLES=admin`) |

**Configuration:**
- **Policy settings** (`backend/config/settings.py`):
  - `EFB_FLEET_APPLICABILITY`
  - `EFB_HISTORY_ROLES`
  - `EFB_OVERLAP_POLICY` (default `show-upcoming`)
  - `EFB_READING_REQUIRES_SIGN_IN` (on)
  - `EFB_SESSION_DAYS` (30)
- **Not found, not forbidden.** A document the caller may not read returns **404**, so pilots cannot discover other fleets' manuals.

### 7.2 Team A accounts (synthetic; Team A owns them)

| Account role | Used for |
|---|---|
| Administrator | Consumers, release, pickup (outbox), download policy |
| Owner contacts | Upload and submit revisions; one owner contact receives form 1, "Manual feedback" |
| Reviewer | Approves; must not be the uploader or submitter |
| Approver | Publishes with an effective date |

Team A manages these accounts and their credentials. Account names are listed in [docs/DEMO_RUNBOOK.md](../DEMO_RUNBOOK.md).

### 7.3 Obtaining credentials

| Secret | Handling | How to get it |
|---|---|---|
| Pilot EFB demo password | Kept by the technical lead in a restricted file outside the repository; only password hashes are stored on the server, in a Git-ignored file | Ask the technical lead through a secure channel. To rotate it, see section 17, "Login failure" |
| Team A consumer token | Kept in a restricted file outside both repositories; given to the Pilot EFB back end and polling only as the environment variable `UDL_EFB_TOKEN` | Team A's administrator creates or rotates it under **Distribution**. It is shown once |
| Team A database and account credentials | Team A's Git-ignored configuration | Team A owner |

**Never put a credential in a commit, document, chat, screenshot or slide.**
---

## 8. Starting and stopping the demonstration

The demonstration computer uses a **local control script** (not published in this repository), so no interactive session is needed to operate the application. It provides:

| Command | Effect |
|---|---|
| `start` | Starts only what is not running; checks versions, health and a first polling cycle |
| `status` | PID and health of every service, and polling errors |
| `verify` | Read-only check that the Team B and Team A data match their recorded baselines |
| `logs <service>` | Shows one service's log |
| `restart <service>` / `stop <service>` | One service at a time: `postgres`, `teama-backend`, `teama-frontend`, `teamb-backend`, `teamb-polling`, `teamb-frontend` |
| `build` | Rebuilds the Pilot EFB app (only after a code change, with `teamb-frontend` stopped) |
| `adopt` | Takes over services started by hand |
| `stop` / `stop --keep-db` | Stops everything; data is kept |

**Safety built into the script:**
- It never runs migrations, sample loading, seeds or ingestion, and never deletes data.
- It signals a process only when its PID, working directory and command line all match.
- A port held by something else is reported, not killed.
- Each service runs in its own session with input from `/dev/null`, so closing a Terminal window does not stop it.

**Without the script:** the equivalent manual commands for every service are in [docs/DEMO_RUNBOOK.md](../DEMO_RUNBOOK.md), sections 1, 2 and 5.
---

## 9. Back-end architecture (Team B, `backend/`)

| Concern | Modules |
|---|---|
| XML validation | `documents/xml_validation.py` against `documents/schema/udl-fltpub.xsd`, Team A's authoritative XSD with the optional `compliance` attribute (`58c5a00`). Strict: invalid XML is rejected |
| Metadata, hierarchy, blocks | `xml_metadata.py`, `xml_hierarchy.py`, `xml_content.py`, `xml_normalization.py` |
| Ingestion | `ingestion.py`; commands `ingest_xml`, `ingest_pdf` (not used for the demo, where content arrives from Team A) |
| Models | `documents/models.py`: `Document` → `DocumentVersion` (one per revision) → `DocumentNode` (tree, `parent` FK, unique permanent `node_id` per version); `ContentAnchor`; `Draft`; `AuditEvent`; `Annotation`. `udl_integration/models.py`: `SyncCursor`, `PublishEvent`, `ReleasedPackage` (FK to `DocumentVersion`) |
| Permanent node IDs | Client IDs such as `fm100-t1193` are stored as-is and never generated or changed. `number` is display only |
| PDF | `pdf_rendition.py` (PDF per revision, with the outline keyed to node IDs); `pdf_only.py` (bulletins) |
| Revision management | `revision_status.py`: current, upcoming or superseded from `effectiveDate` in America/Chicago (`EFB_REVISION_TIME_ZONE`). Effective date of installed packages comes from the **manifest** (`e08cc8a`) |
| Comparison | `revision_diff.py` (by node ID) |
| Search | `search.py` (keyword, non-generative); offline index endpoint |
| Annotations | `annotations.py`, `annotation_views.py`. Account-private; four-case status per revision |
| Audit | `audit.py`, `audit_views.py`. Append-only, gap-free numbering, SHA-256 hash chain, `verify` endpoint. The actor is always the signed-in account |
| Authentication | `auth_accounts.py` (hashed accounts file), `auth_tokens.py` (Django-signed token, 30 days), `auth_backend.py`, `auth_views.py`, `permissions.py` |
| Fleet permissions | `access.py`: server-side checks on every read |
| Team A integration | `udl_integration/`: `client.py` (HTTP, Bearer, retries, no redirects off-host), `sync.py`, `package.py` (ZIP and SHA-256 checks), `installer.py`, `markings.py` (`contentVersion` refresh), `locking.py` (one sync at a time), `forms.py`, `views.py`; commands `udl_check`, `udl_sync [--loop]`, `udl_install <id>`, `udl_import <folder>` |

---

## 10. Front-end architecture (Team B, `frontend/src/`)

| Concern | Files |
|---|---|
| Routing (`App.tsx`) | `/` library, `/reader/:docId/:revision`, `/open` (deep links: `doc`, `node`, optional `rev`), `/search`, `/compare/:docId`, `/forms`, `/forms/:formId`, `/sign-in`, `/audit`, `/author/:docId` (flag-gated), `*` not found |
| Authentication state | `auth/session.ts`, `AuthBoundary.tsx`, `AuthSignInPage.tsx`, `AccountMenu.tsx`, `profile.ts` (display names), `savedReading.ts` (emergency reading after expiry) |
| Library | `components/DocumentLibrary.tsx`, `LibraryHero.tsx` (welcome, summary cards), `RevisionSelector.tsx` |
| XML reader | `ApiReader.tsx`, `Reader.tsx`, `ReaderLayout.tsx`, `ContentBlocks.tsx`, `Outline.tsx`, `OnThisPage.tsx`, `TopicHeader.tsx`, `ChangeMarkers.tsx` |
| PDF | `PdfPrintView.tsx`, `pdfControls.ts` |
| Checklists | `ChecklistSection.tsx` |
| Annotations | `annotations/annotations.tsx`, `Annotations.tsx`, `YourAnnotations.tsx`, `AffectedAnnotations.tsx` |
| Notifications | `AdminPortalReleases.tsx` (New releases, Download button), `RevisionAlert.tsx`, `ConnectionStatus.tsx` |
| Forms | `FormsPage.tsx`, `api/forms.ts` |
| Comparison and search | `ComparePage.tsx`, `SearchPage.tsx` |
| Responsive layout | `styles.css`: two-line library rows below 1100 px; compact table; equal summary cards |
| Light and dark mode | `ThemeToggle.tsx` |
| Personalized greeting | "Welcome, Pilot 100", "Welcome, Pilot 200", "Welcome, Management" or "Welcome, Administrator" (PR #24, #25) |
| Service worker updates | `offline/registerServiceWorker.ts`. Checks for a new release when the app becomes visible and online; reloads only when nobody is typing |
| Offline | `offline/offlinePackages.ts`, `offlineStore.ts` (IndexedDB), `OfflinePanel.tsx` ("Saved on this iPad", **Check for updates** / **Save now**), `deviceOwner.ts`, `revisionStatus.ts` |

---

## 11. API documentation

### Two kinds of token

| Token | Who holds it | Header | Used for |
|---|---|---|---|
| **Team A consumer token** | Pilot EFB **server** only (`UDL_EFB_TOKEN`) | `Authorization: Bearer <consumer-token>` | Pilot EFB → Team A `/api/public/…` |
| **Pilot EFB account token** | The signed-in browser session | `Authorization: Token <session-token>` | Browser → Pilot EFB `/api/…` |

### 11.1 Team A endpoints called by Pilot EFB (from `udl_integration/client.py`)

| Method | Endpoint | Purpose | Auth | Request | Response | Errors |
|---|---|---|---|---|---|---|
| GET | `/api/public/events/?since=<cursor>` | Publication events | Bearer | `since` omitted the first time | `{events, next}` | 401 |
| GET | `/api/public/packages/` | Offered packages, with consumer | Bearer | — | consumer and packages | 401 |
| GET | package route (must start `/api/public/`) | Download ZIP | Bearer | — | ZIP | size cap; off-host refused |
| POST | `/api/public/ack/` | Delivery acknowledgment | Bearer | `{"revision": <id>}` | 201; repeat 200 with the same `deliveredAt` | 404 if not released to this consumer |
| GET | `/api/public/documents/` | Applicability, `contentVersion` | Bearer | — | list | 401 |
| GET | `/api/public/revisions/{id}/`, `/tree/`, `/nodes/{node}/` | Manifest, tree, node | Bearer | — | JSON | 404 |
| GET | `/api/public/documents/{doc}/in-force/?on=`, `/manifest/` | In-force revision, manifest | Bearer | — | JSON | 404 |
| GET | `/api/review/changes/?doc=&from=&to=` | Change records | Bearer | — | seven lists | 404 |
| GET | `/api/public/annotations/classify/` | Annotation classification | Bearer | doc, from, to, node | case | 404 |
| GET | `/api/public/resolve/` | Resolve node by date | Bearer | doc, node, on | number, title | 404 |
| GET | `/api/public/forms/` | Open forms | Bearer | — | forms | 401 |

```sh
curl -i -H "Authorization: Bearer $UDL_EFB_TOKEN" "$UDL_BASE_URL/api/public/packages/"   # 200
curl -i "$UDL_BASE_URL/api/public/packages/"   # 401 with WWW-Authenticate: Bearer
```

### 11.2 Pilot EFB endpoints (`backend/config/urls.py`, `udl_integration/urls.py`)

**Read requests need `Authorization: Token …`.** Without it they return 401. Anything the caller may not read returns 404.

| Method | Endpoint | Purpose | Request / response / errors |
|---|---|---|---|
| GET | `/api/health/` | Health | 200 |
| POST | `/api/auth/login/` | Sign in | `{"username","password"}` → 200 `{token, …}`; 401 on bad credentials |
| GET | `/api/auth/me/` | Current account | 200; 401 |
| POST | `/api/auth/logout/` | Sign out | 200 |
| GET | `/api/documents/` | Library (fleet-filtered, with status) | 200 |
| GET | `/api/documents/{doc}/revisions/{rev}/navigation/` | Tree | 200; 404 |
| GET | `/api/documents/{doc}/revisions/{rev}/topics/{topic}/` | Topic JSON | 200; 404 |
| GET | `/api/documents/{doc}/resolve-node/?nodeId=&on=YYYY-MM-DD` | Deep-link resolution, optionally by date | 200 `{number,title,…}`; 404 "No released revision … in force on {date}" |
| GET | `/api/documents/{doc}/changes/?from=&to=`; `/changes/nodes/{node}/` | Comparison | 200; 404 |
| GET | `/api/documents/{doc}/revisions/{rev}/pdf/`, `/pdf/outline/` | PDF and its outline | 200; 404 |
| GET | `/api/documents/{doc}/revisions/{rev}/offline-package/` | Whole manual for offline use | 200; 404 |
| GET | `/api/documents/{doc}/revisions/{rev}/annotation-status/` | Four-case status | 200 |
| POST | `/api/annotations/sync/` | Annotation sync (`EFB_ANNOTATION_SYNC_ENABLED`) | 200; 401 |
| GET | `/api/search/?q=`; `/api/search/index/` | Search; offline index | 200 |
| GET / POST | `/api/audit/events/`; GET `/api/audit/verify/` | Device audit (`EFB_DEVICE_AUDIT_ENABLED`); chain check | 200 |
| * | `/api/documents/{doc}/draft/…` | Authoring (`EFB_AUTHORING_ENABLED`, off) | Not for the demo |
| GET | `/api/integration/status/` | Sync status | 200 |
| GET | `/api/integration/packages/` | Packages visible to the caller (fleet-filtered) | 200 |
| POST | `/api/integration/packages/{id}/download/` | Pilot-chosen download | 200 `{status:"installed", acknowledged:true}`; 404 for another fleet |
| GET | `/api/integration/events/` | Release alerts | 200 |
| GET | `/api/integration/forms/`, `/forms/{id}/` | Forms | 200; 404 |
| POST | `/api/integration/forms/{id}/submissions/` | Submit a form | `{"answers":{…}}` → 201 `{formId,id,submittedAt,submittedBy}`; 400 with `details.fields`; a client-supplied `submittedBy` → 400 |

```sh
read -rs PW   # the demo password, typed and not echoed
TOKEN=$(python3 -c 'import json,sys;print(json.dumps({"username":"P-100","password":sys.argv[1]}))' "$PW" \
  | curl -s -H 'Content-Type: application/json' --data-binary @- http://127.0.0.1:8001/api/auth/login/ \
  | python3 -c 'import json,sys;print(json.load(sys.stdin)["token"])'); unset PW
curl -s -H "Authorization: Token $TOKEN" http://127.0.0.1:8001/api/integration/status/
```

---

## 12. Integration package format (`udl-release/1`)

```
<package>.zip
├── manifest.json        format "udl-release/1"; document and revision identity; effectiveDate; date label;
│                        contentVersion; compliance; classification; sha256 map {file: hash}
├── content.xml          the revision (validated against the authoritative XSD)
├── <rendition>.pdf      PDF rendition (or the only file for PDF-only bulletins)
├── nodes.json           node metadata, including topic-level SSI markings
└── changes.json         change records against the previous revision (seven lists)
```

File names other than `manifest.json` are representative; check a real package in `udl_store/packages/`.

**How the package is handled:**
- **Integrity.** Every file must match `manifest.sha256`. The archive is extracted safely: absolute paths, `..`, links and oversize content are refused, with limits from `UDL_MAX_PACKAGE_BYTES` and `UDL_MAX_UNCOMPRESSED_BYTES`. If any check fails, nothing is installed.
- **Identity.** The document and revision come from the manifest. Node IDs are kept exactly.
- **Effective date.** Taken from the **manifest**, not `content.xml` (fix `e08cc8a`).
- **Download policy.** `automatic` installs during sync. `user` is recorded as offered and waits for the pilot (`POST /api/integration/packages/{id}/download/` or `udl_install <id>`).
- **Cursor.** `SyncCursor` stores `next` in the same transaction as the events it covers. Events are de-duplicated by ID.
- **Acknowledgment.** Sent only after a successful install. A failed acknowledgment is retried on later cycles without reinstalling. Permanent refusals (404) are not retried.
- **Concurrency.** `locking.py` allows one sync at a time (`UDL_SYNC_LOCK_SECONDS`, 900).
- **File fallback.** `udl_import <folder>` applies the same checks to Team A outbox files. An acknowledgment for a package not released to this consumer stays parked (live test 14).
- **Metadata refresh.** If `contentVersion` changes for an installed revision, `markings.py` re-reads the manifest and tree. This is tested with simulated data only: Team A changes markings only on drafts.

---

## 13. Offline architecture

- **PWA.** `vite build` generates `sw.js` (plugin `frontend/sw/vitePlugin.ts`); the manifest is `public/manifest.webmanifest`. The service worker runs only in the built app, on localhost, 127.0.0.1 or HTTPS.
- **Caching.** Pages are fetched network-first. Assets have hashed names. `index.html` and `sw.js` are sent `no-cache`.
- **Whole manuals.** The offline-package endpoint downloads whole manuals into IndexedDB (`offlineStore.ts`).
- **Offline features:**
  - **search:** a local index;
  - **revision status:** computed in America/Chicago on the device (`revisionStatus.ts`), like the server;
  - **annotations:** queued in IndexedDB and pushed to `/api/annotations/sync/` on reconnect.
- **Account isolation.** `deviceOwner.ts` clears the previous account's saved manuals and notes when another account signs in.
- **Emergency reading.** After a session expires, saved manuals stay readable, but nothing new opens.
- **Cache invalidation.** A new build changes asset names. `registerServiceWorker.ts` checks for updates when the app becomes visible and reloads when nobody is typing.
- **Known limitation.** Automatic saving starts on a page load after sign-in. Workaround: sign in, reload the library or press **Check for updates**, then wait for "N revisions saved". The latest P-100 check saved 10 revisions in about one minute; an earlier check showed 9.

---

## 14. Testing and verification

| Suite | Command | Latest reported result |
|---|---|---|
| Back end on SQLite | `cd backend && python manage.py test` | **425 passed** |
| Back end on PostgreSQL | Same, with the PostgreSQL settings (see `docs/DEVELOPMENT_GUIDE.md`) | **425 passed** |
| Frontend unit | `cd frontend && npm test` (Vitest) | **153 passed** |
| TypeScript and build | `npx tsc -b && npm run build` | Passed |
| Playwright regression | `npx playwright test` | **38 passed** |
| Playwright signed-in | `npx playwright test --config playwright.auth.config.ts` | **28 passed** |
| Live Team A acceptance | `docs/team-a-live-runbook.md` | **14 of 14 passed** (30 Nov) |

**Totals.** 644 distinct test cases (425 + 153 + 38 + 28). 1,069 executions, because the 425 back-end tests ran on both databases. These are cumulative across the reported runs, not a single run against `7842413`.

### Kinds of evidence

| Kind | Meaning | Status |
|---|---|---|
| Mocked integration | Team A responses simulated (`udl_integration/tests`; `e2e-auth/fake_portal.py`) | In the suites above |
| Live integration | Against Team A's running application | 14 of 14 |
| Manual runtime | Four accounts signed in; service worker served; offline reading; data preserved | Verified 30 Nov |
| Physical device | Real iPad, Safari | Basic compatibility **reported** by the technical lead; comprehensive acceptance **unverified** |

### Live acceptance matrix

| # | Test | Live evidence |
|---|---|---|
| 1 | Consumer identity and discovery | `udl_check`: "Consumer: Team B pilot app" and 9 released packages |
| 2 | Invalid token | 401 with `WWW-Authenticate: Bearer`; `UdlAuthError … 401` |
| 3 | Events and cursor | 200 with `events` and `next`; cursor stored |
| 4 | Automatic download | 8 packages installed and acknowledged, `errors: []`; SHA-256 recomputed independently |
| 5 | Idempotent acknowledgment | Repeat 200 with the same `deliveredAt` |
| 6 | Unreleased revision | 404 for in-review, unreleased and nonexistent revisions |
| 7 | Live publication | WOM rev 8 installed and acknowledged 16.7 s after release; rev 9 within 15 s |
| 8 | Pilot-requested download | MEL-S100 offered until P-100 requested it; P-200 got 404 |
| 9 | Comparison | Matches the client keys on all seven lists, for rev 1→2 and rev 2→3 |
| 10 | Four annotation cases | Team A's classifier agrees |
| 11 | Seven dated deep links | Resolved as P-100 and A-001; P-200 refused |
| 12 | Removed content | `fm100-p00158` under "Removed in Revision 3" |
| 13 | Forms and inbox | 201 `submittedBy: "P-100"`; four answers in the recipient's inbox |
| 14 | File fallback | FOM rev 13 imported, then linked without reinstalling; Team A outbox package installed |

Timestamps for individual tests and Team A revision UUIDs were not recorded in the evidence.

---

## 15. Deployment and CI/CD

- **Workflows:**
  - `backend-tests.yml`: jobs `sqlite` and `postgresql` (`postgres:17`). It runs `makemigrations --check`, `test` and an ingest smoke test.
  - `browser-tests.yml`: jobs `frontend` (tsc, Vitest, build) and `playwright` (both configurations).
- **Triggers.** Pull requests and pushes to `main`; path filters apply.
- **Final CI.** On `7842413`, `frontend` and `playwright` passed. The backend jobs did not run, because PR #25 changed only the frontend. They last passed on the earlier merges.
- **Merged PRs** (times in CST):

| PR | Branch | Merge commit | Merged |
|---|---|---|---|
| #21 | Final integration | `2695921` | 30 Nov, 02:08 |
| #22 | README and docs | `21918ef` | 02:46 |
| #23 | Live Team A | `0cacbd9` | 14:04 |
| #24 | Personalized welcome | `1792e43` | 15:26 |
| #25 | Library refinements | `7842413` | 20:00 |

- **Local deployment.** The Pilot EFB app is built with `VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npx vite build` and served by `vite preview` on 5173. It is deployed and verified at `7842413`.
- **Feature freeze** from 30 Nov, 8:10 PM CST.
- **Cleanup (reported).** Temporary preview and test database processes were stopped; the demonstration database was not touched.
- **Safe future updates:**
  1. Branch from `main`.
  2. Open a pull request and get CI green and a review.
  3. Merge.
  4. On the demonstration computer: update the Pilot EFB checkout, stop the app, rebuild it, start it again, then run the verify check.

  Never run `migrate --fake`, reset or seed commands on the demo database.

This is a **local prototype deployment** on one laptop, not an airline production deployment.

---

## 16. Security and limitations

| Area | Implemented | Production requirement |
|---|---|---|
| Authentication | Hashed accounts file; Django-signed tokens (30 days); sign-in required to read | the client SSO (SAML or OIDC); token revocation; MFA |
| Authorization | Server-side fleet, history and overlap checks; 404 for anything not allowed | Admin-configured assignments |
| Secrets | Token and passwords in environment or mode-600 files; never logged or committed | Secrets manager |
| Integration | Bearer token server-side only; SHA-256; safe ZIP; size limits; no off-host redirects | Mutual TLS or a signed packages policy |
| SSI | Topic-level visual marking | Access control, protected offline storage, marking policy |
| Offline data | IndexedDB per account; cleared when the account changes | Encryption at rest; MDM-managed device |
| Transport | HTTP on 127.0.0.1 | HTTPS everywhere |
| Audit | Append-only hash-chained log; signed-in actor | Retention (six years plus superseded); central logging |
| Devices | — | MDM deployment |

No regulatory compliance or security certification is claimed.

---

## 17. Troubleshooting

| Problem | Likely cause | Diagnose | Safe recovery |
|---|---|---|---|
| App not loading (5173) | Front end stopped | Status check; `teamb-frontend` log | Restart `teamb-frontend` |
| Port already in use | Another process | `lsof -nP -iTCP:<port> -sTCP:LISTEN` | Stop that process yourself; the control script won't kill it |
| PostgreSQL unavailable | Server stopped | `pg_isready -h 127.0.0.1 -p 5433`; `postgres` log | Restart `postgres` (data kept) |
| Invalid consumer token | Token rotated or deactivated | Polling log shows 401; `python manage.py udl_check` | Obtain a new token from the Team A administrator (Distribution); update the server's restricted token file; restart `teamb-backend`, then `teamb-polling` |
| No packages offered | Not released to the consumer | Admin portal → Distribution | Release the revision to `Team B pilot app` |
| Checksum mismatch | Corrupt or altered package | Polling or `udl_sync` output `errors` | Nothing is installed. Ask Team A to republish; don't bypass the check |
| Installation failure | XSD violation; effective-date order | `errors` in the polling log | Fix the source revision in Team A; the effective date must be later than the previous release |
| Polling not working | Process stopped; lock held | Status check (polling line); `teamb-polling` log | Restart `teamb-polling`. A stale lock expires after 900 s |
| Wrong revision status | Date or time zone | Today in America/Chicago; manifest effective date | Expected at midnight Chicago. Reload. `EFB_FIXED_TODAY` is set only in `config/settings_e2e.py` (tests); the demo must not use those settings |
| Login failure | Wrong password; accounts file missing | Check the Git-ignored `backend/auth_data/` file exists | Rotate: move the old accounts file aside, run `generate_demo_accounts.py` with `EFB_DEMO_PASSWORD` (entered with `read -rs`) using the back end's virtual environment. Restore the old file if it fails. No restart is needed |
| Stale front end | Old page still open | Script hash vs build; `/sw.js` | Reload. Updates also load automatically when the app becomes visible |
| Offline manuals not saved | Saving starts after a page load | "Saved on this iPad" panel | Reload, or press **Check for updates**; wait for "N revisions saved" |
| Annotation sync failure | Flag off; offline; signed out | `/api/annotations/sync/` response | The back end needs `EFB_ANNOTATION_SYNC_ENABLED=1`; sign in again; the queue is kept |
| Form submission fails | Required field missing; Team A down | 400 `details.fields`; 5xx | Correct the fields; check the Team A back end |

---

## 18. Handover checklist

| Category | Items |
|---|---|
| **Delivered** | Pilot EFB `main` `7842413`; integration with Team A `23e6090`; local control script; documentation in `docs/` |
| **Verified** | 14 of 14 live tests; 644 automated tests (reported); six services healthy; four accounts; data preserved (13 revisions, 7,208 nodes, 13 package records, 61 stored files, 12 deliveries; audit events 21 → 175); service worker HTTP 200; polling without errors. Sources: the integration team report 8:10 PM and an independent check about 8:18 PM CST, partly re-checked read-only |
| **Limited** | Comprehensive physical-iPad acceptance unverified (basic compatibility reported); prototype authentication; SSI marking only; metadata refresh simulated only; offline save after a reload; HTTP on localhost |
| **Deferred** | Compliance filtering; notes in the PDF view; read-and-sign; push notifications; contextual search; video; graphic change detection |
| **Needs stakeholder decisions** | SSI policy; compliance filtering; naming; package format sign-off; acceptance criteria; shared backend; overlap and visual alignment |
| **To maintain it you need** | GitHub access to both repositories; the demo password and consumer token through a secure channel; Python 3.14, Node 22, PostgreSQL 17; [docs/DEMO_RUNBOOK.md](../DEMO_RUNBOOK.md); this guide |
