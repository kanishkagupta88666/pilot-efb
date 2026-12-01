# Pilot EFB: complete local setup guide (Team A + Team B on one laptop)

For Team B members. Follow it to run the whole integrated system on your own laptop: Team A's United Document Library (the admin portal) and Team B's Pilot EFB (the pilot app), connected the same way as in the 2 December demonstration.

All data and accounts are synthetic. Nothing here is for operational use.

**How to read the labels**

- **[Verified]**: run and checked on 30 November 2026 on macOS, from fresh GitHub clones in an isolated folder with its own database and ports.
- **[Verified live 30 Nov]**: checked during the live Team A acceptance run (`docs/team-a-live-runbook.md`). It wasn't re-run today.
- **[Assumption]**: not tested on a fresh laptop. Check it on yours.

Companion documents:

- [PILOT-EFB-QUICK-START.md](PILOT-EFB-QUICK-START.md): the short command sequence. **Already running Team B? Use its Path 1**, which adds only Team A.
- [PILOT-EFB-TROUBLESHOOTING-GUIDE.md](PILOT-EFB-TROUBLESHOOTING-GUIDE.md): symptoms, causes and fixes.
- [demo-control/README.md](demo-control/README.md): the demonstration controller.

---

## 0. Why Forms says "Forms are not available on this server"

### The exact condition [Verified]

The pilot app shows that sentence **only** when Team B's back end answers the forms request with **HTTP 403 and error code `FEATURE_DISABLED`**. The back end does that when `UDL_INTEGRATION_ENABLED` is not switched on in the environment of the running back-end process. It checks this before sign-in, so even an anonymous request gets the 403.

| Layer | File (on `main`) | What it does |
|---|---|---|
| Page | `frontend/src/components/FormsPage.tsx`, `errorText()` | `kind: "disabled"` → "Forms are not available on this server." |
| API client | `frontend/src/api/forms.ts`, `call()` | 403 with `error.code === "FEATURE_DISABLED"` → `kind: "disabled"` |
| Team B endpoint | `GET /api/integration/forms/`, `backend/udl_integration/views.py` (`SignedInIntegrationAccess`) | Raises 403 `FEATURE_DISABLED` when `settings.UDL_INTEGRATION_ENABLED` is false |
| Setting | `backend/config/settings.py` | `UDL_INTEGRATION_ENABLED = _flag("UDL_INTEGRATION_ENABLED")`. Only `1`, `true`, `yes` or `on` count as on |
| Team A dependency | `GET {UDL_BASE_URL}/api/public/forms/` and `POST …/api/public/forms/<id>/submissions/` with `Authorization: Bearer <consumer token>` | Team B's server calls this server to server. The browser never talks to Team A |

### What each misconfiguration looks like [Verified]

Each row was reproduced against a fresh clone of `main`.

| Team B back-end condition | HTTP from `/api/integration/forms/` | Message the pilot sees |
|---|---|---|
| `UDL_INTEGRATION_ENABLED` unset, empty, or a value other than `1/true/yes/on` | 403 `FEATURE_DISABLED` | **Forms are not available on this server.** |
| Enabled, but `UDL_BASE_URL` or `UDL_EFB_TOKEN` missing, or the URL lacks `http://` | 503 `portal_not_configured` | The admin portal connection is not configured on this server. |
| Enabled, but Team A isn't running or can't be reached | 503 `portal_unavailable` | The admin portal could not be reached; try again later. |
| Enabled, but Team A's branch has no forms API (for example `feature/follow-ups`) | 503 `portal_unavailable` | Same as above |
| Enabled, but the token is wrong or deactivated | 502 `portal_refused` | The admin portal refused this app's credentials. |
| Everything correct, but no forms seeded in Team A | 200 `{"forms": []}` | No forms are open. |
| Everything correct, signed in as **P-100 or P-200** before Team A has released FOM and WOM to the app | 200 `{"forms": []}` | No forms are open. (A-001 and M-001 already see both forms) |
| Everything correct, after release and one polling cycle | 200, two forms | "Manual feedback", "Station irregularity report" |

### Most likely cause

The README's standard install (section "Installation and local development", step 2) starts the back end **without** any `UDL_*` variables. That is the documented "standalone operation", and the README itself says forms then report "not available". A second common trap: putting the variables in `backend/.env`. **Team B's Django doesn't load `.env` files**; they must be exported in the shell that starts the server.

A 10-second check, which needs no sign-in:

```sh
curl -s http://127.0.0.1:8001/api/integration/forms/
# {"error":{"code":"FEATURE_DISABLED",...}}  -> the back end was started without UDL_INTEGRATION_ENABLED=1
```

