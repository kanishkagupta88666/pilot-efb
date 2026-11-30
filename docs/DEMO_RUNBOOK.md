# Integrated demonstration runbook

This runbook sets up Team A's document management system and Pilot EFB on one computer, connects them, and walks through the demonstration. It covers everything from an administrator's release to a pilot reading offline. It reproduces the configuration validated live on 30 November 2026 against Team A's branch `add/fixes` at commit `23e6090`. Background: [team-a-integration.md](team-a-integration.md). Acceptance tests: [team-a-live-runbook.md](team-a-live-runbook.md).

All content and accounts are synthetic. Nothing here may be used for any operational purpose.

## Ports and processes

| Process | Port | Repository |
|---|---|---|
| Team A PostgreSQL 17 | 5433 | Team A (data folder outside both repositories) |
| Team A back end | 8000 | Team A, `backend/` |
| Team A admin portal | 5174 | Team A, `frontend/` |
| Pilot EFB back end | 8001 | Pilot EFB, `backend/` |
| Pilot EFB polling process (`udl_sync --loop`) | none | Pilot EFB, `backend/` |
| Pilot EFB app (built, served by `vite preview`) | 5173 | Pilot EFB, `frontend/` |

## Credentials

Every secret stays out of both repositories, out of shell history and off the screen:

- **Team A database password, shared sample-account password and invitation code:** in Team A's `backend/.env`, which Git ignores. Run `chmod 600 backend/.env`.
- **Pilot EFB demo password:** in `EFB_DEMO_PASSWORD`, entered with `read -rs`. `generate_demo_accounts.py` stores only password hashes, in the Git-ignored `backend/auth_data/`.
- **Team A consumer token:** in `UDL_EFB_TOKEN`, entered with `read -rs` in each Pilot EFB terminal that needs it. Team A shows it only once.

Never put a credential in a commit, a document, a chat, a screenshot or a slide.

## 1. Team A

Run these from the Team A repository root.

### PostgreSQL 17 (port 5433)

Install the binaries only, and don't start PostgreSQL as a Homebrew service. Keep the data folder outside both repositories.

```sh
brew install postgresql@17
PG="$(brew --prefix postgresql@17)/bin"
DATA=../team-a-local/pgdata

# One time: create the cluster and the database.
PW=$(mktemp) && chmod 600 "$PW" && read -rs DBPW && printf '%s' "$DBPW" > "$PW"
LC_ALL=en_US.UTF-8 "$PG/initdb" -D "$DATA" -U udl --pwfile="$PW" -A scram-sha-256 -E UTF8 && rm "$PW"

# Each time: start the server.
LC_ALL=en_US.UTF-8 "$PG/pg_ctl" -D "$DATA" -o "-p 5433 -c listen_addresses=127.0.0.1" -l ../team-a-local/postgres.log start
"$PG/pg_isready" -h 127.0.0.1 -p 5433

# One time, after the first start.
PGPASSWORD="$DBPW" "$PG/createdb" -h 127.0.0.1 -p 5433 -U udl udl; unset DBPW
```

### Configuration

Team A reads `backend/.env`; it does not read `DATABASE_URL`. Create the file and restrict it:

```sh
cp backend/.env.example backend/.env && chmod 600 backend/.env
```

Then set these values in it:

- **Database:** `POSTGRES_DB=udl`, `POSTGRES_USER=udl`, `POSTGRES_PASSWORD` (the value from initdb), `POSTGRES_HOST=127.0.0.1`, `POSTGRES_PORT=5433`.
- **Debug:** `DJANGO_DEBUG=1`.
- **Sample accounts:** `UDL_SAMPLE_PASSWORD` is the shared password.
- **Invitation code:** `UDL_DEMO_INVITE_CODE` is any synthetic value. The sign-in page lists the demo accounts only on a device that has entered it.

### Back end (port 8000)

