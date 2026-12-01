# Demonstration controller

`demo.sh` starts, checks and stops the integrated demonstration: Team A's United Document Library and Pilot EFB on one Mac. It runs from any Terminal and needs no other tool session. It's macOS only, because it uses `lsof`, `stat -f`, `pgrep` and Perl's `POSIX::setsid`.

It doesn't do the one-time setup. Complete [the quick start](../PILOT-EFB-QUICK-START.md) first; see the troubleshooting guide's section on [the controller](../PILOT-EFB-TROUBLESHOOTING-GUIDE.md#12-demo-controller-demosh-specific) for its messages.

## Where it looks

The script lives in this repository and finds everything else from there:

```
<workspace>/                          any folder
├── <your pilot-efb clone>/           Team B: the repository containing this script (detected automatically)
├── team-a-pilot-dms/                 Team A repository, checked out at 23e6090
└── team-a-local/
    ├── pgdata/                       Team A PostgreSQL 17 data
    ├── secrets/team-b-efb.token      Team A consumer token, mode 600
    └── demo-control/                 created by the script: logs/, run/ (PIDs), baseline.json
```

Logs, PID files and your baseline are written **outside the repository**, under `team-a-local/demo-control/`, so they're never committed. Run `./demo.sh paths` to see what the script resolved; it changes nothing.

| Service | Port | Code | Interpreter |
|---|---|---|---|
| postgres (Team A database, `team-a-local/pgdata`) | 5433 | Homebrew `postgresql@17` | |
| teama-backend | 8000 | `team-a-pilot-dms` at `23e6090` | `team-a-pilot-dms/backend/.venv` |
| teama-frontend (admin portal) | 5174 | same | node |
| teamb-backend | 8001 | this repository | `backend/.venv` |
| teamb-polling (`udl_sync --loop`, every 30 s) | | same | same |
| teamb-frontend (built app, `vite preview`) | 5173 | same | node |

### Overrides

Set any of these in the shell before running the script, when your layout or ports differ:

| Variable | Default |
|---|---|
| `DEMO_TEAMA_DIR` | `<workspace>/team-a-pilot-dms` |
| `DEMO_TEAMA_LOCAL` | `<workspace>/team-a-local` |
| `DEMO_PGDATA` | `<team-a-local>/pgdata` |
| `DEMO_TOKEN_FILE` | `<team-a-local>/secrets/team-b-efb.token` |
| `DEMO_STATE` (logs, PIDs, baseline) | `<team-a-local>/demo-control` |
| `DEMO_TEAMB_DIR`, `DEMO_WORKSPACE` | this repository, and its parent folder |
| `DEMO_TEAMA_PY`, `DEMO_TEAMB_PY` | each repository's `backend/.venv/bin/python` |
| `PG_BIN` | `$(brew --prefix postgresql@17)/bin`, else `/opt/homebrew/opt/postgresql@17/bin` |
| `DEMO_PG_PORT`, `DEMO_TEAMA_PORT`, `DEMO_TEAMA_UI_PORT`, `DEMO_TEAMB_PORT`, `DEMO_TEAMB_UI_PORT` | 5433, 8000, 5174, 8001, 5173 |
| `DEMO_TEAMA_COMMIT` | `23e6090` |

**Limitation:** changing `DEMO_TEAMA_PORT` doesn't change where Team A's admin portal forwards its API calls. Team A's own `vite.config.ts` fixes that at `localhost:8000`, so keep Team A on 8000 when you use the portal.

## Commands

```sh
cd <your pilot-efb clone>/docs/integrated-setup/demo-control
./demo.sh paths             # resolved folders, files and ports (read-only)
./demo.sh build             # build the pilot app: first time and after a code change (port 5173 must be free)
./demo.sh start             # starts only what is not running; checks versions, health and a first polling cycle
./demo.sh status            # PID and health of every service
./demo.sh baseline-capture  # once, while everything runs: your own Team B baseline
./demo.sh verify            # read-only: Team B data unchanged since the capture
./demo.sh stop              # graceful stop of everything, including PostgreSQL (data kept)
./demo.sh stop --keep-db    # same, but leave PostgreSQL running
./demo.sh logs teamb-polling
./demo.sh restart teamb-frontend   # one service only; the others are untouched
./demo.sh stop teamb-frontend      # one service only
./demo.sh adopt             # take over services you started by hand (verified first)
```

## Checks before `start`

`start` refuses to run, and says why, unless all of these hold:

- **Team A version:** Team A's checkout is at exactly `23e6090`.
- **Team B version:** this repository's HEAD contains `e08cc8a` and `58c5a00` (any current `main` does), and no tracked file is modified.
- **Team A files:** `team-a-pilot-dms/backend/.venv` exists, with Team A's `backend/.env`, and `team-a-local/pgdata`.
- **Token:** the token file isn't empty and has mode 600.
- **Team B files:** this repository has `backend/.venv`, `backend/db.sqlite3`, `backend/auth_data/demo_accounts.json`, and a built `frontend/dist/` (run `./demo.sh build`).

## Safety

- **No reset:** nothing here runs `migrate`, `load_samples`, a seed or an ingest command, or deletes a database or the package store.
- **Credentials:**
  - The token is read from its mode-600 file. It reaches only the Team B back end and polling process, as an environment variable, and is never printed or logged.
  - Team A's settings come from its own `backend/.env`. Team A processes start with a clean environment, because an exported shell variable would override that file.
- **Processes:**
  - A process is signalled only if its PID is in `run/` and its working directory and command line still match the service.
  - A port held by anything else is reported and left alone.
  - Other PostgreSQL servers on the Mac are never touched.
- **Detached:** every service starts in its own session, with input from `/dev/null`, so closing the Terminal window doesn't stop it.

## Known limitation: Team A baseline verification

`./demo.sh verify` has two parts.

- **Team B (works everywhere):** it compares revisions, package records, stored files and Team A's delivery timestamps with the baseline you captured with `./demo.sh baseline-capture`. It prints `PRESERVED: …` when nothing changed.
- **Team A (not available to teammates):** it needs `team-a-local/verify-team-a-baseline.py` and `team-a-local/team-a-baseline.json`. They exist only on the original demonstration laptop, and there's no tool to capture a Team A baseline. Without them `verify` prints:

  ```
  [warn] Team A baseline check not available on this machine (known limitation, see README.md); Team B result above stands
  ```

  and returns the Team B result.

To check Team A by hand, sign in to the admin portal as `priya.nair`. **Distribution** should show the released revisions as delivered to *Team B pilot app*.

## Notes for the demonstration

- **Offline saving:** automatic saving of manuals starts on a page load after sign-in, not straight after the in-app sign-in. Before showing offline reading:
  1. Sign in.
  2. Reload the library once, or press **Check for updates**.
  3. Wait for "N revisions saved" under "Saved on this iPad". It takes about a minute for P-100.
  4. Switch the network off.
- **Accounts:**
  - P-100, P-200, M-001 and A-001 use the Pilot EFB password you chose for `generate_demo_accounts.py`.
  - The Team A accounts use your `UDL_SAMPLE_PASSWORD`.