### Does `main` contain all the forms integration code? [Verified]

Yes. `origin/main` is `65eab9b93975a465f7d66d4667d67a62ee9ab958` (PR #26).

- **Code:** it contains the forms proxy (`backend/udl_integration/forms.py`, `views.py`, `urls.py`), the page and routes (`FormsPage.tsx`, `/forms`, `/forms/:formId`), and both live-integration fixes (`58c5a00` Team A XSD, `e08cc8a` manifest effective date).
- **Same code as the demo:** `7842413` → `65eab9b` changes documentation only, so `main` runs the same code as the demonstration.
- **Tests:** a fresh clone passes `manage.py test udl_integration` (132 tests, OK).
- **Live forms flow:** a fresh clone connected to a fresh Team A at `23e6090` listed both forms. It submitted "Manual feedback" as P-100 (201), and Team A stored it with `submitter_name = P-100` and `via = Team B pilot app`.

**Nothing in Team B's code needs to change.** The problem is configuration, plus Team A not running locally.

### One more thing to rule out: a stale clone

GitHub history for `pilot-efb` was rewritten on 29 November. A clone made before that will not fast-forward cleanly. Check:

```sh
git -C <your clone> fetch origin && git -C <your clone> status -sb   # must say "## main...origin/main" with no "ahead"/"behind"/"diverged"
git -C <your clone> rev-parse HEAD                                   # must be 65eab9b93975a465f7d66d4667d67a62ee9ab958
```

If it says diverged, make a fresh clone (section 3) instead of pulling.

---

## 1. What you'll end up with

```
<workspace>/                          e.g. ~/pilot-efb-demo, or the folder that already holds your Team B clone
├── pilot-efb/                        Team B repository (main); any folder name works
│   └── docs/integrated-setup/demo-control/demo.sh   the demonstration controller
├── team-a-pilot-dms/                 Team A repository, pinned to 23e6090
└── team-a-local/
    ├── pgdata/                       Team A PostgreSQL 17 data (outside both repositories)
    ├── secrets/team-b-efb.token      the consumer token (mode 600, never committed or shared)
    └── demo-control/                 the controller's logs, PIDs and baseline (created by demo.sh)
```

| Process | Address | From |
|---|---|---|
| Team A PostgreSQL 17 | 127.0.0.1:5433 | `team-a-local/pgdata` |
| Team A back end (Django) | http://127.0.0.1:8000 | `team-a-pilot-dms/backend` |
| Team A admin portal (Vite) | http://127.0.0.1:5174 | `team-a-pilot-dms/frontend` |
| Team B back end (Django) | http://127.0.0.1:8001 | `pilot-efb/backend` |
| Team B polling (`udl_sync --loop`) | none (polls every 30 s) | `pilot-efb/backend` |
| Team B pilot app (built, `vite preview`) | http://127.0.0.1:5173 | `pilot-efb/frontend` |

Ports are fixed on purpose. Team A's Vite defaults to 5173, and Django's `runserver` defaults to 8000, so both teams would collide on defaults. Always pass the ports shown.

---

## 2. Required software

| Tool | Version | Status |
|---|---|---|
| macOS (Apple Silicon or Intel) | any current | [Verified] on macOS (Darwin 25). `demo.sh` is macOS-only |
| Git | any recent | [Verified] |
| Python | 3.14 (3.11 or newer works for both: Team B CI uses 3.14, Team A CI 3.12) | [Verified] 3.14.0 and 3.14.6 |
| Node.js + npm | Node 22 (npm 10) | [Verified] Node 22.23.3, npm 10.9.9 |
| PostgreSQL | 17 (binaries only, no background service) | [Verified] 17.12 (Homebrew) |
| Google Chrome | current | needed for the offline checks (DevTools) |

Install with Homebrew. The formula names are an [Assumption] on a fresh machine; if `python@3.14` isn't available, use the python.org installer.

```sh
xcode-select --install                      # Command Line Tools (git, compilers); skip if already installed
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"   # skip if brew exists
brew install git python@3.14 node@22 postgresql@17
echo 'export PATH="$(brew --prefix node@22)/bin:$PATH"' >> ~/.zprofile && source ~/.zprofile   # node@22 is keg-only
python3.14 --version && node --version && "$(brew --prefix postgresql@17)/bin/postgres" --version
```

Don't run `brew services start postgresql@17`. This guide runs PostgreSQL by hand on port 5433, so it never collides with another PostgreSQL on 5432.

---

## 3. Get the code

### Repositories and verified commits

| Repository | URL | Use | Visibility |
|---|---|---|---|
| Team B, Pilot EFB | https://github.com/kanishkagupta88666/pilot-efb.git | `main` at **`65eab9b93975a465f7d66d4667d67a62ee9ab958`** | **Public** [Verified] |
| Team A, United Document Library | https://github.com/manojkmohan5/Pilot-DMS.git | commit **`23e6090df07437d0ac878bf98a684ccc9afba016`** (branch `add/fixes`) | **Private**. Every Team B member has read access; cloning needs a GitHub sign-in on your Mac |

> **Sign in to GitHub before cloning Team A** (`gh auth login`, or a personal access token used as the password). "Repository not found" means your Mac isn't signed in to the GitHub account that has access.
>
> **Already have Team B?** Don't clone it again: update it (`git switch main && git pull --ff-only`), make sure `git status` shows no modified files, and clone Team A **next to** it. The [quick start's Path 1](PILOT-EFB-QUICK-START.md#path-1-you-already-run-team-b-locally-about-10-minutes) has the exact commands, including how to keep your standalone database.

About the Team A version:

- **Pinned commit:** `23e6090` is the exact commit that passed all 14 live acceptance tests [Verified live 30 Nov].
- **Newer branch heads:** `add/fixes` has since moved to `cdfde4b`, and Team A's `main` is at `2e1d481`. Both contain `23e6090`, and both differ from it **only by a logo change in the admin portal front end** [Verified by `git diff`]. They work the same, but `demo.sh` checks for exactly `23e6090`, so pin it.
- **Branch to avoid:** **don't use `feature/follow-ups`**. It lacks forms, the `download` field and the compliance XSD.

```sh
mkdir -p ~/pilot-efb-demo && cd ~/pilot-efb-demo
git clone https://github.com/kanishkagupta88666/pilot-efb.git pilot-efb
git -C pilot-efb rev-parse HEAD             # expect 65eab9b93975a465f7d66d4667d67a62ee9ab958 (or later, if main has moved)

git clone -b add/fixes https://github.com/manojkmohan5/Pilot-DMS.git team-a-pilot-dms
git -C team-a-pilot-dms checkout --detach 23e6090df07437d0ac878bf98a684ccc9afba016
git -C team-a-pilot-dms rev-parse --short=7 HEAD # expect 23e6090

mkdir -p team-a-local/secrets && chmod 700 team-a-local team-a-local/secrets
```

---

## 4. Team A: database, back end, admin portal

Use a **new Terminal window** for Team A, and don't export any `POSTGRES_*`, `DATABASE_URL` or `UDL_*` variables in it. Team A reads `backend/.env`, but a variable already exported in the shell **overrides** that file (python-dotenv doesn't override). Team B also reads `POSTGRES_*`, so a shared shell can point one team at the other's database.