```sh
cd backend
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/python manage.py migrate
.venv/bin/python manage.py load_samples        # releases FM-S100 rev 0–3, FM-S200 rev 4, FOM rev 12, MEL-S100 rev 9,
                                               # WOM rev 7 and both bulletins; FOM rev 13 goes into review
.venv/bin/python manage.py seed_sample_forms   # form 1 goes to alex.rivera; form 2 to dana.brooks and priya.nair
.venv/bin/python manage.py runserver 127.0.0.1:8000
```

Optional, to show a pilot-initiated download: sign in to the admin portal as priya.nair. Open Library → MEL-S100 → Organize and set the pilot download policy to **user**. Do this after every fresh `load_samples`.

### Admin portal (port 5174)

```sh
cd frontend && npm ci
npx vite --host 127.0.0.1 --port 5174 --strictPort    # the port flag is required: Pilot EFB uses 5173
```

### Team A demonstration accounts

All Team A accounts share `UDL_SAMPLE_PASSWORD` and are SSI-cleared.

| Account | Role in the demonstration |
|---|---|
| `priya.nair` | Administrator: creates the consumer, releases packages to it, runs pickup |
| `dana.brooks` | Owner contact of WOM: uploads and submits WOM revisions |
| `alex.rivera` | Owner contact of FOM and FM: uploads and submits; receives form 1 ("Manual feedback") |
| `jordan.chen` | Reviewer: approves. Must be neither the uploader nor the submitter |
| `sam.okafor` | Approver: publishes with an effective date |

### Create the Pilot EFB consumer

1. Sign in at `http://127.0.0.1:5174` as `priya.nair`.
2. Open **Distribution** and add a consumer named `Team B pilot app`.
3. Team A shows the token **once**. Paste it straight into the Pilot EFB terminals (section 2), and don't save it anywhere else.

To release revisions to the consumer, use Distribution → consumer → release. Releasing is separate from publishing.

## 2. Pilot EFB

Run these from the Pilot EFB repository root. The integration requires the code from `integration/team-a-live`, or `main` once that branch is merged.

### Environment

Set this in every Pilot EFB terminal. Nothing is echoed, and nothing is written to a file.

```sh
source backend/.venv/bin/activate
export UDL_INTEGRATION_ENABLED=1 UDL_BASE_URL=http://127.0.0.1:8000 UDL_POLL_INTERVAL=30
read -rs UDL_EFB_TOKEN && export UDL_EFB_TOKEN      # paste the consumer token, then press Enter
```

### Accounts and database (one time)

```sh
read -rs EFB_DEMO_PASSWORD && export EFB_DEMO_PASSWORD
python backend/generate_demo_accounts.py           # P-100 (fleet SAMPLE-100), P-200 (SAMPLE-200), M-001 (management), A-001 (administrator)
python backend/manage.py migrate
```

Start with an empty database so every manual arrives from Team A. Don't run `ingest_xml` or `ingest_pdf` for the demonstration.

### Back end, polling process and app

```sh
cd backend && EFB_ANNOTATION_SYNC_ENABLED=1 EFB_DEVICE_AUDIT_ENABLED=1 python manage.py runserver 127.0.0.1:8001 --noreload   # terminal 1
cd backend && python manage.py udl_check && python manage.py udl_sync --loop                                                # terminal 2
cd frontend && npm ci && VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npx vite build && npx vite preview --host 127.0.0.1 --port 5173 --strictPort   # terminal 3
```

- **Built app required:** use `vite build` followed by `vite preview`, not `npm run dev`. The service worker that makes the app open with no network registers only in a built app.
- **Address:** browsers allow service workers only on `localhost`, `127.0.0.1` or HTTPS.
- **Polling:** `udl_check` should print `Consumer: Team B pilot app`. The polling process prints one JSON line per cycle, every 30 seconds.

## 3. Dates on 2 December 2026

"Today" is the date in America/Chicago. Effective dates change at midnight Chicago time.

