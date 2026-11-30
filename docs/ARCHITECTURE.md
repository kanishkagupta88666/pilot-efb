# Architecture

As built on the final integration branch. Team A's side is described from its integration specification v1.0 (24 November 2026); Team A's code is not in this repository.

Two applications, each with its own back end and database, talk over an HTTP API:

- **Team A, the admin portal**: upload, review, approval, publishing and release of manuals, and forms. It is the single source of truth for what is published and when it takes effect.
- **Team B, the pilot app (this repository)**: a React PWA and a Django back end. Pilots sign in, read, annotate and work offline. The back end pulls released packages from the admin portal and installs them.

The pilot app never reads Team A's database, and the browser never calls Team A. Specification section 2.3 rules both out, because they would bypass Team A's permissions, SSI checks and audit trail.

## System

```mermaid
flowchart LR
  subgraph TeamA["Team A: admin portal"]
    AUI["Admin portal web UI<br/>upload · review · publish · distribution · forms"]
    ABE["Admin portal back end<br/>Django REST · localhost:8000"]
    ADB[("Admin database<br/>PostgreSQL<br/>documents, revisions, review,<br/>releases, audit, forms")]
    OUT[/"File outbox<br/>{docId}_{date}.package.zip"/]
    AUI --> ABE --> ADB
    ABE --> OUT
  end

  subgraph TeamB["Team B: pilot app (Pilot EFB)"]
    PWA["Pilot app PWA (React)<br/>iPad Safari · :5173<br/>service worker + IndexedDB"]
    PBE["Pilot app back end<br/>Django REST · localhost:8001<br/>signed pilot tokens · fleet and role access"]
    UDL["udl_integration<br/>client · sync · installer"]
    PDB[("Pilot app store<br/>SQLite (default) or PostgreSQL<br/>installed revisions, notes,<br/>sessions, cursor, packages")]
    PWA -- "/api, pilot token" --> PBE
    PBE --> PDB
    PBE --- UDL
    UDL --> PDB
  end

  UDL -- "HTTPS or local HTTP<br/>Authorization: Bearer consumer token<br/>events · packages · package.zip · ack · forms" --> ABE
  OUT -. "fallback: udl_import" .-> UDL
  Admins((Administrators<br/>owners, reviewers)) --> AUI
  Pilots((Pilots)) --> PWA
```

Token rules: the consumer token exists only in the pilot app server's environment, never in the browser. Pilot tokens never reach Team A.


## Pilot app internals

| Part | Responsibility | Code |
|---|---|---|
| XML pipeline | Validate against the XSD, extract metadata, hierarchy and blocks, ingest atomically | `backend/documents/xml_*.py`, `ingestion.py` |
| Read API and access | Library, topics, PDF, search, deep links, comparisons, offline packages; fleet and role checks on every read | `backend/documents/views.py`, `access.py` |
| Annotations | Per-account notes anchored to permanent IDs, carried across revisions, synced | `backend/documents/annotations.py` |
| Team A adapter | Events with a stored cursor, packages, safe ZIP and SHA-256 checks, install through the XML pipeline, acknowledgment after install, file fallback, marking-only refresh, sync lock, forms | `backend/udl_integration/` |
| PWA | Reader, library, forms; service worker and IndexedDB for offline | `frontend/src/`, `frontend/sw/` |

## End-to-end sequence

```mermaid
sequenceDiagram
  autonumber
  actor Owner as Document owner
  actor Rev as Reviewer / approver
  actor Adm as Team A administrator
  participant AP as Admin portal (Team A)
  participant PB as Pilot app back end (Team B)
  participant DB as Pilot app store
  participant PWA as Pilot app PWA
  actor Pilot

  Owner->>AP: Upload XML (+PDF), schema check, draft
  Rev->>AP: Review topic by topic, approve
  Rev->>AP: Publish with effective date (label e.g. 01 DEC 2026)
  Adm->>AP: Release package to the pilot app consumer
  loop every 30–60 s (udl_sync)
    PB->>AP: GET /api/public/events/?since=cursor (Bearer)
    AP-->>PB: events + next
    PB->>DB: store events, save cursor
    PB->>AP: GET /api/public/packages/
    AP-->>PB: packages (download: automatic | user)
  end
  alt download = automatic
    PB->>AP: GET /revisions/{id}/package.zip
  else download = user
    Pilot->>PWA: Press Download
    PWA->>PB: POST /api/integration/packages/{id}/download/
    PB->>AP: GET /revisions/{id}/package.zip
  end
  AP-->>PB: package.zip
  PB->>PB: Safe ZIP read, verify manifest.sha256, validate manifest and XML
  PB->>DB: Install revision (ingest content.xml / PDF, keep nodes.json, changes.json)
  PB->>AP: POST /api/public/ack/ {revision} (only after a successful install)
  AP-->>PB: 201 (first), 200 (repeat), Distribution shows delivered
  PWA->>PB: Library, alerts (pilot token, fleet and role checked)
  Pilot->>PWA: Open revision, notes carried forward
  PWA->>PWA: Save offline (service worker + IndexedDB)
```


## Responsibilities that overlap with the admin portal

| Function | Owner in the specification | In the pilot app |
|---|---|---|
| Authoring and publishing | Team A | Draft pages and endpoints exist, off by default (`EFB_AUTHORING_ENABLED`) |
| Audit trail | Team A for releases and deliveries | A pilot-side device event log only |
| XML validation and ingestion | Team A | Used to install packages, and to load the synthetic samples locally |
| Revision change record | Team A (`changes.json`, classify) | The pilot app computes its own diff for offline use; Team A's files are stored alongside |
| Deep-link resolution, search | Either | Both are implemented on the pilot side, as the specification allows |
| Read-and-sign | Out of scope | A device-only acknowledgment button, not read-and-sign |