### 4.1 PostgreSQL 17 on port 5433 (one time) [Verified]

Choose a database password made of **letters and digits only**, because it's later written into `.env` with `sed`.

```sh
cd ~/pilot-efb-demo
PG="$(brew --prefix postgresql@17)/bin"
printf 'New Team A database password (letters and digits): '; read -rs DBPW; echo
PW=$(mktemp) && chmod 600 "$PW" && printf '%s' "$DBPW" > "$PW"
LC_ALL=en_US.UTF-8 "$PG/initdb" -D team-a-local/pgdata -U udl --pwfile="$PW" -A scram-sha-256 -E UTF8 && rm -f "$PW"
LC_ALL=en_US.UTF-8 "$PG/pg_ctl" -D team-a-local/pgdata -o "-p 5433 -c listen_addresses=127.0.0.1" -l team-a-local/postgres.log -w start
"$PG/pg_isready" -h 127.0.0.1 -p 5433          # "accepting connections"
PGPASSWORD="$DBPW" "$PG/createdb" -h 127.0.0.1 -p 5433 -U udl udl
```

Keep this Terminal open for 4.2, since it still holds `$DBPW`.

Team A's README offers `docker compose up -d` (PostgreSQL on 5432) as an alternative. It wasn't tested here, and `demo.sh` doesn't manage it. If you use it, set `POSTGRES_PORT=5432` and `POSTGRES_PASSWORD=udl` below, and use the manual startup in section 8.

### 4.2 Team A configuration (one time) [Verified]

