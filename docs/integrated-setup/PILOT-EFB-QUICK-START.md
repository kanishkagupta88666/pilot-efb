# Pilot EFB quick start: the whole integrated app on your Mac

This runs Team A's United Document Library (admin portal) and Pilot EFB (pilot app) together, connected the way they are in the demonstration.

- **More detail:** explanations and verification status are in [PILOT-EFB-COMPLETE-LOCAL-SETUP-GUIDE.md](PILOT-EFB-COMPLETE-LOCAL-SETUP-GUIDE.md).
- **Problems:** see [PILOT-EFB-TROUBLESHOOTING-GUIDE.md](PILOT-EFB-TROUBLESHOOTING-GUIDE.md).

| | Repository | Use |
|---|---|---|
| Team B | https://github.com/kanishkagupta88666/pilot-efb | `main`. Verified at `65eab9b93975a465f7d66d4667d67a62ee9ab958`; later `main` commits are fine |
| Team A | <Team A repository URL (private; ask Team A)> (private; every Team B member has read access) | branch `add/fixes`, **pinned to commit `23e6090df07437d0ac878bf98a684ccc9afba016`** |

**Ports:**

| Port | Service |
|---|---|
| 5433 | Team A PostgreSQL |
| 8000 | Team A back end |
| 5174 | Team A admin portal |
| 8001 | Team B back end |
| 5173 | Team B pilot app |

**Choose three local secrets.** Use letters and digits only. Keep them in a password manager, never in Slack or Git:

- the Team A database password
- the Team A sample-account password
- the Pilot EFB demo password (skip this if you already generated Team B demo accounts)

**Terminal convention.** Every block below starts by setting `EFB_REPO` to your Team B clone. Change that path if your clone lives elsewhere. Team A and its data go **next to** that clone:

```
<folder containing your clone>/
├── pilot-efb/             your Team B clone (any name)
├── team-a-pilot-dms/      Team A
└── team-a-local/          Team A database, token, controller logs
```

---

## Path 1: you already run Team B locally (about 10 minutes)

### 1. Update Team B

You need a clean `main` with the integration code.

```sh
EFB_REPO=~/pilot-efb-demo/pilot-efb          # <- your Team B clone
git -C "$EFB_REPO" status --short            # must list no modified files; commit or stash yours first
git -C "$EFB_REPO" switch main && git -C "$EFB_REPO" pull --ff-only
git -C "$EFB_REPO" log --oneline -1          # 65eab9b or later
```

If `pull --ff-only` fails with "diverged", your clone predates the 29 November history rewrite. Clone again: Path 2, step 1.

### 2. Keep your standalone database, and start a clean one for integration

```sh
cd "$EFB_REPO/backend"
[ -f db.sqlite3 ] && mv db.sqlite3 db.standalone.sqlite3        # your old data, kept (move it back any time)
[ -d udl_store ] && mv udl_store udl_store.standalone
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python manage.py migrate                               # empty database: manuals will arrive from Team A
ls auth_data/demo_accounts.json || { printf 'Pilot EFB demo password: '; read -rs EFB_DEMO_PASSWORD; echo; export EFB_DEMO_PASSWORD; .venv/bin/python generate_demo_accounts.py; unset EFB_DEMO_PASSWORD; }
cd ../frontend && npm ci && VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npx vite build
```

If your venv isn't at `backend/.venv`, create it first: `python3.14 -m venv .venv`.

### 3. Add Team A

Do steps 2–5 of Path 2, then **Start** below.

---

## Path 2: fresh laptop (about 15 minutes)

### 0. Software

```sh
brew install git python@3.14 node@22 postgresql@17
echo 'export PATH="$(brew --prefix node@22)/bin:$PATH"' >> ~/.zprofile && source ~/.zprofile
gh auth login        # or another GitHub sign-in: needed to clone the private Team A repository
```

### 1. Clone Team B, and build it

