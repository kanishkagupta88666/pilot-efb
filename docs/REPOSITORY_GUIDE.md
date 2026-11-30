# Repository guide

What each folder and important file is for. Generated files, dependencies and local data (`node_modules/`, `.venv/`, `dist*/`, `db.sqlite3`, `backend/auth_data/`, `backend/udl_store/`, test results) are ignored by Git and not listed.

## Top level

| Path | Purpose |
|---|---|
| `README.md` | Technical introduction: architecture, setup, configuration, testing |
| `backend/` | Django back end |
| `frontend/` | React PWA |
| `sample-data/` | Synthetic client dataset |
| `contracts/` | Provisional JSON contract and sample from the start of the project; historical reference. The implemented API is described in the README and [BACKEND_GUIDE.md](BACKEND_GUIDE.md) |
| `docs/` | Technical documentation |
| `scripts/` | Back ends for the browser tests |
| `.github/workflows/` | CI: `backend-tests.yml`, `browser-tests.yml` |

## Backend

| Path | Purpose |
|---|---|
| `backend/manage.py` | Django command entry point |
| `backend/requirements.txt`, `requirements-dev.txt` | Dependencies; the development file adds a PDF fixture generator |
| `backend/.env.example` | Every setting, with placeholders |
| `backend/generate_demo_accounts.py` | Creates the four prototype accounts in `backend/auth_data/demo_accounts.json` |
| `backend/config/settings.py` | Settings, read from environment variables |
| `backend/config/database.py` | SQLite or PostgreSQL selection |
| `backend/config/urls.py` | Routes |
| `backend/config/settings_e2e.py`, `settings_e2e_auth.py` | Browser-test settings: throwaway database, fixed day; sign-in off or on |
| `backend/config/test_runner.py` | Test runner that opens reading for content tests; access tests turn sign-in back on |

### `backend/documents/`: core application

| Files | Purpose |
|---|---|
| `xml_validation.py`, `xml_metadata.py`, `xml_hierarchy.py`, `xml_content.py`, `xml_normalization.py`, `ingestion.py` | XML pipeline from validation to atomic ingestion |
| `pdf_rendition.py`, `pdf_only.py` | PDF outline mapping; PDF-only document ingestion |
| `models.py`, `migrations/` | `Document`, `DocumentVersion`, `DocumentNode`, `ContentAnchor`, `Draft`, `AuditEvent`, `Annotation` |
| `views.py` | Read API: library, navigation, topics, PDF, search, deep links, comparisons, offline packages |
| `access.py` | Read access: fleet, role, history and overlap |
| `auth_accounts.py`, `auth_tokens.py`, `auth_backend.py`, `auth_views.py` | Prototype accounts, signed tokens, authentication, sign-in endpoints |
| `permissions.py` | Write permissions and feature switches |
| `annotations.py`, `annotation_views.py` | Annotation sync and carry-forward status |
| `search.py`, `revision_diff.py`, `revision_status.py` | Search, revision comparison, revision status |
| `authoring.py`, `authoring_views.py`, `audit.py`, `audit_views.py` | Drafts (off by default); hash-chained audit log |
| `api_errors.py` | Error responses |
| `management/commands/` | `ingest_xml`, `ingest_pdf` |
| `tests.py`, `test_*.py`, `test_support.py`, `fixtures/` | Backend tests |

### `backend/udl_integration/`: Team A adapter

| Files | Purpose |
|---|---|
| `client.py` | HTTP client for Team A's API: Bearer token, retries, safe downloads |
| `sync.py` | Sync cycle: events, packages, delivery, acknowledgment |
| `package.py`, `installer.py` | Package validation and installation |
| `markings.py`, `locking.py` | Marking-only refresh; synchronization lock |
| `forms.py` | Form normalization and answer validation |
| `models.py`, `migrations/` | `SyncCursor`, `PublishEvent`, `ReleasedPackage` |
| `views.py`, `urls.py` | `/api/integration/` endpoints |
| `management/commands/` | `udl_check`, `udl_sync`, `udl_install`, `udl_import` |
| `tests/` | Adapter tests, with a synthetic package factory |

## Frontend

| Path | Purpose |
|---|---|
| `frontend/src/App.tsx`, `main.tsx` | Routes and entry point |
| `frontend/src/components/` | Library, reader (`ApiReader.tsx`, `ReaderLayout.tsx`), content blocks, PDF view, search, compare, annotations, checklists, revision alerts, admin portal releases, forms, sign-in |
| `frontend/src/api/` | API client (`client.ts`) and forms client (`forms.ts`) |
| `frontend/src/auth/` | Sign-in page, session, route guard, saved reading |
| `frontend/src/offline/` | Offline packages, saved copies, device revision status, account isolation, service worker registration |
| `frontend/src/annotations/`, `frontend/src/utils/` | Annotation display and store, device identity, local database, offline search, audit queue, acknowledgments |
| `frontend/src/types/` | API types |
| `frontend/src/data/`, `contracts/provisional-sample.json` | Built-in sample content for mock mode |
| `frontend/sw/` | Service worker and the Vite plugin that versions it |
| `frontend/public/` | Web app manifest and icons |
| `frontend/e2e/` | Browser regression tests (`playwright.config.ts`) |
| `frontend/e2e-auth/` | Signed-in browser tests and a stand-in Team A portal (`playwright.auth.config.ts`) |
| `frontend/e2e-demo/` | A one-run walkthrough of the features in a visible browser (`npm run demo`) |
| `frontend/vite.config.ts` | Development server on 5173, `/api` proxy to 8001, unit-test setup |

## Sample data

| Path | Purpose |
|---|---|
| `sample-data/xml/` | Eight synthetic XML revisions: FM-S100 Rev 0–3, FM-S200, FOM, MEL-S100, WOM |
| `sample-data/pdf/` | PDF renditions of the XML revisions |
| `sample-data/pdf-only/` | Two PDF-only bulletins |
| `sample-data/schema/sample-fltpub.xsd` | The client's schema, unchanged. Validation uses Team A's extension of it, `backend/documents/schema/udl-fltpub.xsd` |
| `sample-data/manifest.json` | Metadata for every document |
| `sample-data/revision-keys/` | Expected differences between revisions and the four annotation cases |
| `sample-data/deep_link_samples.json` | Seven deep-link test cases |
| `sample-data/README.md` | The client's description of the dataset |

## Documentation

The documentation index is at the end of the README.