```sh
cd ~/pilot-efb-demo/team-a-pilot-dms/backend
cp .env.example .env && chmod 600 .env
printf 'Choose the Team A sample-account password: '; read -rs SAMPLEPW; echo
printf 'Choose a Team A invitation code (any word): '; read -rs INVITE; echo
sed -i '' \
  -e "s/^POSTGRES_PASSWORD=.*/POSTGRES_PASSWORD=$DBPW/" \
  -e "s/^POSTGRES_HOST=.*/POSTGRES_HOST=127.0.0.1/" \
  -e "s/^POSTGRES_PORT=.*/POSTGRES_PORT=5433/" \
  -e "s/^UDL_SAMPLE_PASSWORD=.*/UDL_SAMPLE_PASSWORD=$SAMPLEPW/" \
  -e "s/^UDL_DEMO_INVITE_CODE=.*/UDL_DEMO_INVITE_CODE=$INVITE/" .env
unset DBPW SAMPLEPW INVITE
grep -E '^(POSTGRES_(DB|USER|HOST|PORT)|DJANGO_DEBUG)=' .env   # udl, udl, 127.0.0.1, 5433, 1
```

Use letters and digits only for both values; `sed` breaks on `/`, `&` and `$`. Write the sample-account password and invitation code down somewhere private, such as a password manager. Never put them in Slack or a repository.

### 4.3 Team A back end: install and demonstration data (one time) [Verified]

```sh
cd ~/pilot-efb-demo/team-a-pilot-dms/backend
python3.14 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python manage.py migrate
.venv/bin/python manage.py load_samples        # ~10 s: the client's sample set, released, plus the five sample accounts
.venv/bin/python manage.py seed_sample_forms   # "Manual feedback" (FOM) -> alex.rivera; "Station irregularity report" (WOM) -> dana.brooks, priya.nair
```

Expected output ends with `Sample set loaded…` and two lines `…: created, sent to …`. Both commands are safe to run again: forms with the same title are skipped.

### 4.4 Team A front end: install (one time) [Verified live 30 Nov]

```sh
cd ~/pilot-efb-demo/team-a-pilot-dms/frontend
npm ci
```

### 4.5 Start Team A (each time)

```sh
# Terminal A1, back end
cd ~/pilot-efb-demo/team-a-pilot-dms/backend
.venv/bin/python manage.py runserver 127.0.0.1:8000 --noreload

# Terminal A2, admin portal (the port flags are required: Team B owns 5173)
cd ~/pilot-efb-demo/team-a-pilot-dms/frontend
npx vite --host 127.0.0.1 --port 5174 --strictPort
```

Check: `curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8000/api/schema/` prints `200`.

### 4.6 Team A demonstration accounts

All share the `UDL_SAMPLE_PASSWORD` you chose. Sign in at http://127.0.0.1:5174. The sign-in page lists the accounts only after you enter your invitation code once; you can also type a user name directly.

| Account | Role | Used for |
|---|---|---|
| `priya.nair` | Administrator | Distribution: creating the consumer, releasing packages, pickup. Recipient of form 2 |
| `alex.rivera` | Document owner (FOM, FM) | Uploads, submits. **Receives form 1, "Manual feedback"** |
| `dana.brooks` | Document owner (WOM) | Uploads and submits WOM revisions. Recipient of form 2 |
| `jordan.chen` | Reviewer | Approves (must be neither the uploader nor the submitter) |
| `sam.okafor` | Approver | Publishes with an effective date |

---

## 5. The integration token (one time per laptop)

Every teammate issues **their own** token from **their own** local Team A. Never reuse someone else's token, and never send a token through Slack, email, a screenshot or a commit.

### Option A: command line, straight into a protected file [Verified]

The token is never shown on screen:

```sh
cd ~/pilot-efb-demo/team-a-pilot-dms/backend
( umask 077; .venv/bin/python manage.py create_token --name "Team B pilot app" --kind efb \
    | sed -n 3p > ../../team-a-local/secrets/team-b-efb.token )
stat -f '%Lp %z bytes' ../../team-a-local/secrets/team-b-efb.token   # expect: 600 and about 44 bytes (one line)
```

`create_token` prints four lines; line 3 is the token. If the file is empty or longer than one line, delete it, deactivate that consumer on Team A's Distribution page, and run the command again.

### Option B: Team A's admin portal (Team A's documented path) [Verified live 30 Nov]

1. Sign in at http://127.0.0.1:5174 as `priya.nair` and open **Distribution**.
2. Add a consumer named `Team B pilot app`.
3. The token is shown **once**. Save it without echoing:

   ```sh
   cd ~/pilot-efb-demo
   ( umask 077; printf 'Paste token: '; read -rs T; echo; printf '%s' "$T" > team-a-local/secrets/team-b-efb.token; unset T )
   ```

