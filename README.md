# Pilot EFB — Electronic Flight Bag

[![Backend tests](https://github.com/kanishkagupta88666/pilot-efb/actions/workflows/backend-tests.yml/badge.svg?event=pull_request)](https://github.com/kanishkagupta88666/pilot-efb/actions/workflows/backend-tests.yml)
[![Browser tests](https://github.com/kanishkagupta88666/pilot-efb/actions/workflows/browser-tests.yml/badge.svg?event=pull_request)](https://github.com/kanishkagupta88666/pilot-efb/actions/workflows/browser-tests.yml)
![Python](https://img.shields.io/badge/Python-3.14-3776AB?logo=python&logoColor=white)
![Django](https://img.shields.io/badge/Django-5.2-092E20?logo=django&logoColor=white)
![React](https://img.shields.io/badge/React-19-61DAFB?logo=react&logoColor=black)
![TypeScript](https://img.shields.io/badge/TypeScript-5.7-3178C6?logo=typescript&logoColor=white)
![Vite](https://img.shields.io/badge/Vite-6-646CFF?logo=vite&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-supported-4169E1?logo=postgresql&logoColor=white)
![Playwright](https://img.shields.io/badge/Playwright-1.64-2EAD33?logo=playwright&logoColor=white)

Pilot EFB is an iPad-optimized, offline-capable aviation document management and reading prototype. It was developed through the University of Illinois Urbana-Champaign Business Intelligence Group consulting engagement for Aero Solutions Pro LLC.

The platform lets pilots discover, open, navigate and work with structured XML aviation manuals and PDF documents in one web experience. Pilots sign in, see the manuals for their fleet, read them as structured content or as the printed PDF, search, follow permanent links, annotate, use checklists, receive newly published revisions and keep reading without a network connection.

All manuals, fleets, procedures and accounts in this repository are **synthetic**: representative in structure and volume, and entirely fictional in content. Nothing here may be used for any operational purpose.

> **Run the full integrated application (Team A + Pilot EFB) on your laptop:** see **[docs/integrated-setup/](docs/integrated-setup/README.md)**.
> - [Quick start](docs/integrated-setup/PILOT-EFB-QUICK-START.md): Path 1 if you already run Pilot EFB.
> - [Troubleshooting](docs/integrated-setup/PILOT-EFB-TROUBLESHOOTING-GUIDE.md): including "Forms are not available on this server".
> - [Demo controller](docs/integrated-setup/demo-control/README.md): `./demo.sh start | status | verify | stop`.

> **Relationship to the unified application.** Team A publishes a unified build that runs United Document Library and Pilot EFB together, with an automatic consumer-key handoff and a front page. This repository stays the independent Team B deliverable. See [docs/INTEGRATION_GUIDE.md](docs/INTEGRATION_GUIDE.md) for what is standalone, what exists only in the unified build, the validation results by stage, and the known limitations.

## Final delivery status

| Item | Status |
|---|---|
| Final validated application commit | `main` at `7842413` (pull requests #21–#25 merged; feature freeze from 30 November 2026) |
| Live integration | **14 of 14** formal acceptance tests passed against Team A's running system (`add/fixes`, `23e6090`) |
| Automated tests | 644 distinct test cases, 1,069 cumulative executions across the reported validation runs ([details](#testing-and-validation)) |
| Demonstration | Six services (Team A database, back end and admin portal; Pilot EFB back end, polling and app) run detached on one computer, independent of any terminal window |
| Physical iPad | Basic compatibility reported; the full device acceptance checklist has not been completed |
| Final documentation | [docs/final-delivery/](docs/final-delivery/README.md): demonstration guide, technical handover and access guide, development change log |

This is an academic prototype with synthetic data. It is not production-ready.

## Contents

1. [Business problem](#business-problem)
2. [Platform capabilities](#platform-capabilities)
3. [Technology stack](#technology-stack)
4. [System architecture](#system-architecture)
5. [Integrated document ecosystem](#integrated-document-ecosystem)
6. [End-to-end document lifecycle](#end-to-end-document-lifecycle)
7. [XML ingestion and document processing](#xml-ingestion-and-document-processing)
8. [Data model and permanent identifiers](#data-model-and-permanent-identifiers)
9. [Revision management and annotation continuity](#revision-management-and-annotation-continuity)
10. [Offline architecture](#offline-architecture)
11. [Authentication and access control](#authentication-and-access-control)
12. [Team A integration API](#team-a-integration-api)
13. [Repository structure](#repository-structure)
14. [Installation and local development](#installation-and-local-development)
15. [Environment configuration](#environment-configuration)
16. [Application walkthrough](#application-walkthrough)
17. [Testing and validation](#testing-and-validation)
18. [Engineering principles](#engineering-principles)
19. [Technical documentation](#technical-documentation)
20. [Project context](#project-context)

## Business problem

An Electronic Flight Bag replaces the paper manuals a pilot carries. Doing that well raises several problems:

- **Volume.** A single flight manual in the sample set has 1,193 topics, thousands of content blocks and about 1,080 PDF pages. A fleet has several such manuals plus company-wide documents and bulletins.
- **Frequent revisions.** Manuals are revised throughout the year. A revision is often approved before it takes effect, so two revisions of the same manual are valid at the same time: one in force and one upcoming.
- **Knowing what is in force.** A pilot must never be unsure which revision applies today.
- **Finding procedures quickly.** A procedure has to be found in seconds, by words or by its place in the manual.
- **Renumbering.** Sections and topics move between revisions. A link or reference built on a section number or a page breaks when content moves.
- **Annotations across revisions.** A pilot's notes and highlights must survive a new revision, and the pilot must be told when the text under a note changed or disappeared.
- **Intermittent connectivity.** Manuals must stay readable on the flight deck, on the ramp and in hotels, with or without a network.
- **Distribution.** A newly published revision has to reach the right pilot group, and only that group.
- **A consistent tablet experience.** Reading, navigation and note-taking must work with touch on an iPad, in portrait and landscape.

Three design choices address these problems:

1. **Structured XML as the source.** The client's manuals are XML validated against an XSD. The XML defines what is a chapter, a topic, a caution or a checklist, so the application can render content precisely, navigate it, search it and compare revisions node by node.
2. **Permanent identifiers.** Every chapter, section, topic and content block carries a permanent `id` (for example `fm100-t1193`) that never changes across revisions. Its `number` (for example `01.10.1`) is only its current position. Deep links, bookmarks, notes and revision comparisons are anchored to the `id`.
3. **Revision-aware document management.** Every revision is stored with its effective date. The application works out which revision is current, upcoming or superseded, and carries pilots' annotations from one revision to the next.

## Platform capabilities

### Document management and reading

- **XML ingestion and rendering.** XML manuals are validated, normalized and stored on the server, then rendered in the browser as structured content.
- **PDF viewing.** Each XML revision can have its PDF rendition, shown in a paged viewer. Documents that exist only as PDF, such as the sample bulletins, are ingested from their text with permanent paragraph identifiers.
- **Hierarchical navigation.** A collapsible contents tree of chapters, sections and topics, breadcrumbs, and an "On this page" panel for the open topic.
- **XML and PDF rendition mapping.** The PDF outline is paired with the XML node identifiers, so the reader can move between a topic and its PDF page in either direction.
- **Structured content.** Paragraphs, notes, cautions, warnings, ordered and unordered lists, tables, checklists and cross-references.
- **Cross-reference navigation.** References inside the text open their targets by permanent identifier.
- **Revision indicators.** Each revision is labelled current, upcoming or superseded, with its revision and effective dates, and with the publisher's date label when it has one.
- **Effective-date access.** Revision status, and which revision opens by default, are derived from effective dates.

### Authentication and access control

- **Prototype accounts** with password sign-in.
- **Signed sessions.** Sign-in returns a signed, time-limited token that the app sends with every request.
- **Roles:** pilot, management and administrator.
- **Fleet-specific libraries.** A pilot sees the manuals for their fleet and those for all fleets.
- **Server-enforced authorization** on every read, download, search and annotation endpoint.
- **Historical revisions** (superseded) open only for authorized roles, administrators by default.
- **Account-owned annotations.** Each account sees and syncs only its own.

### Search and navigation

- **Keyword search** over the current revision of every manual the account may read, with matches shown in context. Search is non-generative: it finds the words in the manual.
- **Filters** by document type, fleet, category (fleet manuals, master documents for all fleets, supplemental bulletins) and content type (warnings and cautions, or checklist procedures).
- **Permanent node-ID navigation.** Any chapter, section, topic or block can be opened by its identifier.
- **Inbound deep links.** `/open?doc=FM-S100&node=fm100-t1193` opens the node in the current revision.
- **Effective-date resolution.** The API can resolve a node in the revision in force on a given date (`on=2026-07-15`).
- **Offline search** over the manuals saved on the device.

### Annotations and revision continuity

- **Highlights, notes and bookmarks**, anchored to permanent node identifiers.
- **Revision comparison.** Change markers per topic, and a compare page listing what was added, removed, moved or modified between two revisions.
- **Changed-content indicators.** An annotation whose text changed is flagged for the pilot to review.
- **Moved-content preservation.** An annotation follows its node when the node moves.
- **Removed content.** An annotation whose text is gone is kept, shown with its original text, and the pilot chooses to keep it as a note or discard it.
- **Server persistence and cross-device synchronization.** Annotations are stored on the server per account and appear on every device the pilot signs in on.
- **Offline annotations** are saved on the device and sent when the connection returns.

Annotations are made in the structured reading view. That view covers XML manuals and PDF-only documents, whose text is stored as topics with paragraph identifiers. The PDF page view supports page navigation, zoom and find, but not annotations.

### Pilot workflows

- **Interactive checklists** inside topics, with tick, progress and reset.
- **Standalone checklist library.** The library lists the checklists across the manuals, grouped by phase, for direct access.
- **Revision alerts.** A banner in the reader announces an upcoming revision, and the library lists new releases from the document management system.
- **Automatic and user-initiated downloads.** Released packages are installed automatically or wait for a pilot to request them, as the publisher decides.
- **Device-level reader acknowledgment.** A pilot can acknowledge a new revision; the acknowledgment is stored on the device.
- **Forms.** Pilots open forms defined in the document management system, fill them in and submit them. The submission is attributed to the signed-in account.

### Offline experience

- **Progressive Web App**, installable to the iPad Home Screen.
- **Service worker** that serves the application with no network.
- **Local document storage** of every current and upcoming revision the account may read, with its PDF.
- **Offline library**, reading, navigation, deep links and PDF.
- **Saved-document indicators** and storage use in the library.
- **Offline search** from a saved index.
- **Reconnection synchronization** of annotations.
- **Emergency access.** Saved manuals stay readable when a session expires.
- **Account isolation.** Saved manuals belong to the account that saved them and are removed when a different account signs in.

**Known limitation: offline saving after sign-in.** Automatic saving starts on a page load after sign-in, not immediately after the in-app sign-in. Before going offline:
1. Sign in.
2. Reload the library once, or press **Check for updates**.
3. Wait for "N revisions saved". It took about a minute for 10 revisions.

### User experience

- **Personalized greeting.** The library welcomes the signed-in account: "Welcome, Pilot 100", "Welcome, Pilot 200", "Welcome, Management" or "Welcome, Administrator".
- **Responsive document library.** On desktop and iPad landscape, a compact table keeps titles to at most two lines. Below 1100 px (iPad portrait), each document takes two lines: the title and Open, then revision, dates and status, each labelled.
- **Revision selection and summary cards.** Revision selectors share one width and show full labels such as "15 JUL 2026 (Rev 2)". The three summary cards have equal height, and Next revision shows the document and revision with its effective date.
- iPad-oriented responsive layout for portrait and landscape.
- Collapsible contents and annotation panels.
- Touch-sized controls.
- Light and dark appearance.
- PDF page navigation, zoom and find.
- Accessible patterns: labelled controls, landmarks, live status regions and visible keyboard focus.

## Technology stack

| Area | Technology | Version in use |
|---|---|---|
| Frontend | React, React DOM | 19.3 |
| Frontend | TypeScript | 5.7 |
| Frontend | Vite, with `@vitejs/plugin-react` | 6.4 |
| Frontend | React Router | 7.18 |
| Backend | Python | 3.14 in development and CI (3.11 or newer) |
| Backend | Django | 5.2 |
| Backend | Django REST Framework | 3.18 |
| Database | SQLite (default) | Bundled with Python |
| Database | PostgreSQL via psycopg 3 | psycopg 3.3.6; PostgreSQL 17 in CI |
| XML processing | lxml with XSD validation | 6.x |
| PDF (server) | pypdf: outlines and text extraction | 6.x |
| PDF (browser) | pdfjs-dist: rendering | 4.10 |
| Offline | Service worker, IndexedDB, Cache Storage, Web App Manifest | Browser APIs |
| Authentication | Django signed tokens (`django.core.signing`); DRF token authentication for scripts | Django 5.2, DRF 3.18 |
| Integration | REST over HTTP, Bearer token, JSON, ZIP release packages, SHA-256 checksums | Python standard library client |
| Testing | Django test runner; Vitest with Testing Library and jsdom; Playwright | Vitest 4.1, Playwright 1.64 |
| CI | GitHub Actions | Python 3.14, Node.js 22 |
| Version control | Git and GitHub | — |

Python dependencies are declared in `backend/requirements.txt`; JavaScript dependencies in `frontend/package.json`, pinned in `frontend/package-lock.json`.

## System architecture

```mermaid
flowchart TB
  subgraph Browser["Pilot's iPad: browser or Home Screen app"]
    UI["React application<br/>library, reader, search, compare<br/>annotations, checklists, forms"]
    SW["Service worker<br/>application shell"]
    IDB[("IndexedDB and Cache Storage<br/>saved revisions, PDFs, search index<br/>pending annotations")]
    UI --- IDB
    SW -.->|serves the app offline| UI
  end

  subgraph Backend["Pilot EFB back end: Django REST Framework, port 8001"]
    AUTH["Authentication<br/>signed tokens, accounts"]
    ACC["Authorization<br/>fleet, role, revision"]
    API["Read API<br/>library, navigation, topics, PDF<br/>search, deep links, comparisons<br/>offline packages"]
    ANN["Annotation service<br/>sync, carry-forward status"]
    PIPE["Document processing<br/>XSD validation, extraction<br/>normalization, ingestion"]
    INT["Integration adapter: udl_integration<br/>events, packages, install, ack<br/>forms, sync lock"]
    API --> ACC
    ANN --> ACC
    INT --> PIPE
  end

  DB[("SQLite or PostgreSQL<br/>documents, revisions, nodes<br/>annotations, integration state")]
  TA["Team A document management system<br/>separate back end and database"]

  UI -- "/api with Authorization: Token" --> AUTH
  AUTH --> API
  AUTH --> ANN
  AUTH --> INT
  API --> DB
  ANN --> DB
  PIPE --> DB
  INT --> DB
  INT -- "server to server, Bearer consumer token" --> TA
```

| Layer | Responsibility | Main code |
|---|---|---|
| **Presentation** | Renders the library, reader, PDF, search, comparisons, annotations, checklists and forms. Holds display logic only and never parses XML. | `frontend/src/` |
| **Application and API** | Authenticates every request, checks access and serves JSON. One module decides read access for every endpoint. | `backend/documents/views.py`, `access.py`, `auth_*.py`, `annotation_views.py` |
| **Document processing** | Turns source XML or PDF into validated, normalized records with permanent identifiers; derives search entries, revision differences and PDF mappings. | `backend/documents/xml_*.py`, `ingestion.py`, `pdf_only.py`, `pdf_rendition.py`, `search.py`, `revision_diff.py` |
| **Persistence** | Stores documents, revisions, nodes, anchors, annotations, audit events and integration state, with integrity constraints. | `backend/documents/models.py`, `backend/udl_integration/models.py`, migrations |
| **Integration** | Talks to the document management system server to server, installs release packages through the document-processing layer, and acknowledges delivery. | `backend/udl_integration/` |
| **Offline synchronization** | Saves revisions, PDFs and the search index on the device, serves them when the network is unavailable, and queues annotation changes until reconnect. | `frontend/sw/`, `frontend/src/offline/`, `frontend/src/utils/annotationStore.ts` |

## Integrated document ecosystem

Pilot EFB is the pilot-facing half (Team B) of a two-application system. The other half (Team A) is the document management and publishing system, referred to in the program as Pilot DMS or the United Document Library. The two exchange content through Team A's integration API, version 1.0 of 24 November 2026, with the content format `udl-release/1`.

| Team A: document management and publishing | Team B: Pilot EFB |
|---|---|
| Document authoring and management | Pilot authentication |
| Review and approval | Authorized document discovery |
| Publishing with an effective date | Installation of released revisions |
| Revision distribution and release packages | XML and PDF reading |
| Publication events | Search and navigation |
| Form definitions and recipients' inboxes | Pilot annotations, checklists and offline access |
| | Pilot interaction with forms |

```mermaid
flowchart LR
  subgraph A["Team A: document management system"]
    AUI["Admin portal web UI"]
    ABE["Back end: REST API"]
    ADB[("Team A database")]
    AUI --> ABE --> ADB
  end
  subgraph B["Team B: Pilot EFB"]
    PWA["Pilot web app, PWA"]
    PBE["Back end: Django REST<br/>with udl_integration"]
    PDB[("Pilot EFB database")]
    PWA -- "/api with pilot token" --> PBE --> PDB
  end
  PBE -- "GET events, packages, documents, forms<br/>POST ack, form submissions<br/>Authorization: Bearer consumer token" --> ABE
  ABE -.->|"file-based fallback: release package files"| PBE
```

- **Separate ownership.** Each application owns its back end and its database. Pilot EFB never reads Team A's database, and the browser never calls Team A.
- **Shared content contract.** A release package carries the source `content.xml` (validated against the client's schema), `nodes.json` (the contents tree), `changes.json` (the change record from the previous revision), an optional `rendition.pdf`, and a `manifest.json` with a `manifest.sha256` of checksums. Permanent node identifiers are the same in both systems.
- **Pull model.** Pilot EFB's server polls Team A for events and packages. Team A never calls Pilot EFB.
- **Validation status.** The two systems were connected live on 30 November 2026, with Team A's system running branch `add/fixes` at commit `23e6090`. All 14 formal acceptance tests passed, covering the whole path from an administrator's release in Team A to a pilot reading offline in Pilot EFB. One supplementary scenario, refreshing markings on an already published revision, is validated only against simulated responses; see [Testing and validation](#testing-and-validation).

## End-to-end document lifecycle

```mermaid
sequenceDiagram
  autonumber
  actor Admin as Document owner and approvers
  participant TA as Team A document management
  participant EFB as Pilot EFB back end
  participant DB as Pilot EFB database
  participant App as Pilot app
  actor Pilot

  Admin->>TA: Upload revision, XML with optional PDF
  TA->>TA: Schema check, draft enters review
  Admin->>TA: Approve
  Admin->>TA: Publish with effective date, release to Pilot EFB
  TA-->>TA: Publication event recorded
  loop Every poll interval
    EFB->>TA: GET /api/public/events/?since=cursor
    TA-->>EFB: New events and next cursor
    EFB->>DB: Store events and cursor
    EFB->>TA: GET /api/public/packages/
    TA-->>EFB: Released packages, automatic or user
  end
  alt Automatic download
    EFB->>TA: GET /api/public/revisions/{id}/package.zip
  else User-initiated download
    Pilot->>App: Download
    App->>EFB: POST /api/integration/packages/{id}/download/
    EFB->>TA: GET /api/public/revisions/{id}/package.zip
  end
  EFB->>EFB: Safe ZIP read, SHA-256, manifest and identity checks
  EFB->>DB: Install revision through the XML pipeline in one transaction
  EFB->>TA: POST /api/public/ack/ with the revision ID
  TA-->>EFB: 201 on first delivery, 200 on repeat
  App->>EFB: GET /api/documents/
  EFB-->>App: Library with the new revision and its status
  Pilot->>App: Open the revision
  App->>App: Save revision and PDF for offline reading
```

Two kinds of acknowledgment exist and are kept apart:

- **Package delivery acknowledgment** is sent by Pilot EFB's server to Team A after a package is installed successfully. It records that the revision reached Pilot EFB, and it is never sent before installation.
- **Pilot reader acknowledgment** is a pilot confirming in the reader that they have seen a new revision. In this prototype it is stored on the pilot's device only, and it never blocks reading.

## XML ingestion and document processing

```mermaid
flowchart LR
  X["Source XML<br/>sample-data/xml or content.xml"] --> V["Secure parse and XSD validation<br/>xml_validation.py"]
  V --> M["Metadata<br/>xml_metadata.py"]
  V --> H["Hierarchy<br/>xml_hierarchy.py"]
  V --> C["Content blocks<br/>xml_content.py"]
  M --> N["Normalized document<br/>xml_normalization.py"]
  H --> N
  C --> N
  N --> I["Atomic ingestion<br/>ingestion.py"]
  I --> D[("Document, DocumentVersion<br/>DocumentNode, ContentAnchor")]
  D --> S["REST API serialization<br/>views.py"]
  S --> R["React rendering<br/>ContentBlocks.tsx"]
```

1. **Secure parsing.** lxml parses with external entities, DTD loading and network access disabled.
2. **XSD validation** against `backend/documents/schema/udl-fltpub.xsd`, Team A's authoritative schema. It is the client's `sample-data/schema/sample-fltpub.xsd` (kept unchanged) plus an optional `compliance` attribute on chapters, sections, topics and blocks. A file that fails the schema is refused with line-numbered errors, and nothing is stored.
3. **Metadata extraction.** The document identity and the ten `meta` fields: document ID, title, type, applicability, revision, revision date, effective date, owner, change summary and classification. A root identity that disagrees with `meta` is refused.
4. **Hierarchy extraction.** Chapters, sections and topics in source order, each with its permanent `id`, positional `number`, title and parent.
5. **Content block extraction.** Each topic's blocks: paragraphs, notes, cautions, warnings, lists, tables, checklists and cross-references, each with its own permanent identifier.
6. **Identifier preservation.** Identifiers are stored exactly as they appear in the XML. The application never generates or renumbers them.
7. **Duplicate-ID validation.** An identifier used twice in a revision is an error.
8. **Cross-reference validation.** Every reference must point to an identifier in the same revision.
9. **Normalized assembly** of one document structure plus an ingestion report.
10. **Atomic ingestion.** The document, revision, nodes and block anchors are written in one database transaction, then the stored tree is verified. A failure leaves nothing behind. A revision already stored is refused unless `--replace` is given.
11. **Revision storage.** Each revision is a separate `DocumentVersion` with its own nodes, so revisions can be read, compared and resolved independently.
12. **API serialization.** The API returns navigation trees and topics as JSON. **The browser consumes normalized structured data and never parses source XML.**

**PDF processing** follows its own path:

- **PDF renditions** of XML revisions (`sample-data/pdf/`) are served as files. `pdf_rendition.py` reads each PDF's outline with pypdf and pairs its entries with the XML node identifiers, so each topic maps to its PDF pages.
- **PDF-only documents** (`sample-data/pdf-only/`, `manage.py ingest_pdf`) have no XML. `pdf_only.py` extracts their metadata, sections and paragraphs from the PDF text and stores them as topics with permanent identifiers, so they can be read, searched, linked and annotated like XML manuals.

## Data model and permanent identifiers

```mermaid
erDiagram
  Document ||--o{ DocumentVersion : "has revisions"
  DocumentVersion ||--o{ DocumentNode : "contains"
  DocumentNode ||--o{ DocumentNode : "parent of"
  DocumentVersion ||--o{ ContentAnchor : "indexes blocks"
  DocumentNode ||--o{ ContentAnchor : "topic holds"
  Document ||--o| Draft : "may have"
  DocumentVersion ||--o{ ReleasedPackage : "installed from"
  Document {
    string id PK "permanent document ID"
    string title
    string doc_type
  }
  DocumentVersion {
    int revision "unique per document"
    date revision_date
    date effective_date
    json metadata "meta fields, label, PDF, integration data"
  }
  DocumentNode {
    string node_id "permanent ID, unique per revision"
    string node_type "chapter, section, topic"
    string number "positional, may change"
    string title
    int position "document order"
    json content_blocks "topics only"
  }
  ContentAnchor {
    string anchor_id "permanent block ID"
    string anchor_type
  }
  Annotation {
    uuid id PK
    string owner "account"
    string kind "highlight, note, bookmark"
    string document_id
    int revision "revision it was made in"
    string node_id "permanent anchor"
    text anchor_text "text when annotated"
    bool detached "kept as note"
    bool deleted
  }
  ReleasedPackage {
    int revision_id "Team A revision ID"
    string doc_id
    string status "offered, installed, failed"
    string download "automatic or user"
    string applicability
    datetime acknowledged_at
  }
  PublishEvent {
    string event_id "permanent Team A event ID"
    string type "published, scheduled, in_force"
  }
  SyncCursor {
    string name "events cursor or sync lock"
    string value
  }
  AuditEvent {
    uuid event_id
    string action
    string actor
    string hash "hash-chained"
  }
```

| Model | Purpose |
|---|---|
| `Document` | One manual, identified by its permanent document ID, for example `FM-S100` |
| `DocumentVersion` | One revision of a document, with its revision and effective dates and the XML metadata. Unique per document and revision number |
| `DocumentNode` | A chapter, section or topic of one revision, with its permanent `node_id`, positional `number`, parent and document-order `position`. Topics hold their content blocks |
| `ContentAnchor` | Every block identifier in a revision and the topic that holds it, so any block resolves directly |
| `Annotation` | A highlight, note or bookmark, owned by an account and anchored to a permanent node identifier and the revision it was made in. Deletions are kept as tombstones so other devices learn of them |
| `Draft` | An unpublished edit of a document (authoring, off by default) |
| `AuditEvent` | A hash-chained record of device and server events |
| `ReleasedPackage` | A Team A release offered to Pilot EFB: download policy, installation state, checksum, applicability and delivery acknowledgment, linked to the installed `DocumentVersion` |
| `PublishEvent` | A Team A publication event, stored once by its permanent event ID |
| `SyncCursor` | The stored events cursor and the synchronization lock |

**Why permanent identifiers.** A section number such as `03.10.2` describes where content sits today; the next revision can renumber it. A page number is less stable still, because it depends on layout. Pilot EFB therefore resolves every deep link, cross-reference, comparison and annotation through the permanent `id`. In the sample data, `fm100-t0043` is topic 02.20.3 in the July revision and 03.50.4 in the December revision: it is the same topic, and a link to it keeps working.

## Revision management and annotation continuity

**Revision states.** For each document, on a given day:

| State | Rule |
|---|---|
| **Upcoming** | The effective date is after today |
| **Current, in force** | The latest effective date on or before today; if two share it, the higher revision number |
| **Superseded** | Effective on or before today, but not current |

"Today" is the date in **America/Chicago**: effective dates change at midnight Chicago time, as the integration contract specifies (`EFB_REVISION_TIME_ZONE`). The offline app applies the same rule on the device. A revision Team A publishes with today's date (a `published` event) is current at once; one with a later date (`scheduled`) is upcoming until that date (`in_force`). While a revision is upcoming, the reader shows the current one and announces the next.

**Annotation carry-forward.** When a pilot opens a revision other than the one an annotation was made in, the server compares the annotation's node across the two revisions (`POST .../annotation-status/`):

| Scenario | Application behavior |
|---|---|
| **Unchanged content** | The annotation remains associated with its permanent identifier and is shown in place, without interrupting the pilot |
| **Modified content** | The annotation is preserved and the change is indicated: the reader shows the text as it read when annotated next to the current text, and the pilot keeps the annotation on the new wording or deletes it |
| **Moved content** | The annotation follows the permanent identifier to its new topic and number, and the reader notes where it moved from |
| **Removed content** | The annotation is retained, not deleted. It is listed under "Removed in Revision N" with its original text, and the pilot keeps it as a note or discards it |

```mermaid
flowchart LR
  subgraph R1["Revision 1"]
    a1["fm100-p10029<br/>topic 01.10.1"]
    b1["fm100-p00260<br/>original text"]
    c1["fm100-p01732<br/>topic 03.50.1"]
    d1["fm100-p00060"]
  end
  subgraph R2["Revision 2"]
    a2["fm100-p10029<br/>topic 01.10.1"]
    b2["fm100-p00260<br/>revised text"]
    c2["fm100-p01732<br/>topic 18.20.15"]
    d2["not present"]
  end
  a1 -- "unchanged: shown in place" --> a2
  b1 -- "modified: flagged for review" --> b2
  c1 -- "moved: follows the ID" --> c2
  d1 -- "removed: kept for the pilot to decide" --> d2
```

**Persistence and synchronization.** Every annotation is written to the device first and marked unsynced, so annotating works offline. The device sends unsynced changes to `POST /api/annotations/sync/` on reconnect, on sign-in, on returning to the app and every minute. The server stores them under the signed-in account, never under a name taken from the request, keeps the newest version of each change, and returns the account's full set. That is how annotations made on another device arrive.

## Offline architecture

```mermaid
sequenceDiagram
  participant App as Pilot app
  participant SW as Service worker
  participant Store as IndexedDB and Cache Storage
  participant API as Pilot EFB back end

  App->>API: GET /api/documents/
  API-->>App: Library for this account
  App->>API: GET offline-package and pdf for each revision
  API-->>App: Navigation, every topic, PDF outline, PDF
  App->>Store: Save each revision in one transaction, save search index
  Note over App,API: Network lost
  App->>SW: Cold start
  SW-->>App: Application shell from cache
  App->>Store: Library, topics, PDF, search
  App->>Store: New note saved and marked unsynced
  Note over App,API: Network restored
  App->>API: POST /api/annotations/sync/ with unsynced changes
  API-->>App: The account's annotations
  App->>API: GET /api/documents/ to check for updates
  App->>Store: Download new revisions, then remove those no longer listed
```

- **Application shell.** At build time the service worker receives the list of application files and a version derived from their contents; each release installs a fresh cache and deletes the old one. API requests go to the network first.
- **Document downloads.** Every current and upcoming revision the account may read is downloaded whole (navigation, every topic, PDF outline and PDF) and written in one IndexedDB transaction, so a revision is never half saved. Updates are checked at start-up, on reconnect, on return to the app and every 15 minutes.
- **Offline reading and search.** When a request fails, the API client answers from the saved revision. Search uses the saved index.
- **Annotation queue.** Unsynced annotations wait in IndexedDB and are sent on reconnect.
- **Account isolation.** When a different account signs in, the previous account's saved manuals, PDFs, saved library, search index and saved pages are removed before the session starts. Annotations stay, because they are stored per account and each account sees only its own.
- **Emergency access.** If the session expires, manuals already on the device stay readable, online and offline. Nothing new is fetched without signing in, and a refused update check removes nothing.

The server remains the authority: it decides what each account may download, holds the annotations and receives every change. The device keeps copies for reading and a queue of changes.

## Authentication and access control

- **Prototype sign-in.** `POST /api/auth/login/` checks a password against prototype accounts created by `backend/generate_demo_accounts.py`, which stores password hashes in a Git-ignored JSON file. Four synthetic accounts are created: P-100 (fleet 1 pilot), P-200 (fleet 2 pilot), M-001 (management) and A-001 (administrator).
- **Signed sessions.** The response carries a token signed with Django's signing framework and valid for `EFB_SESSION_DAYS` (30 by default). The app keeps the session on the device, so it survives reloads and restarts, and sends `Authorization: Token <token>` with every request. Sign-out discards the token on the device.
- **Account identity** comes from the token only. Names in request bodies or headers are ignored.
- **Role-based access.** Pilots read their fleet's manuals; management and administrators read every fleet. Superseded revisions open only for the roles in `EFB_HISTORY_ROLES`, administrators by default. A pilot may still compare a revision with the one just before it, which the change markers need.
- **Fleet applicability.** Each manual's XML `applicability`, for example `SAMPLE-100` or `ALL`, is matched against the account's fleet through `EFB_FLEET_APPLICABILITY`.
- **Document authorization.** Every read endpoint checks access in `backend/documents/access.py` before returning content. A document or revision the account may not read is answered as not found, so other fleets' manuals are not disclosed. The frontend never decides access.
- **Annotation ownership.** Annotations are stored and returned per account, and a change to a manual the account cannot read is refused.
- **Sign-out and account isolation.** After sign-out, the last account's annotations are hidden on the device, and a different account signing in clears the saved manuals first.
- **Server-to-server consumer authentication.** The Team A consumer token is configured only on the Pilot EFB server (`UDL_EFB_TOKEN`) and sent only server to server as a Bearer token. It is never sent to the browser or returned by any endpoint.
- **SSI markings.** Topics that Team A marks as Sensitive Security Information carry an SSI marking in the reader. This is visual document metadata; the application does not enforce SSI clearance.

Details: [docs/ACCESS_CONTROL.md](docs/ACCESS_CONTROL.md) and [docs/SECURITY.md](docs/SECURITY.md).

## Team A integration API

**Team A endpoints consumed by the Pilot EFB back end** (`backend/udl_integration/client.py`), all with `Authorization: Bearer <consumer token>`:

| Method | Path | Purpose |
|---|---|---|
| GET | `/api/public/packages/` | Package discovery: releases offered to this consumer, with download policy |
| GET | `/api/public/revisions/{id}/package.zip` | Package download |
| GET | `/api/public/events/?since=` | Publication events since the stored cursor |
| GET | `/api/public/documents/` | Document metadata, including applicability and content version |
| GET | `/api/public/documents/{docId}/manifest/` | Revision manifests of a document |
| GET | `/api/public/documents/{docId}/in-force/?on=` | Revision in force on a date |
| GET | `/api/public/revisions/{id}/` and `/api/public/revisions/{id}/tree/` | One revision's manifest; its contents tree |
| GET | `/api/public/revisions/{id}/nodes/{nodeId}/` | One node |
| GET | `/api/public/resolve/?doc=&node=&on=` | Node resolution in the revision in force |
| GET | `/api/review/changes/?doc=&from=&to=` | Change comparison between two revisions |
| GET | `/api/public/annotations/classify/?doc=&from=&to=&node=` | Annotation classification for a node |
| POST | `/api/public/ack/` | Delivery acknowledgment, after installation |
| GET | `/api/public/forms/` | Forms retrieval |
| POST | `/api/public/forms/{id}/submissions/` | Forms submission |

**Pilot EFB endpoints exposed to the frontend** under `/api/integration/`, for signed-in accounts and filtered by fleet:

| Method | Path | Purpose |
|---|---|---|
| GET | `status/` | Whether the connection is enabled and configured; last poll; package counts |
| GET | `packages/` | Packages the account may see, with installation and delivery state |
| POST | `packages/{revisionId}/download/` | Install a user-download package now |
| GET | `events/` | Publication events, for alerts |
| GET | `forms/` and `forms/{id}/` | Forms the account may see; one form with the "submitted as" account |
| POST | `forms/{id}/submissions/` | Submit answers |

**Behavior**

- **Configuration** is by environment variables only (`UDL_*`; see [Environment configuration](#environment-configuration)). With the connection off, the application runs on the synthetic sample data alone.
- **Event cursor persistence.** The `next` value from the events endpoint is stored exactly as received, in the same transaction as the events it covers. Events are de-duplicated by their permanent ID.
- **Package validation.** A package is installed only when every check passes: size limits; flat, safe file names with no paths, links, encrypted entries or duplicates; the `udl-release/1` format; the SHA-256 of every file against `manifest.sha256`; the files required for its content type; and the document and revision number agreeing across the manifest, `nodes.json`, `changes.json`, the XML metadata and the package listing.
- **Effective date from the manifest.** Team A sets the effective date when a revision is published and stores `content.xml` unchanged, so the manifest's date is used. The date inside the XML is kept for reference.
- **Download policies.** `automatic` packages are installed during the sync cycle; `user` packages wait until a pilot requests them.
- **Installation** goes through the same XML or PDF ingestion as local files, in one transaction with staged files. It is idempotent: the same package again changes nothing, and different text under an installed revision number is refused.
- **Idempotent acknowledgment.** Acknowledgment is sent only after a successful installation and retried on later cycles without reinstalling. Team A answers 201 the first time and 200 afterwards. A revision Team A reports as not released to this consumer is not retried until it appears in the packages list.
- **Metadata-only `contentVersion` refresh.** When Team A changes only markings, the SSI and compliance markings are refreshed without re-ingesting the content, so annotations are untouched. This is validated with simulated responses only: Team A's system allows marking changes only before publication, so the scenario cannot occur live. In the live run, SSI markings arrived with the published revision and were shown per topic.
- **Synchronization locking.** A lease in the database stops two sync cycles from overlapping, and a crashed holder's lease expires. A pilot's download request during a cycle gets 409, with "try again in a minute".
- **File-based fallback.** Release package files delivered outside the API are installed with `manage.py udl_import`, with the same checks, and acknowledged once the API is reachable.
- **Errors and retries.** Network and server errors are retried with backoff; authentication errors are not. Failed installations are retried a limited number of times and reported.
- **Forms.** The submitter is the signed-in account, set by the server; a request that names a submitter is refused. Answers are validated by field type (text, long text, number, date, choice, yes/no) and required fields, and Team A's own field errors are passed back. A submission is sent once and never retried, and the form disables resending while it is in flight. If Team A does not confirm a submission, the pilot is told it may not have been received and must check before sending again.

The full adapter description and the live-connection procedure are in [docs/team-a-integration.md](docs/team-a-integration.md) and [docs/team-a-live-runbook.md](docs/team-a-live-runbook.md).

## Repository structure

```text
pilot-efb/
├── backend/
│   ├── config/                  Django settings, URLs, database selection, test runner,
│   │                            browser-test settings
│   ├── documents/               Core application
│   │   ├── xml_*.py, ingestion.py           XML validation, extraction, normalization, ingestion
│   │   ├── schema/udl-fltpub.xsd            Team A's authoritative schema, used for validation
│   │   ├── pdf_rendition.py, pdf_only.py    PDF outline mapping; PDF-only ingestion
│   │   ├── views.py, access.py              Read API and access control
│   │   ├── auth_*.py, permissions.py        Sign-in, signed tokens, write permissions
│   │   ├── annotations.py, annotation_views.py   Annotation sync and carry-forward
│   │   ├── search.py, revision_diff.py      Search; revision comparison
│   │   ├── authoring*.py, audit*.py         Drafts (off by default); audit log
│   │   ├── management/commands/             ingest_xml, ingest_pdf
│   │   ├── migrations/
│   │   └── tests.py, test_*.py              Backend tests
│   ├── udl_integration/         Team A integration adapter
│   │   ├── client.py, sync.py, package.py, installer.py
│   │   ├── markings.py, locking.py, forms.py
│   │   ├── views.py, urls.py, models.py, migrations/
│   │   ├── management/commands/             udl_check, udl_sync, udl_install, udl_import
│   │   └── tests/
│   ├── generate_demo_accounts.py
│   └── requirements.txt, requirements-dev.txt, .env.example
├── frontend/
│   ├── src/
│   │   ├── components/          Library, reader, PDF view, search, compare, forms, checklists
│   │   ├── api/                 API clients
│   │   ├── auth/                Sign-in, session, saved reading
│   │   ├── offline/             Offline packages, saved copies, revision status, account isolation
│   │   ├── annotations/, utils/ Annotation display and store, device identity, local database
│   │   └── types/               API types
│   ├── sw/                      Service worker and its build plugin
│   ├── public/                  Web app manifest and icons
│   ├── e2e/                     Browser regression tests
│   ├── e2e-auth/                Signed-in browser tests and a stand-in Team A portal
│   ├── playwright.config.ts, playwright.auth.config.ts, vite.config.ts
│   └── package.json, package-lock.json
├── contracts/                   Provisional JSON contract and sample (historical reference)
├── sample-data/                 Synthetic dataset: XML, PDF renditions, PDF-only bulletins,
│                                XSD, manifest, revision keys, deep-link samples
├── scripts/                     Back ends for the browser tests
├── docs/                        Technical documentation
└── .github/workflows/           Backend and browser CI
```

## Installation and local development

This section installs Pilot EFB on its own (standalone operation). To run it connected to Team A's system, with forms, publication alerts and package delivery, follow [docs/integrated-setup/](docs/integrated-setup/README.md) instead.

**Prerequisites:** Python 3.11 or newer (3.14 in development and CI), Node.js 20 or newer with npm (22 in CI), Git, and Google Chrome for the browser tests.

**1. Clone**

```sh
git clone https://github.com/kanishkagupta88666/pilot-efb.git
cd pilot-efb
```

**2. Back end**, from the repository root.

macOS and Linux:

```sh
python3 -m venv backend/.venv
source backend/.venv/bin/activate
python -m pip install -r backend/requirements.txt
python backend/manage.py migrate
for f in sample-data/xml/*.xml; do python backend/manage.py ingest_xml "$f"; done
for f in sample-data/pdf-only/*.pdf; do python backend/manage.py ingest_pdf "$f"; done
(cd backend && EFB_DEMO_PASSWORD='choose-a-local-demo-password' python generate_demo_accounts.py)
EFB_ANNOTATION_SYNC_ENABLED=1 EFB_DEVICE_AUDIT_ENABLED=1 python backend/manage.py runserver 127.0.0.1:8001
```

Windows (PowerShell):

```powershell
py -m venv backend\.venv
backend\.venv\Scripts\Activate.ps1
python -m pip install -r backend\requirements.txt
python backend\manage.py migrate
Get-ChildItem sample-data\xml\*.xml | ForEach-Object { python backend\manage.py ingest_xml $_.FullName }
Get-ChildItem sample-data\pdf-only\*.pdf | ForEach-Object { python backend\manage.py ingest_pdf $_.FullName }
$env:EFB_DEMO_PASSWORD = 'choose-a-local-demo-password'; Push-Location backend; python generate_demo_accounts.py; Pop-Location
$env:EFB_ANNOTATION_SYNC_ENABLED = '1'; $env:EFB_DEVICE_AUDIT_ENABLED = '1'
python backend\manage.py runserver 127.0.0.1:8001
```

- `migrate` creates `backend/db.sqlite3`. To use PostgreSQL, set the `POSTGRES_*` variables or `DATABASE_URL` before `migrate`; see [docs/DEVELOPMENT_GUIDE.md](docs/DEVELOPMENT_GUIDE.md).
- Ingestion loads the eight synthetic XML revisions and the two PDF-only bulletins.
- `generate_demo_accounts.py` creates the four prototype accounts with the password you choose, in `backend/auth_data/demo_accounts.json`, which Git ignores.

**3. Front end**, in a second terminal, from `frontend/`:

```sh
npm install
VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npm run dev
```

On Windows: `$env:VITE_AUTH_MODE='api'; $env:VITE_DATA_SOURCE='api'; npm run dev`.

**4. Open** http://127.0.0.1:5173 and sign in as P-100, P-200, M-001 or A-001 with the password you chose.

The development server on port 5173 forwards `/api` to the back end on port 8001. Team A's system is configured separately; in local development it typically runs on port 8000.

**Production build:** `npm run build` writes `frontend/dist/`, and `npx vite preview` serves it with the same `/api` forwarding. The service worker registers only in a built app, and browsers allow it only over HTTPS or on `localhost`.

## Environment configuration

Settings are read from environment variables; Django does not load `.env` files by itself. A template with placeholders is in `backend/.env.example`. Django's own secret key, debug mode and allowed hosts are fixed development values in `backend/config/settings.py`, which a deployment replaces.

| Variable | Default | Purpose |
|---|---|---|
| `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_HOST`, `POSTGRES_PORT` | Unset | Use PostgreSQL. Unset means SQLite |
| `DATABASE_URL` | Unset | PostgreSQL as one URL, instead of the variables above |
| `EFB_SESSION_DAYS` | `30` | Sign-in session length in days |
| `EFB_ACCOUNTS_FILE` | `backend/auth_data/demo_accounts.json` | Prototype accounts file |
| `EFB_FLEET_APPLICABILITY` | `{"fleet_1": "SAMPLE-100", "fleet_2": "SAMPLE-200"}` | Account fleet to XML applicability, as JSON |
| `EFB_HISTORY_ROLES` | `admin` | Roles that may open superseded revisions, comma-separated |
| `EFB_OVERLAP_POLICY` | `show-upcoming` | `current-only` hides upcoming revisions from other roles |
| `EFB_REVISION_TIME_ZONE` | `America/Chicago` | Time zone in which effective dates change |
| `EFB_ANNOTATION_SYNC_ENABLED` | Off | Server-side annotation sync; `1` enables |
| `EFB_DEVICE_AUDIT_ENABLED` | Off | Device audit upload; `1` enables |
| `EFB_AUTHORING_ENABLED` | Off | Draft authoring endpoints |
| `UDL_INTEGRATION_ENABLED` | Off | Connection to Team A: event polling, packages, release alerts and forms; `1` enables |
| `UDL_BASE_URL` | Unset | Team A back end, for example `http://<team-a-host>:8000` |
| `UDL_EFB_TOKEN` | Unset | Team A consumer token. **Secret:** set it in the shell, never in a committed file |
| `UDL_POLL_INTERVAL` | `45` | Seconds between cycles of `manage.py udl_sync --loop`; minimum 30 |
| `API_PROXY_TARGET` (frontend) | `http://127.0.0.1:8001` | Where the Vite server forwards `/api` |
| `VITE_AUTH_MODE` (frontend) | Unset | `api` turns on sign-in, which a normal installation needs |
| `VITE_DATA_SOURCE` (frontend) | `mock` | `api` reads the back end; `mock` shows built-in sample content with no back end |
| `VITE_API_BASE_URL` (frontend) | Empty | Absolute API address, when the API is not on the same origin |

**Standalone operation** is the default: no `UDL_*` variables. The application serves the synthetic data loaded with `ingest_xml` and `ingest_pdf`, and the forms page reports that forms are not available on the server.

**Connected operation:** set `UDL_INTEGRATION_ENABLED=1`, `UDL_BASE_URL`, `UDL_EFB_TOKEN` and `UDL_POLL_INTERVAL=30`, start the back end, and run `python backend/manage.py udl_sync --loop` in another terminal. Enter the token with `read -rs UDL_EFB_TOKEN && export UDL_EFB_TOKEN`, so it is neither echoed nor kept in shell history. The procedure is in [docs/team-a-live-runbook.md](docs/team-a-live-runbook.md); the complete local setup, with a controller that starts all six services, is in [docs/integrated-setup/](docs/integrated-setup/README.md).

## Application walkthrough

1. **Sign in** with a prototype account. The fleet 1 pilot (P-100) and the fleet 2 pilot (P-200) see different libraries.
2. **Open the library.** The library welcomes the account by name. Each manual is listed with its revision, dates and status. Indicators show what is saved on the device, and the Checklists section lists checklists by phase.
3. **Select a manual and revision.** The current revision opens by default; an upcoming one can be chosen from the revision selector.
4. **Navigate** the contents tree by chapter, section and topic. "On this page" jumps to the notes, cautions, warnings, tables and checklists in the topic.
5. **Search** for operational content, for example "anti-ice", and narrow by document type or content type. A result opens at its paragraph.
6. **Open XML or PDF.** The PDF view opens at the topic's page, with page navigation, zoom and find, and returns to the topic.
7. **Follow a deep link** such as `/open?doc=FM-S100&node=fm100-t1193`, which opens topic 01.10.1, "New Sample Topic: Engine Anti-Ice".
8. **Annotate.** Select words to highlight them or add a note, or bookmark the place. The annotation appears on the pilot's other devices.
9. **Use a checklist.** Tick items, follow progress and reset.
10. **Read offline.** Manuals are saved automatically ("N revisions saved"); after signing in, reload once or press **Check for updates** first. With the network off, the app starts, opens saved manuals and PDFs, searches them and accepts new notes.
11. **Reconnect.** Notes written offline sync, and new revisions are downloaded.
12. **Receive a publication alert.** When Team A publishes a revision, it appears under New releases; a revision released for user download has a Download button.
13. **Open the new revision.** It appears in the library with its status. Annotations carry forward: unchanged ones in place, changed ones flagged, moved ones followed, removed ones listed for a decision.
14. **Submit a form** in connected operation. Open Forms from the library, fill in a form and send it. The confirmation shows the submission number and the account it was sent as.

## Testing and validation

Final verified test inventory for the delivered application (final validated commit `7842413`), from the validation runs reported on 30 November 2026:

| Test suite | Result |
|---|---:|
| Backend — SQLite | 425 passed |
| Backend — PostgreSQL | 425 passed |
| Frontend unit tests | 153 passed |
| Playwright regression | 38 passed |
| Playwright signed-in workflows | 28 passed |
| TypeScript validation | Passed |
| Production build | Passed |
| GitHub Actions CI | Passed |
| Live Team A acceptance tests | 14 of 14 passed |

The backend suite runs on both database engines. That makes **644 distinct automated test cases** (425 + 153 + 38 + 28) and **1,069 cumulative suite executions** across the reported validation runs. These figures add up the latest reported result of each suite; they are not a single test run against the final commit. GitHub Actions on `7842413` ran the checks that apply to its frontend-only change (`frontend` and `playwright`), and both passed; the backend checks last ran on the earlier merges.

**Live integration acceptance**

On 30 November 2026, Pilot EFB was connected to Team A's running system (branch `add/fixes`, commit `23e6090`) and the 14 formal acceptance tests of the integration specification were run against it. All 14 passed:

| # | Test | Result |
|---|---|---|
| 1–3 | Consumer identity; anonymous and invalid tokens refused with 401; events with a persisted cursor | Passed |
| 4–5 | Automatic download, SHA-256 verification, installation and delivery acknowledgment (201, then 200 on repeat) | Passed |
| 6 | Acknowledging a revision not released to Pilot EFB is refused with 404 | Passed |
| 7 | A revision published and released live is picked up from its event, installed and acknowledged within one polling cycle | Passed |
| 8 | A user-download package waits until a pilot requests it | Passed |
| 9 | Revision comparison matches the client's answer keys on all seven lists | Passed |
| 10 | The four annotation cases (unchanged, changed, moved, removed) | Passed |
| 11 | The seven dated deep links, and refusal for a pilot of another fleet | Passed |
| 12 | A note on removed content is listed with its original text | Passed |
| 13 | A form submitted as the signed-in pilot arrives in the recipient's inbox with its answers | Passed |
| 14 | File fallback, including a package file from Team A's own outbox; a later API release is linked without reinstalling or acknowledging twice | Passed |

The run also covered fleet authorization, XML and PDF-only reading, current and upcoming revisions, SSI topic markings, compliance tags (accepted through the authoritative XSD), offline reading and reconnection synchronization. It found two defects on the Pilot EFB side, both fixed and covered by tests: the schema did not accept Team A's `compliance` attribute, and the installer required the XML's effective date to equal the date chosen at publication.

**Formal live acceptance and the simulated metadata-refresh scenario.** The 14 tests above ran against Team A's live system. Refreshing the SSI or compliance markings of an already published revision through `contentVersion`, without a new package, is a supplementary scenario. Team A's system allows marking changes only before publication, so this scenario cannot occur live; it is validated with simulated responses in `backend/udl_integration/tests/`.

**Commands**

```sh
cd backend && python manage.py test        # backend: SQLite, or PostgreSQL with POSTGRES_* set
cd frontend && npm test                    # unit tests
cd frontend && npx tsc -b && npm run build # type check and production build
cd frontend && npm run test:e2e            # browser regression; uses ports 8100, 5200, 5201
cd frontend && npx playwright test --config playwright.auth.config.ts   # signed-in workflows; ports 8102, 5203, 8199
```

**Continuous integration.** `.github/workflows/backend-tests.yml` runs the backend suite on SQLite and on PostgreSQL 17; `.github/workflows/browser-tests.yml` runs the frontend type check, unit tests and build, then both Playwright suites. Both run on pull requests and on pushes to `main` that touch the code they test, the browser workflow also on pushes to `integration/**` branches, and both can be started by hand from the Actions tab (`workflow_dispatch`).

Set `E2E_PYTHON` to the back end's virtual-environment interpreter if `python3` is not it. The browser tests start their own servers with a throwaway database and use the installed Chrome; set `E2E_CHANNEL=` to use Playwright's Chromium instead.

**Coverage**

| Area | Tests |
|---|---|
| XML validation, extraction and atomic ingestion; database integrity | `backend/documents/tests.py` |
| API behavior, response shapes, errors, query counts; deep links; revision status | `backend/documents/test_api.py` |
| Authentication, fleet and role authorization, sessions | `backend/documents/test_access.py`, `test_security.py`, `test_offline.py` |
| Revision comparison | `backend/documents/test_revision_diff.py` |
| Annotation persistence and carry-forward | `backend/documents/test_annotations.py` |
| Search, PDF renditions, PDF-only documents, audit, authoring | `test_search.py`, `test_pdf_rendition.py`, `test_pdf_only.py`, `test_audit.py`, `test_authoring.py` |
| Integration: package validation, installation, events, acknowledgment, forms, metadata refresh, synchronization concurrency | `backend/udl_integration/tests/` |
| Frontend units: library, reader, content blocks, API client, offline store, sign-in, annotation privacy, forms | `frontend/src/**/*.test.ts(x)` |
| Browser regression: reader, search, compare, notes, checklists, PDF controls, offline start and reading | `frontend/e2e/` |
| Browser signed-in workflows: four accounts, revisions by role, seven deep links, session expiry, account switching, two-device and offline sync, four carry-forward cases, forms | `frontend/e2e-auth/` |

**Scope of validation**

- **Live integration testing.** The 14 formal acceptance tests ran against Team A's live system, as described above.
- **Synthetic portal testing.** The automated suites test the integration adapter against mocked Team A responses and synthetic release packages, and the forms workflow against a stand-in portal (`frontend/e2e-auth/fake_portal.py`).
- **Desktop browser testing.** The browser suites run in desktop Chrome through Playwright.
- **Responsive viewport testing.** Layouts were checked at iPad viewport sizes in desktop Chrome.
- **Not part of this validation:** testing on a physical iPad, for which the procedure is [docs/IPAD_ACCEPTANCE_CHECKLIST.md](docs/IPAD_ACCEPTANCE_CHECKLIST.md). The prototype is not production-ready, and SSI topics are marked, not restricted.

## Engineering principles

- **Permanent identifiers over positional references.** Links, annotations and comparisons use node IDs, never numbers or pages.
- **Structured XML as the source of document hierarchy.** The server validates and normalizes; the browser renders structured data.
- **Separation of frontend and backend responsibilities.** The browser presents; the server validates, decides access and persists.
- **Revision-aware document management.** Every revision is stored, dated and resolvable.
- **Offline-first pilot workflows.** Reading and annotating do not depend on the network.
- **Server-enforced authorization**, decided in one module for every endpoint.
- **Transactional data integrity.** Ingestion and package installation are all-or-nothing.
- **Validated release packages.** Integrity, safety and identity are checked before anything is installed.
- **API-based interoperability.** Separate systems and databases, one contract.
- **Environment-based configuration.** No secrets or environment specifics in code.
- **Synthetic-data isolation.** Only fictional content in the repository and in testing.
- **Automated regression testing** on two database engines and in the browser, in CI.
- **Reproducible development environments** from a fresh clone.

## Technical documentation

| Topic | Document |
|---|---|
| Architecture and end-to-end sequence | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| Backend architecture, XML processing, data model, API | [docs/BACKEND_GUIDE.md](docs/BACKEND_GUIDE.md) |
| Frontend architecture | [docs/FRONTEND_GUIDE.md](docs/FRONTEND_GUIDE.md) |
| Repository guide | [docs/REPOSITORY_GUIDE.md](docs/REPOSITORY_GUIDE.md) |
| Technology stack | [docs/TECH_STACK.md](docs/TECH_STACK.md) |
| Development setup, PostgreSQL and test commands | [docs/DEVELOPMENT_GUIDE.md](docs/DEVELOPMENT_GUIDE.md) |
| Access control, sessions, shared devices, SSI | [docs/ACCESS_CONTROL.md](docs/ACCESS_CONTROL.md) |
| Security | [docs/SECURITY.md](docs/SECURITY.md) |
| Offline architecture | [docs/OFFLINE.md](docs/OFFLINE.md) |
| Team A integration adapter | [docs/team-a-integration.md](docs/team-a-integration.md) |
| Team A live integration runbook and acceptance tests | [docs/team-a-live-runbook.md](docs/team-a-live-runbook.md) |
| Integrated demonstration setup (both systems) | [docs/DEMO_RUNBOOK.md](docs/DEMO_RUNBOOK.md) |
| Final delivery: demonstration guide, technical handover, development change log | [docs/final-delivery/](docs/final-delivery/README.md) |
| Physical iPad test procedure | [docs/IPAD_ACCEPTANCE_CHECKLIST.md](docs/IPAD_ACCEPTANCE_CHECKLIST.md) |
| Project status and delivery history | [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) |
| Engineering rules | [docs/PROJECT_RULES.md](docs/PROJECT_RULES.md) |
| Sample dataset inspection | [docs/xml-inspection.md](docs/xml-inspection.md) |
| Synthetic dataset | [sample-data/README.md](sample-data/README.md) |
| Provisional API contract (historical reference) | [contracts/provisional-contract.md](contracts/provisional-contract.md) |
| Final integration record | [docs/INTEGRATION_TRACKER.md](docs/INTEGRATION_TRACKER.md) |
| Reader acknowledgment design note | [docs/READER_ACKNOWLEDGMENT_PROPOSAL.md](docs/READER_ACKNOWLEDGMENT_PROPOSAL.md) |
| Earlier integration guide from Team 1 (historical) | [docs/external/](docs/external/) |

## Project context

Pilot EFB is an academic consulting prototype developed for Aero Solutions Pro LLC through the University of Illinois Urbana-Champaign Business Intelligence Group. It demonstrates structured aviation document access, revision continuity, offline pilot workflows and integration with a separate document publishing system, using synthetic representative content.
