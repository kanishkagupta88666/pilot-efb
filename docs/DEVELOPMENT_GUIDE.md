# Development guide

How to set up, run, test and contribute to Pilot EFB.

- [Prerequisites](#prerequisites)
- [First-time setup](#first-time-setup)
- [Running the project](#running-the-project)
- [Command reference](#command-reference)
- [Git workflow](#git-workflow)
- [Project rules](#project-rules)
- [Contributing](#contributing)
- [Troubleshooting](#troubleshooting)

## Prerequisites

| Tool | Version | Why |
|---|---|---|
| Python | 3.11 or newer | The backend uses a typing feature added in 3.11 |
| Node.js | 20 or newer | Required by the test runner and router |
| npm | Bundled with Node.js | Installs frontend packages |
| Git | Any recent version | Version control |
| Google Chrome | Any recent version | Browser tests (or Playwright's Chromium with `E2E_CHANNEL=`) |

The project was verified with Python 3.14 and Node.js 22.23 on macOS. The default SQLite setup needs no database server; prototype accounts are created locally with `generate_demo_accounts.py`.

## First-time setup

### 1. Get the code

```sh
git clone https://github.com/kanishkagupta88666/pilot-efb.git
cd pilot-efb
```

The working copy is about 40 MB because it includes the sample XML and PDF manuals.

### 2. Backend (from the repository root)

```sh
python3 -m venv backend/.venv
source backend/.venv/bin/activate        # Windows: backend\.venv\Scripts\activate
python -m pip install -r backend/requirements.txt
python backend/manage.py migrate
for f in sample-data/xml/*.xml; do python backend/manage.py ingest_xml "$f"; done
for f in sample-data/pdf-only/*.pdf; do python backend/manage.py ingest_pdf "$f"; done
(cd backend && EFB_DEMO_PASSWORD='choose-a-local-demo-password' python generate_demo_accounts.py)
```

- `migrate` creates the database file `backend/db.sqlite3`.
- The two loops load the eight synthetic XML revisions and the two PDF-only bulletins. Until they run, the library is empty.
- `generate_demo_accounts.py` creates the prototype accounts P-100, P-200, M-001 and A-001 in `backend/auth_data/demo_accounts.json` (ignored by Git). It refuses to overwrite an existing file; delete it to choose a new password.
- Windows equivalents are in the README.

#### Optional: use PostgreSQL instead of SQLite

Skip this unless you need PostgreSQL. The full backend suite and ingestion run on PostgreSQL, locally and in CI (PostgreSQL 17).

Install and start PostgreSQL (macOS with Homebrew shown), then create a role and a disposable database:

```sh
brew install postgresql@17
brew services start postgresql@17
export PATH="$(brew --prefix postgresql@17)/bin:$PATH"
createuser --createdb --pwprompt pilot_efb
createdb --owner pilot_efb pilot_efb
```

`--createdb` gives the role the `CREATEDB` privilege. The test runner needs it to create and drop its own `test_pilot_efb` database.

Point the backend at it in the same shell, then migrate, ingest and test:

```sh
export POSTGRES_DB=pilot_efb POSTGRES_USER=pilot_efb POSTGRES_HOST=127.0.0.1 POSTGRES_PORT=5432
export POSTGRES_PASSWORD='<the password you chose>'
python backend/manage.py migrate
for f in sample-data/xml/*.xml; do python backend/manage.py ingest_xml "$f"; done
(cd backend && python manage.py test)
```

- `DATABASE_URL=postgresql://pilot_efb:<password>@127.0.0.1:5432/pilot_efb` works in place of the five variables. Do not set both.
- Unset the variables (or open a new shell) to return to SQLite. The two databases hold separate data.
- Django does not read `backend/.env`. `backend/.env.example` lists every setting with placeholders.
- Never commit a password or a `.env` file.

### 3. Frontend (from `frontend/`)

```sh
cd frontend
npm install
```

Use `npm ci` instead of `npm install` when you want exactly the versions in the lockfile and no changes to `package-lock.json`.

## Running the project

Use two terminals.

**Terminal 1, from the repository root, with the virtual environment active:**

```sh
EFB_ANNOTATION_SYNC_ENABLED=1 EFB_DEVICE_AUDIT_ENABLED=1 python backend/manage.py runserver 127.0.0.1:8001
```

**Terminal 2, from `frontend/`:**

```sh
VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npm run dev
```

Open http://127.0.0.1:5173 and sign in with a prototype account. The Vite server on 5173 forwards `/api` to the backend on 8001 (`API_PROXY_TARGET` changes the target). Check the backend directly at `http://127.0.0.1:8001/api/health/`.

Port 8001 keeps the pilot backend clear of Team A's backend, which uses 8000 in local development. To connect to Team A, see [team-a-live-runbook.md](team-a-live-runbook.md).

## Command reference

### Run from the repository root

| Command | Purpose |
|---|---|
| `python backend/manage.py migrate` | Create or update database tables |
| `python backend/manage.py ingest_xml <path>` | Validate and store one XML manual revision |
| `python backend/manage.py ingest_xml <path> --replace` | Re-ingest a revision that is already stored |
| `python backend/manage.py ingest_pdf <path>` | Store one PDF-only document |
| `python backend/manage.py runserver 127.0.0.1:8001` | Start the development API server |
| `(cd backend && python manage.py test)` | Run all 425 backend tests (Django finds no tests when run from the root without `cd`) |
| `(cd backend && python manage.py test documents.test_api)` | Run only the API tests |
| `python backend/manage.py check` | Run Django's configuration checks |
| `python backend/manage.py makemigrations --check --dry-run` | Confirm no migration is missing |
| `python backend/manage.py udl_check`, `udl_sync`, `udl_import` | Team A connection commands; see [team-a-integration.md](team-a-integration.md) |

The `<path>` given to `ingest_xml` is relative to the directory you run the command from.

### Run from `frontend/`

| Command | Purpose |
|---|---|
| `npm install` | Install dependencies |
| `npm run dev` | Start the Vite development server on `127.0.0.1:5173` |
| `npm test` | Run all frontend unit tests once |
| `npm run test:e2e` | Browser regression tests (ports 8100, 5200, 5201) |
| `npx playwright test --config playwright.auth.config.ts` | Signed-in browser tests (ports 8102, 5203, 8199) |
| `npx tsc -b` | Type check without building |
| `npm run build` | Type check, then build into `frontend/dist/` |
| `npm run preview` | Serve the production build locally |

`npm run dev` and `npm run preview` both forward `/api` to the backend. The service worker runs only in a built app (`npm run build` then `npm run preview`). For the browser tests, set `E2E_PYTHON` to the backend's virtual-environment interpreter if `python3` is not it.

## Git workflow

The rules are in [PROJECT_RULES.md](PROJECT_RULES.md).

- **One branch per phase.** Name branches by purpose, following the existing pattern: `feature/...`, `docs/...`, `chore/...`.
- **Test, commit, then open a pull request** for each phase.
- **Never push to `main`.** All eleven changes so far reached `main` through merged pull requests.

A typical cycle:

```sh
git fetch origin
git switch -c feature/my-change origin/main
# make changes, run the relevant tests
git add <files>
git commit -m "Describe the change"
git push -u origin feature/my-change
# open a pull request on GitHub
```

### Ownership

| Area | Owner | Rule |
|---|---|---|
| `backend/` | Backend Development | Backend work only |
| `frontend/` | Frontend Development | Frontend work only |
| `contracts/` | Shared | Changes need the project owner's approval |
| Anything marked `PROVISIONAL` | — | Temporary and expected to change |

Backend Development and Frontend Development are two parallel streams of work.

## Project rules

These are the hard rules from [PROJECT_RULES.md](PROJECT_RULES.md).

- **Synthetic data only.** Never add real operational documents.
- **Never generate or change node IDs** such as `fm100-t1193`. The ID is the permanent identity; the number is for display.
- **React never parses XML.** The backend validates, parses and serves JSON.
- **Search is non-generative.**
- **The UI uses sentence case and minimal taps.**
- **Never invent XML element types.** Check `sample-data/` first.
- **Anchor links, annotations and bookmarks to `id`**, never to `number` or page.

## Contributing

A suggested path for a new developer:

1. Read the root `README.md`, then `docs/PROJECT_STATUS.md` to see what is and is not built.
2. Read `sample-data/README.md` and `docs/xml-inspection.md` to understand the data.
3. Read `contracts/provisional-contract.md` for the JSON shapes, remembering that it is provisional and partly out of date (see `docs/PROJECT_STATUS.md`).
4. Set up the project and confirm both test suites pass before changing anything.
5. Work in the area you own, on a new branch.

Conventions visible in the existing code:

- **Backend:** type hints throughout; pipeline functions return result objects with structured issues instead of raising; anything that touches several tables runs inside one transaction; every new behaviour has a test.
- **Frontend:** function components with typed props; data access goes through `src/data/mockData.ts`; elements carry the permanent ID as their HTML `id`; tests query by accessible role and label.
- **Both:** arrays stay in XML source order and are never sorted by ID or number.

Before opening a pull request:

- Backend changes: `python backend/manage.py test documents` passes.
- Frontend changes: `npm test` and `npm run build` pass.
- Model changes include a migration created with `python backend/manage.py makemigrations`.
- `contracts/` is unchanged unless approval was given.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `ImportError: cannot import name 'NotRequired' from 'typing'` | Python older than 3.11 | Recreate the virtual environment with Python 3.11 or newer |
| `ModuleNotFoundError: No module named 'django'` | Virtual environment not active | Activate it, then reinstall requirements if needed |
| `no such table: documents_document` | Migrations not applied | Run `python backend/manage.py migrate` |
| `ImproperlyConfigured: ... is set but POSTGRES_DB is not` | Some PostgreSQL variables are exported without `POSTGRES_DB` | Set `POSTGRES_DB`, or unset them all to use SQLite |
| `connection to server ... failed` | PostgreSQL variables are set but no server is running | Start PostgreSQL, or unset the variables to use SQLite |
| `permission denied to create database` when running tests on PostgreSQL | The role lacks `CREATEDB` | `ALTER ROLE pilot_efb CREATEDB;` as a superuser |
| `/api/documents/` returns `{"documents": []}` | Nothing ingested yet | Run `ingest_xml` |
| `/api/documents/` returns 401 | Not signed in; reading needs sign-in | Sign in through the app, or send `Authorization: Token <token>` from `POST /api/auth/login/` |
| Sign-in fails for every account | No accounts file | Run `generate_demo_accounts.py` |
| `CommandError: Document FM-S100 revision 2 already exists.` | That revision is already stored | Add `--replace` |
| `Unable to read XML file` | Path is relative to a different directory | Run from the repository root or give a correct path |
| The frontend shows one sample document and no sign-in | Started without `VITE_DATA_SOURCE=api VITE_AUTH_MODE=api` | Restart `npm run dev` with both variables |
| A MEL-S100 topic shows a paragraph but no MEL item | `melItem` blocks are skipped at ingestion | Expected; a known limitation |
| An API URL without a trailing slash returns a redirect | Django appends the slash | Use the trailing slash, or follow redirects (`curl -L`) |
| A browser request to an unknown `/api/` path shows JSON, not an HTML page | Intended behaviour of the API error middleware | None needed |
| Port 8001 or 5173 is in use | Another process holds it | Stop it; the Vite server fails rather than move to another port |
| `npm test` or `npm run build` fails immediately on a fresh clone | Dependencies not installed | Run `npm install` in `frontend/` |

To start over with an empty SQLite database, stop the server, delete `backend/db.sqlite3`, and run `migrate` again. This removes all ingested data. On PostgreSQL, run `dropdb pilot_efb`, `createdb --owner pilot_efb pilot_efb` and `migrate`.