### Release the manuals to the consumer (one time, required)

A new consumer has **nothing** released to it. Until you release revisions, Team B receives no manuals. Pilots also see "No forms are open", because the forms are tied to FOM and WOM.

- **UI path** [Verified live 30 Nov]:
  1. As `priya.nair`, open **Distribution**.
  2. In the `Team B pilot app` row, choose **Release packages**.
  3. Select all released revisions and confirm.
- **Command-line equivalent** [Verified]. This uses Team A's own `release.models.release_to`, recorded as `priya.nair`, and changes no Team A code:

  ```sh
  cd ~/pilot-efb-demo/team-a-pilot-dms/backend
  .venv/bin/python manage.py shell <<'EOF'
  from django.db import transaction
  from core.models import ApiToken, Revision, User
  from release.models import release_to
  admin = User.objects.get(username="priya.nair")
  consumer = ApiToken.objects.get(kind="efb", name="Team B pilot app", is_active=True)
  revs = list(Revision.objects.filter(status=Revision.Status.RELEASED).order_by("document__doc_id", "number"))
  with transaction.atomic():
      ApiToken.objects.select_for_update().get(pk=consumer.pk)
      print("released", release_to(consumer, revs, admin), "of", len(revs))
  EOF
  ```

  Expected: `released 10 of 10`.

Optional, to show a pilot-initiated download: as `priya.nair`, open **Library → MEL-S100 → Organize** and set the pilot download policy to **user**, before releasing.

---

## 6. Team B: back end and pilot app

### 6.1 Back end install (one time) [Verified]

```sh
cd ~/pilot-efb-demo/pilot-efb/backend
python3.14 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python manage.py migrate           # creates backend/db.sqlite3 (SQLite; recommended for Team B)
```

**Integrated mode: don't run `ingest_xml` or `ingest_pdf`.** Start with an empty database, so every manual arrives from Team A through the polling process; this is how the demonstration runs. The ingest commands in the README are for **standalone** mode (no Team A).

PostgreSQL for Team B is optional and not needed here. If you want it, see `docs/DEVELOPMENT_GUIDE.md`, and use a **separate** database from Team A's.

### 6.2 Pilot EFB demonstration accounts (one time) [Verified]

```sh
cd ~/pilot-efb-demo/pilot-efb/backend
printf 'Choose the Pilot EFB demo password: '; read -rs EFB_DEMO_PASSWORD; echo; export EFB_DEMO_PASSWORD
.venv/bin/python generate_demo_accounts.py   # "Created 4 demo accounts in …/backend/auth_data/demo_accounts.json" (mode 600, Git-ignored)
unset EFB_DEMO_PASSWORD
```

| Account | Role | Fleet → manuals |
|---|---|---|
| `P-100` | Pilot | fleet_1 → SAMPLE-100 and ALL (FM-S100, MEL-S100, FOM, WOM, bulletins) |
| `P-200` | Pilot | fleet_2 → SAMPLE-200 and ALL (FM-S200, FOM, WOM, bulletins) |
| `M-001` | Management | all fleets |
| `A-001` | Administrator | all fleets, plus superseded history |

The script refuses to overwrite an existing file. To change the password, delete `backend/auth_data/demo_accounts.json` (your own local file) and run it again.

### 6.3 Pilot app install and build (one time, and after any code change) [Verified]

```sh
cd ~/pilot-efb-demo/pilot-efb/frontend
npm ci
VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npx vite build      # writes dist/, including sw.js (the offline service worker)
```

`VITE_AUTH_MODE` and `VITE_DATA_SOURCE` are read at **build time**. A build without them shows mock content and a mock sign-in.

### 6.4 Environment variables for Team B

Team B reads **only the process environment**; it doesn't load `backend/.env`. Set these in every Team B terminal before starting anything:

```sh
cd ~/pilot-efb-demo/pilot-efb/backend
source .venv/bin/activate
export UDL_INTEGRATION_ENABLED=1                      # forms, packages, release alerts. Without it: "Forms are not available on this server."
export UDL_BASE_URL=http://127.0.0.1:8000             # Team A back end; http:// required, no trailing slash
export UDL_POLL_INTERVAL=30                           # seconds between polling cycles (minimum 30)
export EFB_ANNOTATION_SYNC_ENABLED=1 EFB_DEVICE_AUDIT_ENABLED=1
export UDL_EFB_TOKEN="$(cat ../../team-a-local/secrets/team-b-efb.token)"   # never echo it
```