```sh
mkdir -p ~/pilot-efb-demo && cd ~/pilot-efb-demo
git clone https://github.com/kanishkagupta88666/pilot-efb.git pilot-efb
EFB_REPO=~/pilot-efb-demo/pilot-efb
cd "$EFB_REPO/backend"
python3.14 -m venv .venv && .venv/bin/python -m pip install -r requirements.txt
.venv/bin/python manage.py migrate                 # empty database: don't run ingest_xml or ingest_pdf for the integrated setup
printf 'Pilot EFB demo password: '; read -rs EFB_DEMO_PASSWORD; echo; export EFB_DEMO_PASSWORD
.venv/bin/python generate_demo_accounts.py; unset EFB_DEMO_PASSWORD
cd ../frontend && npm ci && VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npx vite build
```

### 2. Clone Team A at the verified commit

```sh
EFB_REPO=~/pilot-efb-demo/pilot-efb; cd "$EFB_REPO/.."
git clone -b add/fixes <Team A repository URL (private; ask Team A)> team-a-pilot-dms
git -C team-a-pilot-dms checkout --detach 23e6090df07437d0ac878bf98a684ccc9afba016
mkdir -p team-a-local/secrets && chmod 700 team-a-local team-a-local/secrets
```

### 3. Team A database (PostgreSQL 17 on port 5433)

Open a **new** Terminal window: no `POSTGRES_*` or `UDL_*` variables may be exported in a Team A shell.

```sh
EFB_REPO=~/pilot-efb-demo/pilot-efb; cd "$EFB_REPO/.."; PG="$(brew --prefix postgresql@17)/bin"
printf 'Team A DB password: '; read -rs DBPW; echo
PW=$(mktemp) && chmod 600 "$PW" && printf '%s' "$DBPW" > "$PW"
LC_ALL=en_US.UTF-8 "$PG/initdb" -D team-a-local/pgdata -U udl --pwfile="$PW" -A scram-sha-256 -E UTF8 && rm -f "$PW"
LC_ALL=en_US.UTF-8 "$PG/pg_ctl" -D team-a-local/pgdata -o "-p 5433 -c listen_addresses=127.0.0.1" -l team-a-local/postgres.log -w start
PGPASSWORD="$DBPW" "$PG/createdb" -h 127.0.0.1 -p 5433 -U udl udl
```

### 4. Team A configuration, install and data (same terminal)

```sh
cd team-a-pilot-dms/backend
cp .env.example .env && chmod 600 .env
printf 'Team A sample-account password: '; read -rs SAMPLEPW; echo
printf 'Team A invitation code: '; read -rs INVITE; echo
sed -i '' -e "s/^POSTGRES_PASSWORD=.*/POSTGRES_PASSWORD=$DBPW/" -e "s/^POSTGRES_HOST=.*/POSTGRES_HOST=127.0.0.1/" \
  -e "s/^POSTGRES_PORT=.*/POSTGRES_PORT=5433/" -e "s/^UDL_SAMPLE_PASSWORD=.*/UDL_SAMPLE_PASSWORD=$SAMPLEPW/" \
  -e "s/^UDL_DEMO_INVITE_CODE=.*/UDL_DEMO_INVITE_CODE=$INVITE/" .env
unset DBPW SAMPLEPW INVITE
python3.14 -m venv .venv && .venv/bin/python -m pip install -r requirements.txt
.venv/bin/python manage.py migrate
.venv/bin/python manage.py load_samples            # client sample set (released) and five sample accounts
.venv/bin/python manage.py seed_sample_forms       # two forms: "Manual feedback" (FOM), "Station irregularity report" (WOM)
(cd ../frontend && npm ci)
```

### 5. Your integration token, and releasing the manuals to it (same terminal)

The token goes straight into a protected file and is never shown:

```sh
( umask 077; .venv/bin/python manage.py create_token --name "Team B pilot app" --kind efb | sed -n 3p > ../../team-a-local/secrets/team-b-efb.token )
stat -f '%Lp %z' ../../team-a-local/secrets/team-b-efb.token     # expect "600 44"
```

Release Team A's manuals to your Team B app. This is required: without it you get no manuals, and "No forms are open".