| Document | State on 2 December |
|---|---|
| FM-S100 | Rev 3 (01 DEC 2026) current; rev 2 superseded |
| FOM | Rev 12 current. If rev 13 is published with effective date 01 DEC 2026 or earlier, it is current |
| WOM | Rev 7 current. Rev 8 (15 DEC 2026) and rev 9 (15 JAN 2027) are upcoming once published |
| MEL-S100, bulletins | Current |

- **New effective dates:** a revision published during the demonstration needs an effective date later than the document's previous release. Use a future date to show `scheduled`, or today's date to show `published`.
- **Superseded revisions:** pilots see current and upcoming revisions only; history is for A-001. Run the dated deep links (`on=2026-07-15`, FM-S100 rev 2) as A-001.

## 4. Demonstration sequence

1. **Release.** In the admin portal, as `priya.nair`, release the baseline revisions to `Team B pilot app`. Within one polling cycle, the polling process reports them under `installed` and `acknowledged`, and the Distribution page shows them delivered.
2. **Pilot sign-in and fleet.** Open `http://127.0.0.1:5173` and sign in as P-100. The library shows the SAMPLE-100 and ALL manuals; P-200 sees SAMPLE-200 instead.
3. **Reading.** Open an XML manual in Interactive view and in Print view (PDF), then a PDF-only bulletin. Follow a deep link, search, and use a checklist.
4. **Publish live.**
   1. As `dana.brooks`, upload `WOM_Rev8_team-test.xml` and submit it.
   2. As `jordan.chen`, approve it.
   3. As `sam.okafor`, publish it with effective date 15 DEC 2026.
   4. As `priya.nair`, release it to the consumer.

   Within about 35 seconds it appears under **New releases** in the pilot app as scheduled.
5. **Compliance sample.** Publish and release `WOM_Rev9_compliance-test.xml` the same way. Its `compliance` attributes are accepted, and its tags are stored with the revision.
6. **SSI marking.** Before publishing a revision, mark a topic SSI while it is still a draft in the admin portal. After release, the reader shows the SSI marking on that topic only. SSI is a visual marking; access to SSI topics is not restricted.
7. **Pilot-initiated download.** A package released with the download policy **user** waits under New releases until the pilot presses Download. It is then installed and acknowledged.
8. **Annotations.**
   1. As A-001, add a note on a block in an older revision.
   2. Open the next revision.
   3. The note carries forward. If its text changed, it is flagged; if it moved, it follows its node; if it was removed, it is listed under "Removed in Revision N" with its original text.
9. **Forms.** As P-100, open **Forms** and send "Manual feedback". The submission is recorded as P-100, the signed-in account. Sign in to the admin portal as `alex.rivera` to show it in the inbox.
10. **Offline.**
    1. In the library, wait for "N revisions saved".
    2. Switch the network off, or stop both back ends, and reload. The saved manuals open.
    3. Add a highlight while offline, then reconnect. The highlight synchronizes to the server.
11. **File fallback.** For a revision released to the consumer, run pickup in the admin portal (as `priya.nair`). Copy the outbox file into a new, empty folder outside both repositories, then run `python manage.py udl_import <folder>` in `backend/`. A package already installed reports `already installed`.

## 5. Stopping

- **Pilot EFB:** press Ctrl-C in its three terminals, then run `unset UDL_EFB_TOKEN EFB_DEMO_PASSWORD` in each.
- **Team A admin portal and back end:** press Ctrl-C. Then check that ports 8000 and 5174 are free (`lsof -iTCP:8000 -sTCP:LISTEN`), because `runserver` has a parent process.
- **PostgreSQL:** run `LC_ALL=en_US.UTF-8 "$PG/pg_ctl" -D "$DATA" stop -m fast`. The data is kept for the next start.
- **Token:** after the demonstration, ask the Team A administrator to deactivate the consumer, which revokes its token.