| Variable | Value here | Purpose |
|---|---|---|
| `UDL_INTEGRATION_ENABLED` | `1` | Turns on every Team A feature (forms, packages, events, downloads) |
| `UDL_BASE_URL` | `http://127.0.0.1:8000` | Team A's back end (not the 5174 portal) |
| `UDL_EFB_TOKEN` | from the token file | Consumer token, sent as `Authorization: Bearer` to Team A only. Never sent to the browser |
| `UDL_POLL_INTERVAL` | `30` | Polling period |
| `EFB_ANNOTATION_SYNC_ENABLED`, `EFB_DEVICE_AUDIT_ENABLED` | `1` | Annotation sync across devices, device audit |
| `API_PROXY_TARGET` (front end) | leave unset (default `http://127.0.0.1:8001`) | Where `vite preview` forwards `/api` |
| `VITE_API_BASE_URL` (front end) | **leave empty** | Setting it makes the browser call another origin; Team B has no CORS headers |

### 6.5 Start Team B (each time)

Run 6.4 in each of the first two terminals:

```sh
# Terminal B1, back end on 8001
python manage.py runserver 127.0.0.1:8001 --noreload

# Terminal B2, check the connection once, then poll
python manage.py udl_check          # "Consumer: Team B pilot app", "Packages released to this app: 10"
python -u manage.py udl_sync --loop # one JSON line per cycle; the first shows "installed": [...10 ids], "errors": []

# Terminal B3, the built pilot app on 5173 (no Team B env needed)
cd ~/pilot-efb-demo/pilot-efb/frontend
npx vite preview --host 127.0.0.1 --port 5173 --strictPort
```

[Verified] The first `udl_sync` cycle from a fresh database: `offered 10, installed 10, acknowledged 10, errors []`, in 3 seconds.

### 6.6 Smoke test [Verified]

```sh
curl -s -o /dev/null -w 'team A %{http_code}\n' http://127.0.0.1:8000/api/schema/
curl -s -o /dev/null -w 'team B %{http_code}\n' http://127.0.0.1:8001/api/health/
curl -s -o /dev/null -w 'app    %{http_code}\n' http://127.0.0.1:5173/
curl -s -o /dev/null -w 'sw.js  %{http_code}\n' http://127.0.0.1:5173/sw.js
curl -s -w ' %{http_code}\n' http://127.0.0.1:5173/api/integration/forms/   # 401 = integration ON (needs sign-in). 403 FEATURE_DISABLED = OFF
```

Then open **http://127.0.0.1:5173**, sign in as P-100 and open **Forms**. You should see "Manual feedback" and "Station irregularity report".

---

## 7. The demo controller (`docs/integrated-setup/demo-control/demo.sh`)

The controller is part of this repository: [demo-control/](demo-control/). Full reference: [demo-control/README.md](demo-control/README.md).

### 7.1 What it needs