```sh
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

Expect `released 10 of 10`. The UI equivalent: in the admin portal as `priya.nair`, open **Distribution → Team B pilot app → Release packages**.

Before using the demo controller, stop the database you started in step 3; the controller starts it itself:

```sh
"$(brew --prefix postgresql@17)/bin/pg_ctl" -D ../../team-a-local/pgdata -m fast stop
```

---

## Start

### Option 1: the demo controller (recommended)

```sh
EFB_REPO=~/pilot-efb-demo/pilot-efb
cd "$EFB_REPO/docs/integrated-setup/demo-control"
./demo.sh paths              # check the folders it found
./demo.sh start              # PostgreSQL, Team A :8000/:5174, Team B :8001, polling, pilot app :5173
./demo.sh status
./demo.sh baseline-capture   # once, after the first successful start
./demo.sh verify             # Team B check. "Team A baseline check not available" is a known limitation
./demo.sh stop
```

See [demo-control/README.md](demo-control/README.md) for every command and override.

### Option 2: by hand, in six terminals (fallback)

```sh
# T0, PostgreSQL
EFB_REPO=~/pilot-efb-demo/pilot-efb; cd "$EFB_REPO/.."
LC_ALL=en_US.UTF-8 "$(brew --prefix postgresql@17)/bin/pg_ctl" -D team-a-local/pgdata -o "-p 5433 -c listen_addresses=127.0.0.1" -l team-a-local/postgres.log -w start

# T1, Team A back end (new terminal)
EFB_REPO=~/pilot-efb-demo/pilot-efb; cd "$EFB_REPO/../team-a-pilot-dms/backend" && .venv/bin/python manage.py runserver 127.0.0.1:8000 --noreload

# T2, Team A admin portal (new terminal)
EFB_REPO=~/pilot-efb-demo/pilot-efb; cd "$EFB_REPO/../team-a-pilot-dms/frontend" && npx vite --host 127.0.0.1 --port 5174 --strictPort
```

For T3 and T4, paste this block first in each terminal. These variables are what make Forms work:

```sh
EFB_REPO=~/pilot-efb-demo/pilot-efb; cd "$EFB_REPO/backend" && source .venv/bin/activate
export UDL_INTEGRATION_ENABLED=1 UDL_BASE_URL=http://127.0.0.1:8000 UDL_POLL_INTERVAL=30 EFB_ANNOTATION_SYNC_ENABLED=1 EFB_DEVICE_AUDIT_ENABLED=1
export UDL_EFB_TOKEN="$(cat ../../team-a-local/secrets/team-b-efb.token)"
```

```sh
# T3, Team B back end
python manage.py runserver 127.0.0.1:8001 --noreload

# T4, Team B polling
python manage.py udl_check && python -u manage.py udl_sync --loop
```

```sh
# T5, Team B pilot app (new terminal)
EFB_REPO=~/pilot-efb-demo/pilot-efb; cd "$EFB_REPO/frontend" && npx vite preview --host 127.0.0.1 --port 5173 --strictPort
```

To stop:

1. Press Ctrl-C in T5, T4, T3, T2 and T1.
2. Stop PostgreSQL:

   ```sh
   "$(brew --prefix postgresql@17)/bin/pg_ctl" -D "$EFB_REPO/../team-a-local/pgdata" -m fast stop
   ```

## Check that it works (2 minutes)

```sh
curl -s -w ' %{http_code}\n' http://127.0.0.1:5173/api/integration/forms/
# 401 = good (integration on, sign-in needed)
# 403 FEATURE_DISABLED = the Team B back end started without the T3 env block
```

1. Open **http://127.0.0.1:5173** and sign in as **P-100**. The library lists FM-S100, MEL-S100, FOM, WOM and two bulletins.
2. **Forms** shows "Manual feedback" and "Station irregularity report". Send one.
3. Open **http://127.0.0.1:5174** and sign in as **alex.rivera**. The submission is in the Forms inbox.

| Account | Where | Password |
|---|---|---|
| P-100, P-200 (pilots), M-001 (management), A-001 (admin) | Pilot app, :5173 | your Pilot EFB demo password |
| priya.nair (admin), alex.rivera, dana.brooks, jordan.chen, sam.okafor | Admin portal, :5174 | your Team A sample-account password |

Full end-to-end checklist: [complete guide, section 9](PILOT-EFB-COMPLETE-LOCAL-SETUP-GUIDE.md#9-integrated-workflow-verification-checklist).
