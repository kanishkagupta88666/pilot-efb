# Technology stack

Every technology the application uses, with the declared version range, the version in use when the final integration was verified (30 November 2026), and where it is used.

- **Declared** is the range in a dependency file. **In use** is what the verification ran with.
- Frontend versions are pinned by `frontend/package-lock.json`, so `npm ci` reproduces them.
- The backend has no lockfile: `pip install -r backend/requirements.txt` may choose newer versions inside the declared ranges.

Verification environment: macOS with Python 3.14, Node.js 22.23, npm 10.9, SQLite 3.53 and Google Chrome. CI: Ubuntu, Python 3.14, Node.js 22, PostgreSQL 17.

## Backend

| Technology | Declared | In use | Purpose | Where |
|---|---|---|---|---|
| Python | 3.11 or newer | 3.14 | Language | CI `python-version: "3.14"` |
| Django | `>=5.2,<6.0` | 5.2 | Web framework, ORM, migrations, management commands, signed tokens, test runner | `backend/requirements.txt` |
| Django REST Framework | `>=3.16,<4.0` | 3.18 | API views, JSON rendering, authentication classes, exception handling, test client | `backend/documents/views.py` |
| lxml | `>=6.0,<7.0` | 6.x | Secure XML parsing and XSD validation | `backend/documents/xml_validation.py` |
| pypdf | `>=6.0,<7.0` | 6.x | PDF outlines (rendition mapping) and text extraction (PDF-only documents) | `pdf_rendition.py`, `pdf_only.py` |
| psycopg 3 | `psycopg[binary]==3.3.6` | 3.3.6 | PostgreSQL driver, used when `POSTGRES_*` or `DATABASE_URL` is set | `backend/config/database.py` |
| SQLite | Bundled with Python | 3.53 | Default database; IMMEDIATE transactions with a busy timeout | `backend/config/database.py` |
| PostgreSQL | Server not pinned | 17 in CI | Optional database; the full backend suite runs on it | `.github/workflows/backend-tests.yml` |
| reportlab | `==4.2.5` (development only) | — | Regenerates one PDF test fixture | `backend/requirements-dev.txt` |

The Team A client (`backend/udl_integration/client.py`) uses the Python standard library (`urllib`, `zipfile`, `hashlib`) and adds no dependency.

## Frontend

| Technology | Declared | In use | Purpose |
|---|---|---|---|
| React, React DOM | `^19.0.0` | 19.3 | UI |
| React Router | `^7.0.0` | 7.18 | Routing |
| TypeScript | `~5.7.2` | 5.7 | Static typing |
| Vite | `^6.0.0` | 6.4 | Development server, `/api` proxy, production build |
| `@vitejs/plugin-react` | `^4.3.4` | 4.7 | React support in Vite |
| pdfjs-dist | `^4.10.38` | 4.10 | PDF rendering in the browser |
| Service worker | Browser API | — | Offline application shell (`frontend/sw/`) |
| IndexedDB, Cache Storage | Browser APIs | — | Saved revisions, PDFs, search index, annotations, saved pages |
| Web App Manifest | Browser API | — | Home Screen installation (`frontend/public/manifest.webmanifest`) |

## Testing

| Technology | Declared | In use | Purpose |
|---|---|---|---|
| Django test runner | With Django | — | Backend suite, on SQLite and PostgreSQL |
| Vitest | `^4.1.11` | 4.1 | Frontend unit tests |
| Testing Library (React, DOM) | `^16.1.0`, `^10.4.2` | 16.3, 10.4 | Component tests |
| jsdom | `^25.0.1` | 25.0 | Browser environment for unit tests |
| Playwright | `^1.64.1` | 1.64 | Browser tests in Chrome |

## Tooling

| Tool | Purpose |
|---|---|
| Git and GitHub | Version control and pull requests |
| GitHub Actions | `backend-tests.yml` (SQLite and PostgreSQL jobs) and `browser-tests.yml` (frontend type check, unit tests and build; both Playwright suites). Triggered by pull requests, pushes to `main` (and `integration/**` for browser tests) and manually |
| npm | Frontend dependencies (`package-lock.json`) |
| pip and venv | Backend dependencies |

No linter or formatter configuration is tracked.