| Item | Detail |
|---|---|
| Location | Run it from your Team B clone: `docs/integrated-setup/demo-control/demo.sh`. It finds Team B automatically (the repository it's in) and looks for `team-a-pilot-dms/` and `team-a-local/` **next to** your clone. Use `DEMO_*` variables when your layout differs (see its README). `./demo.sh paths` shows what it found |
| Machine-specific paths | None. `PG_BIN` comes from `brew --prefix postgresql@17`, so Apple Silicon and Intel both work |
| Version pins | Team A HEAD must be **exactly** `23e6090`. Team B HEAD must contain `e08cc8a` and `58c5a00` (any current `main`) and have no modified tracked files |
| Prerequisites it checks | The Team A venv, `backend/.env` and `team-a-local/pgdata`. The token file (non-empty, mode 600). The Team B venv at `backend/.venv`, plus `backend/db.sqlite3`, `backend/auth_data/demo_accounts.json` and `frontend/dist/` |
| What it does not do | One-time setup: no `initdb`, `migrate`, `load_samples`, `seed_sample_forms`, token creation or release. Do sections 4–6.3 first |
| Where it writes | `team-a-local/demo-control/` (logs, PIDs, baseline), outside both repositories. Never inside the repository |
| Credentials | None inside. It reads your token file and passes it only to the Team B back end and polling process |
| Operating system | macOS only: it uses `stat -f`, `lsof`, `pgrep` and Perl `POSIX::setsid` |

### 7.2 Run it [Verified from the repository location]

Stop anything you started by hand first: press Ctrl-C in each terminal, then run `"$(brew --prefix postgresql@17)/bin/pg_ctl" -D <workspace>/team-a-local/pgdata -m fast stop`. Or use `./demo.sh adopt`.

```sh
cd ~/pilot-efb-demo/pilot-efb/docs/integrated-setup/demo-control   # adjust to your clone
./demo.sh paths              # what it resolved (read-only)
./demo.sh build              # only the first time and after a code change (port 5173 must be free)
./demo.sh start              # checks versions and prerequisites, starts postgres → Team A → Team B, waits for a first polling cycle
./demo.sh status             # PID and health of every service, plus /sw.js
./demo.sh baseline-capture   # one time, after the first successful start: your own Team B baseline
./demo.sh verify             # Team B: "PRESERVED: …". Team A: known limitation, see 7.3
./demo.sh stop               # stops everything including PostgreSQL (data kept); --keep-db leaves PostgreSQL running
```

Other commands:

- `./demo.sh logs teamb-polling` follows a log.
- `./demo.sh restart teamb-backend` restarts one service.
- `./demo.sh adopt` takes over services you started by hand.

Safety, by design: `demo.sh` never runs `migrate`, `load_samples`, a seed or an ingest command. It only signals processes it started and that still match, and it never touches a port held by something else.

### 7.3 Known limitation: Team A baseline verification

`./demo.sh verify` checks **Team B's** data against the baseline you captured, and that works on every laptop.

The **Team A** half needs a verify script and a Team A baseline that exist only on the original demonstration laptop. There is no tool to capture a Team A baseline. On your laptop it prints:

```
[warn] Team A baseline check not available on this machine (known limitation, see README.md); Team B result above stands
```

That's expected. To check Team A, open the admin portal as `priya.nair`; **Distribution** shows the revisions delivered to *Team B pilot app* (checklist item 15).

## 8. Manual startup (fallback; works without demo.sh)

Six terminals, in this order:

| # | Directory | Command |
|---|---|---|
| 0 | `~/pilot-efb-demo` | `LC_ALL=en_US.UTF-8 "$(brew --prefix postgresql@17)/bin/pg_ctl" -D team-a-local/pgdata -o "-p 5433 -c listen_addresses=127.0.0.1" -l team-a-local/postgres.log -w start` (then the terminal is free) |
| A1 | `team-a-pilot-dms/backend` | `.venv/bin/python manage.py runserver 127.0.0.1:8000 --noreload` |
| A2 | `team-a-pilot-dms/frontend` | `npx vite --host 127.0.0.1 --port 5174 --strictPort` |
| B1 | `pilot-efb/backend` | section 6.4 env, then `python manage.py runserver 127.0.0.1:8001 --noreload` |
| B2 | `pilot-efb/backend` | section 6.4 env, then `python manage.py udl_check && python -u manage.py udl_sync --loop` |
| B3 | `pilot-efb/frontend` | `npx vite preview --host 127.0.0.1 --port 5173 --strictPort` |

To stop:

1. Press Ctrl-C in B3, B2, B1, A2 and A1.
2. Run `unset UDL_EFB_TOKEN` in B1 and B2.
3. Stop PostgreSQL: `LC_ALL=en_US.UTF-8 "$(brew --prefix postgresql@17)/bin/pg_ctl" -D ~/pilot-efb-demo/team-a-local/pgdata -m fast stop`.
4. Check the ports are free: `lsof -nP -iTCP -sTCP:LISTEN | grep -E ':(5433|8000|5174|8001|5173) '` prints nothing.

---

## 9. Integrated workflow verification checklist

Status: **[V]** verified today from fresh clones; **[L]** verified live on 30 Nov (`docs/team-a-live-runbook.md` §5); **[—]** not re-verified today, so check it on your laptop.

| # | Check | How | Expected | Status |
|---|---|---|---|---|
| 1 | Pilot authentication | Sign in at :5173 as P-100 with your EFB password | Library greets P-100 | [V] API login |
| 2 | Fleet-based access | Compare P-100 and P-200 libraries | P-100: FM-S100, MEL-S100, FOM, WOM, BUL-26-01/02 (no FM-S200). P-200: FM-S200, not FM-S100 or MEL-S100 | [V] P-100 via API; [L] |
| 3 | XML reader | Open FM-S100 → Interactive view; follow `/open?doc=FM-S100&node=fm100-t1193` | Topic 01.10.1 "New Sample Topic: Engine Anti-Ice" (from 1 Dec rev 3 is current; for rev 2 links use A-001) | [L] |
| 4 | PDF reader | Print view (PDF) of FM-S100; open BUL-26-01 | Opens at the topic's page; zoom, find, page navigation | [L] |
| 5 | Search | Search "anti-ice" | Results open at the paragraph | [L] |
| 6 | Annotations | Highlight and note a block; reload | Persist; appear on another sign-in of the same account | [L] |
| 7 | Offline | After sign-in **reload once** (or Check for updates), wait for "N revisions saved", then DevTools → Network → Offline and reload | App starts, saved manuals and PDFs open, search works, notes accepted and synced on reconnect | [L] (known: auto-save starts only after a page load following sign-in) |
| 8 | Forms listing | Forms as P-100 | "Manual feedback", "Station irregularity report" | [V] |
| 9 | Form submission | Send "Manual feedback" | Confirmation with submission number and "P-100" | [V] 201 |
| 10 | Team A receives forms | Admin portal as `alex.rivera` → Forms inbox | Submission from P-100 via Team B pilot app | [V] in Team A's database (`submitter_name=P-100`, `via=Team B pilot app`); inbox UI [L] |
| 11 | Team A publishes a revision | `dana.brooks` uploads `data/team-test/WOM_Rev8_team-test.xml` and submits → `jordan.chen` approves → `sam.okafor` publishes (effective 15 DEC 2026) → `priya.nair` releases to Team B pilot app | Revision is "scheduled" in Team A | [L] |
| 12 | Team B notified | Watch B2 log and the library's **New releases** | Within ~35 s: `new_events` contains `<id>:scheduled`, then `installed` and `acknowledged` | [L] (16.7 s live) |
| 13 | Package download and install | Release a user-download package (MEL-S100 policy = user) → P-100 presses **Download** | Stays in `waiting_for_pilot` until pressed, then `installed`, `acknowledged: true`; P-200 can't | [L] |
| 14 | Annotation carry-forward | As A-001 note `fm100-p00158` on FM-S100 15 JUL 2026, open 01 DEC 2026 | Listed under "Removed in Revision 3" with original text; unchanged, changed and moved notes follow their node | [L] |
| 15 | Delivery acknowledgment in Team A | Admin portal as `priya.nair` → Distribution | Released revisions show "delivered" to Team B pilot app | [V] 10 deliveries in Team A's database after the first cycle; UI [L] |

---

## 10. Verified versus assumed: summary

**Verified on 30 November 2026**, on fresh GitHub clones in an isolated folder with its own database and alternate ports:

- **Forms message:** the root cause and all eight forms states in section 0.
- **Team B on `65eab9b`:**
  - pip install, `migrate` and the ingests
  - `generate_demo_accounts.py` and login
  - `npm ci` and `vite build` (emits `sw.js`)
  - `vite preview` proxy to the back end (`/api/health/` 200)
  - 132/132 `udl_integration` tests
- **Team A on `23e6090`:**
  - pip install on Python 3.14
  - `initdb`, `migrate` and `load_samples` (8 s)
  - `seed_sample_forms` and the `create_token` file method
  - command-line release (10 of 10)
- **Integration:**
  - `udl_check`, and a first sync (10 installed, 10 acknowledged, no errors)
  - fleet filtering
  - form submission (201, invalid answers 400) received in Team A
  - 10 deliveries recorded
- **`demo.sh` from `docs/integrated-setup/demo-control/`:** `paths`, `build`, `start` (all six services healthy, first polling cycle), `status`, `baseline-capture`, `verify` (PRESERVED), `restart`, `stop`. Nothing was written inside the repository.

**Assumptions**, not tested on a fresh laptop:

- the Homebrew formula names `python@3.14` and `node@22`
- the Docker alternative for Team A
- Intel-Mac `PG_BIN`
- Windows and Linux (`demo.sh` doesn't support them; README has PowerShell steps for Team B only)
- every UI step marked [L] above, verified on 30 Nov but not re-run today

## 11. Known limitations

| # | Limitation | Workaround |
|---|---|---|
| 1 | `./demo.sh verify` can't check Team A data on a teammate's laptop (no Team A baseline capture tool) | Use the Team B result, plus checklist item 15 |
| 2 | `demo.sh` is macOS only | Manual startup, section 8 (Windows: README PowerShell steps for Team B; Team A untested) |
| 3 | Team A branch heads moved after the verified commit (logo-only change) | Pin `23e6090` as shown; `demo.sh` requires it |
| 4 | Changing `DEMO_TEAMA_PORT` doesn't change Team A's portal proxy (fixed to `localhost:8000` in Team A's code) | Keep Team A on 8000 |
| 5 | Steps marked [L] in section 9 weren't re-run on 30 November | Run the checklist once on your laptop |
