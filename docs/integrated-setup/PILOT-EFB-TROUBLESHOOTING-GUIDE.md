# Pilot EFB troubleshooting guide (local integrated setup)

For Team B members running Team A + Team B locally with the [complete setup guide](PILOT-EFB-COMPLETE-LOCAL-SETUP-GUIDE.md) or the [quick start](PILOT-EFB-QUICK-START.md).

**Paths:** commands assume the workspace `~/pilot-efb-demo` with your Team B clone at `~/pilot-efb-demo/pilot-efb`, Team A at `~/pilot-efb-demo/team-a-pilot-dms` and its data at `~/pilot-efb-demo/team-a-local`. Adjust them to your folders.

**Standard ports:**

| Port | Service |
|---|---|
| 5433 | Team A PostgreSQL |
| 8000 | Team A back end |
| 5174 | Team A admin portal |
| 8001 | Team B back end |
| 5173 | Team B pilot app |

**[V]** marks behaviour reproduced on 30 November 2026 from fresh clones. Everything else follows from the code or the 30 November live run.

## First: the 30-second health check

```sh
for u in 8000/api/schema/ 8001/api/health/ 5173/ 5173/sw.js 5174/; do printf '%-18s ' "$u"; curl -s -o /dev/null -m 5 -w '%{http_code}\n' "http://127.0.0.1:$u"; done
"$(brew --prefix postgresql@17)/bin/pg_isready" -h 127.0.0.1 -p 5433
curl -s -w ' %{http_code}\n' http://127.0.0.1:8001/api/integration/forms/
lsof -nP -iTCP -sTCP:LISTEN | grep -E ':(5433|8000|5174|8001|5173) '
```

- **Healthy:** every URL returns `200`, PostgreSQL is "accepting connections", and the forms call returns `401` (integration on, sign-in needed).
- **With the demo controller:** `./demo.sh status` does all of this.

**Restart rule:** environment variables are read when a process starts. After changing any `UDL_*` or `EFB_*` variable, restart **both** the Team B back end and the polling process. With the demo controller, run `./demo.sh restart teamb-backend` and `./demo.sh restart teamb-polling`.

---

## 1. "Forms are not available on this server."

**Cause [V]:**

- **What triggers it:** Team B's back end answered `403 FEATURE_DISABLED`, because **`UDL_INTEGRATION_ENABLED` is not on in the back-end process**.
- **Where it comes from:** `backend/udl_integration/views.py` (`SignedInIntegrationAccess`), shown by `frontend/src/components/FormsPage.tsx`.
- **The check is local:** it happens before Team A is contacted, so Team A being up or down makes no difference to this message.

**Check:**

```sh
curl -s http://127.0.0.1:8001/api/integration/forms/
# {"error":{"code":"FEATURE_DISABLED",...}}  -> confirmed
```

**Fix:** stop the Team B back end and polling. Then, in the same terminal you start them from:

```sh
cd ~/pilot-efb-demo/pilot-efb/backend && source .venv/bin/activate
export UDL_INTEGRATION_ENABLED=1 UDL_BASE_URL=http://127.0.0.1:8000 UDL_POLL_INTERVAL=30 EFB_ANNOTATION_SYNC_ENABLED=1 EFB_DEVICE_AUDIT_ENABLED=1
export UDL_EFB_TOKEN="$(cat ../../team-a-local/secrets/team-b-efb.token)"
python manage.py runserver 127.0.0.1:8001 --noreload
```

**Common ways to get it wrong:**

- **Plain README start:** you followed the README's standalone install, which sets no `UDL_*` variables. That is by design: "standalone operation".
- **Variables in a file:** you put the variables in `backend/.env`. **Team B doesn't read `.env` files.** Export them, or `set -a; source backend/.env; set +a`, but never put the token in that file.
- **Unrecognised value:** you used `UDL_INTEGRATION_ENABLED=enabled` or `=y`. Only `1`, `true`, `yes` and `on` count [V].
- **Wrong terminal:** you exported in one terminal and started the server in another.
- **Server not restarted:** you exported the variables but didn't restart the back end.
- **Frontend pointed elsewhere:** the pilot app is pointed at another back end. Check `API_PROXY_TARGET` (should be unset) and that nothing else listens on 8001.

**Stale clone:** if the message persists and `git -C ~/pilot-efb-demo/pilot-efb status -sb` shows "diverged", your clone predates the 29 November history rewrite. Clone again.

### Other messages on the Forms page [V]

| Message | HTTP from Team B | Cause | Fix |
|---|---|---|---|
| The admin portal connection is not configured on this server. | 503 `portal_not_configured` | Enabled, but `UDL_BASE_URL` or `UDL_EFB_TOKEN` is empty, or the URL doesn't start with `http://` | Section 4 (base URL) and section 3 (token) |
| The admin portal could not be reached; try again later. | 503 `portal_unavailable` | Team A down or unreachable, **or** Team A running a branch with no `/api/public/forms/` (for example `feature/follow-ups`) | Section 2. Check `git -C ~/pilot-efb-demo/team-a-pilot-dms rev-parse --short HEAD` is `23e6090` |
| The admin portal refused this app's credentials. | 502 `portal_refused` | Wrong, truncated or deactivated token | Section 3 |
| No forms are open. | 200, empty list | (a) Forms not seeded in Team A; or (b) signed in as **P-100/P-200** before Team A released FOM and WOM and the polling installed them. Forms follow the pilot's access to their manual. A-001 and M-001 see them anyway | (a) `manage.py seed_sample_forms` in Team A. (b) Release packages ([setup guide](PILOT-EFB-COMPLETE-LOCAL-SETUP-GUIDE.md) §5), wait one polling cycle |
| Sign in to use forms. | 401 | Not signed in, or the app was built without `VITE_AUTH_MODE=api` | Sign in. Rebuild with `VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npx vite build` |
| This form is closed or no longer available. | 404 | Form closed in Team A, or the pilot can't see its manual | Check the form in the admin portal |
| You are offline. Forms need a connection. Nothing was sent. | network error | Browser offline, or the Team B back end is unreachable from the browser | Section 11 |
| The admin portal did not confirm the submission… | 503 `submission_outcome_unknown` | Team A failed during a submission | **Don't resend blindly.** Check Team A's Forms inbox first; submissions are never retried automatically |

---

## 2. Team A back end unavailable

**Symptoms:**

- `curl http://127.0.0.1:8000/api/schema/` fails.
- `udl_check` prints `UdlNetworkError`.
- The pilot app shows "could not be reached".
- `./demo.sh status` shows `teama-backend … not running` or `health 000`.

| Cause | Check | Fix |
|---|---|---|
| Not started, or it crashed | `lsof -nP -iTCP:8000 -sTCP:LISTEN`; terminal A1 output or `team-a-local/demo-control/logs/teama-backend.log` | Start it ([setup guide](PILOT-EFB-COMPLETE-LOCAL-SETUP-GUIDE.md) §4.5) |
| PostgreSQL down | `pg_isready -h 127.0.0.1 -p 5433` | Section 6 |
| `backend/.env` missing or wrong | `ls -l ~/pilot-efb-demo/team-a-pilot-dms/backend/.env`; `grep -E '^POSTGRES_(HOST\|PORT)' …/.env` | Recreate it ([setup guide](PILOT-EFB-COMPLETE-LOCAL-SETUP-GUIDE.md) §4.2) |
| Shell variables override `.env` | `env \| grep -E '^(POSTGRES\|DATABASE_URL)'` in the Team A terminal | Use a fresh terminal, or `env -i HOME="$HOME" PATH="$PATH" .venv/bin/python manage.py runserver 127.0.0.1:8000 --noreload` (as `demo.sh` does) |
| Migrations not applied | Log shows `relation … does not exist` | `.venv/bin/python manage.py migrate` |
| Started on the wrong port | Plain `runserver` uses 8000, but `runserver` with no address in the Team B folder also takes 8000 | Always pass `127.0.0.1:8000` (Team A) and `127.0.0.1:8001` (Team B) |
| Wrong Team A version | `git -C ~/pilot-efb-demo/team-a-pilot-dms log --oneline -1` | `git checkout --detach 23e6090` |

---

## 3. Invalid or missing integration token

**Symptoms:**

- "refused this app's credentials" (502) in the app.
- `udl_check` prints `UdlAuthError … 401: This token is not valid or has been deactivated`.
- `./demo.sh start` reports `consumer token file missing or empty` or `token file must be mode 600`.

**Check without displaying the token:**

```sh
F=~/pilot-efb-demo/team-a-local/secrets/team-b-efb.token
stat -f '%Lp %z bytes' "$F"; wc -l < "$F"                       # 600, about 43–44 bytes, 0 or 1 line
curl -s -o /dev/null -w '%{http_code}\n' -H "Authorization: Bearer $(cat "$F")" http://127.0.0.1:8000/api/public/packages/   # 200 = valid
```

| Cause | Fix |
|---|---|
| File holds all four lines of `create_token` output, or a prompt was pasted with it | Recreate it ([setup guide](PILOT-EFB-COMPLETE-LOCAL-SETUP-GUIDE.md) §5, Option A, uses `sed -n 3p`) |
| Mode isn't 600 | `chmod 600 "$F"` |
| Token comes from someone else's Team A, or from before you recreated your Team A database | Tokens belong to one Team A database. Issue a new one from **your** Team A |
| Consumer deactivated on Team A's Distribution page | Issue a new token (and release packages to the new consumer) |
| `UDL_EFB_TOKEN` exported in a terminal from an older file | Re-run the export line, then restart back end and polling |

**Security:**

- Never paste a token in Slack, a ticket, a screenshot or a commit.
- Never `echo` or `cat` it to the screen.
- If a token was exposed, deactivate that consumer in Team A (Distribution) and issue a new one.

---

## 4. Incorrect API base URL

| Variable | Correct | Typical mistakes |
|---|---|---|
| `UDL_BASE_URL` (Team B back end) | `http://127.0.0.1:8000` | Missing `http://` (gives "not configured") [V]; pointing at the portal `:5174` instead of the back end `:8000`; trailing path such as `/api`; `https://` against a plain-HTTP server. Redirects are deliberately **not followed**, so a redirecting URL fails |
| `API_PROXY_TARGET` (pilot app) | unset (default `http://127.0.0.1:8001`) | Set to `:8000` (Team A): sign-in and every `/api/...` call then fail with 404 |
| `VITE_API_BASE_URL` (pilot app build) | empty | Any value makes the browser call another origin; Team B has no CORS support, so requests are blocked |

**Check:** `python manage.py udl_check` prints `Base URL: …` and `Consumer: Team B pilot app` [V].

---

## 5. Port conflicts

**Find the owner of a port:**

```sh
lsof -nP -iTCP:<port> -sTCP:LISTEN
```

| Port | Expected owner | Common conflict | Fix |
|---|---|---|---|
| 5433 | Team A PostgreSQL | Another cluster or a Postgres.app instance | Stop that one, or move both `pg_ctl -o "-p …"` and `POSTGRES_PORT` in Team A `.env` (and then `demo.sh` won't match: it expects 5433) |
| 5432 | (unused here) | Homebrew `brew services` PostgreSQL or Docker | Fine to leave, since this setup uses 5433 |
| 8000 | Team A back end | Team B started with plain `runserver` | Restart Team B on `127.0.0.1:8001` |
| 8001 | Team B back end | An old Team B process still running | Stop it (Ctrl-C, or `./demo.sh stop teamb-backend`) |
| 5173 | Team B pilot app | **Team A's Vite**: its default port is 5173 | Start Team A with `--port 5174 --strictPort` |
| 5174 | Team A admin portal | A second Vite dev server | Stop it |

**Notes:**

- `--strictPort` makes Vite fail instead of silently moving to another port. Keep it, because a moved port breaks the proxies and `demo.sh`.
- `demo.sh` never kills a process it didn't start. It reports `port … held by an unrelated process` and leaves it alone.
- `runserver` without `--noreload` has a parent process, so after Ctrl-C check that the port is really free.

---

## 6. PostgreSQL connection failures (Team A)

| Symptom | Cause | Fix |
|---|---|---|
| `pg_isready`: no response | Not started | `LC_ALL=en_US.UTF-8 "$(brew --prefix postgresql@17)/bin/pg_ctl" -D ~/pilot-efb-demo/team-a-local/pgdata -o "-p 5433 -c listen_addresses=127.0.0.1" -l ~/pilot-efb-demo/team-a-local/postgres.log -w start` |
| `pg_ctl` start fails, log says `lock file "postmaster.pid" already exists` | Mac crashed or slept with PostgreSQL running | First check no PostgreSQL process uses that folder (`ps aux \| grep "[p]ostgres -D"`); only then delete `team-a-local/pgdata/postmaster.pid` and start again |
| `password authentication failed for user "udl"` | `.env` password differs from the `initdb` password | Fix `POSTGRES_PASSWORD` in Team A `.env` |
| `database "udl" does not exist` | `createdb` skipped | `PGPASSWORD=… createdb -h 127.0.0.1 -p 5433 -U udl udl` |
| `connection refused … port 5432` | `.env` still has `POSTGRES_PORT=5432` / `localhost` | Set `POSTGRES_HOST=127.0.0.1`, `POSTGRES_PORT=5433` |
| Locale error on start | Shell has an unsupported locale | Prefix commands with `LC_ALL=en_US.UTF-8` |
| `pg_ctl not found in /opt/homebrew/...` (demo.sh) | Intel Mac, where Homebrew lives in `/usr/local` | `export PG_BIN="$(brew --prefix postgresql@17)/bin"` |
| Team B suddenly shows Team A's tables or errors about PostgreSQL | `POSTGRES_*` exported in the Team B terminal: **Team B switches to PostgreSQL whenever `POSTGRES_DB` or `DATABASE_URL` is set** | `unset POSTGRES_DB POSTGRES_USER POSTGRES_PASSWORD POSTGRES_HOST POSTGRES_PORT DATABASE_URL`, then restart Team B. Never `source` Team A's `.env` into a Team B shell |

---

## 7. Missing demonstration data

| Symptom | Cause | Fix |
|---|---|---|
| Team A library empty | `load_samples` not run | `cd ~/pilot-efb-demo/team-a-pilot-dms/backend && .venv/bin/python manage.py load_samples` (without `--reset`) |
| No forms in Team A | `seed_sample_forms` not run, or run before `load_samples` (it then skips: "none of … exists") | Run `load_samples`, then `seed_sample_forms` |
| `udl_check`: `Packages released to this app: 0` | Nothing released to your consumer | Release packages ([setup guide](PILOT-EFB-COMPLETE-LOCAL-SETUP-GUIDE.md) §5) |
| Pilot app library empty | Polling not running, not enabled, or nothing released | Check terminal B2 or `./demo.sh logs teamb-polling`. The first cycle should show `installed` with ids and `"errors": []` [V] |
| FM-S200 missing for P-100 | Correct: P-100 is fleet 1 (SAMPLE-100). Use P-200 | none |
| Old revisions not visible to pilots | Correct: superseded revisions are for A-001 only | Use A-001 |
| You ran `ingest_xml`/`ingest_pdf` *and* connected to Team A | Locally ingested and Team A-installed copies of the same revisions are mixed | For a clean integrated demo: stop Team B, move `backend/db.sqlite3` and `backend/udl_store/` aside (they're your own local files), `migrate`, restart, and let polling install everything |

The setup never needs Team A's `load_samples --reset`, which wipes Team A's documents. Avoid it unless you intend to start over, and then also issue a new token.

---

## 8. Login failures

**Pilot app (P-100, P-200, M-001, A-001)**

| Cause | Fix |
|---|---|
| `backend/auth_data/demo_accounts.json` missing | `cd ~/pilot-efb-demo/pilot-efb/backend && read -rs EFB_DEMO_PASSWORD && export EFB_DEMO_PASSWORD && .venv/bin/python generate_demo_accounts.py; unset EFB_DEMO_PASSWORD` |
| Forgot the password | Delete your own `backend/auth_data/demo_accounts.json` and generate again (the script refuses to overwrite) |
| App built without `VITE_AUTH_MODE=api` (sign-in doesn't reach the server) | Rebuild: `VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npx vite build`, then restart preview |
| Team B back end not on 8001 | Section 5 |
| Testing with `curl` | Team B uses `Authorization: Token <t>` from `POST /api/auth/login/`; `Bearer` is only for Team A's public API |

**Admin portal (priya.nair and others)**

| Cause | Fix |
|---|---|
| Wrong password | It's `UDL_SAMPLE_PASSWORD` from Team A `.env`; after changing it, run `.venv/bin/python manage.py set_sample_passwords` |
| Accounts not listed on the sign-in page | Expected until the invitation code (`UDL_DEMO_INVITE_CODE`) is entered once on that browser; you can also type the user name |
| Repeated failures then refusal | Sign-in is rate-limited. Wait, then retry |
| CSRF error on sign-in | Open the portal at `http://127.0.0.1:5174` (through Vite), not at `:8000` directly |

---

## 9. Revision notifications not appearing

Live, an event arrived and was installed within 16.7 s of release.

| Check | Expected |
|---|---|
| Polling process running with the integration env | Terminal B2, or `./demo.sh status`, shows a cycle line every 30 s |
| Latest cycle | `"new_events": ["<id>:scheduled"]` or `":published"`, then the id in `installed`/`acknowledged` (or `waiting_for_pilot`) |
| Revision **released** to *Team B pilot app*, not just published | Team A **Distribution**: publishing and releasing are separate steps |
| Effective date | Must be later than the document's previous release. Future → "scheduled", today → "published" |
| Pilot can see that manual | P-200 won't see FM-S100 or MEL-S100 alerts |
| Download policy | A **user**-download package waits under **New releases** until the pilot presses **Download** |
| Page open from before the release | Press **Check for updates** or reload |
| `"errors"` in the cycle line | Read the message. Checksum or XSD errors mean the package was refused, and nothing is installed |
| `409 sync_in_progress` on Download | A polling cycle is running. Retry in a minute |

---

## 10. Offline caching and stale service workers

| Symptom | Cause | Fix |
|---|---|---|
| Offline doesn't work at all | Running `npm run dev`: the service worker registers **only in a built app** | `npx vite build` then `npx vite preview --port 5173 --strictPort` |
| No service worker on another address | Browsers allow service workers only on `localhost`, `127.0.0.1` or HTTPS | Use `http://127.0.0.1:5173` |
| Signed in, or saved manuals vanish, after switching between `localhost` and `127.0.0.1` | They're different origins, each with its own storage and service worker | Always use `http://127.0.0.1:5173` |
| "N revisions saved" never appears after sign-in | Known: automatic saving starts on a page load after sign-in | Reload once, or press **Check for updates**; wait (about a minute for P-100's revisions) |
| Old UI after a rebuild or new pull | The previous service worker still controls the page | Chrome DevTools → Application → Service workers → **Unregister**; Application → Storage → **Clear site data**; hard reload (Cmd-Shift-R). Then sign in, reload once, wait for "saved" |
| `./demo.sh status` warns `service worker not served (/sw.js …)` | `dist/` missing or built incorrectly | `./demo.sh stop teamb-frontend && ./demo.sh build && ./demo.sh start` |
| Notes written offline don't sync | Back end started without `EFB_ANNOTATION_SYNC_ENABLED=1` | Restart the back end with the full env block |

To test offline, use DevTools → Network → **Offline**, or stop both back ends. Then reload: saved manuals, PDFs and search keep working.

---

## 11. CORS and network connectivity

- **Same-origin design:**
  - The pilot app calls `/api` on its own origin, and Vite forwards that to `127.0.0.1:8001`.
  - The Team B back end calls Team A **server to server**; the browser never calls Team A.
  - The admin portal proxies `/api`, `/admin` and `/static` to `localhost:8000` the same way.
  - So **there is no CORS configuration on either side, and none is needed**. A CORS error means something is pointed at the wrong origin, usually `VITE_API_BASE_URL` (section 4).
- **Allowed hosts:**
  - Team B's Django accepts only `127.0.0.1`, `localhost` and `testserver`.
  - Team A's defaults are `localhost,127.0.0.1`.
  - So opening either back end by the Mac's LAN IP returns `400 Bad Request (DisallowedHost)`.
- **Other devices (iPad):** both servers bind to `127.0.0.1` only, so other devices can't reach them. Using an iPad needs a different setup (HTTPS, because service workers require it off-localhost) that isn't covered here.
- **System proxies and VPNs:** Python's HTTP client honours `http_proxy`/`HTTP_PROXY`. If you have a proxy set (corporate VPN), local calls may be sent through it. `export NO_PROXY=127.0.0.1,localhost` in the Team B terminals, or unset the proxy variables. This is an assumption: it wasn't seen on the team's machines.
- **macOS firewall prompts:** "Allow incoming connections" for Python or Node can be denied for loopback-only use.
- **Reachability probe from the Team B side:**

  ```sh
  curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8000/api/public/packages/                 # 401 = Team A up, token not sent
  curl -s -o /dev/null -w '%{http_code}\n' -H "Authorization: Bearer $(cat ~/pilot-efb-demo/team-a-local/secrets/team-b-efb.token)" http://127.0.0.1:8000/api/public/forms/   # 200
  ```

  If the first one hangs instead of answering 401, the network path is the problem, not the token.

---

## 12. Demo controller (`demo.sh`) specific

| Message | Meaning and fix |
|---|---|
| `Team A checkout is at 'cdfde4b', expected 23e6090` | Pin Team A: `git -C ~/pilot-efb-demo/team-a-pilot-dms checkout --detach 23e6090` |
| `Team B HEAD … lacks e08cc8a` | Old Team B clone. Clone `main` again |
| `Team B checkout has modified tracked files` | `git -C ~/pilot-efb-demo/pilot-efb status`. Stash or revert your local edits |
| `Team B Python not found: …/backend/.venv/bin/python` | Create the Team B venv at `backend/.venv` in your clone (`python3.14 -m venv .venv && .venv/bin/python -m pip install -r requirements.txt`), or point `DEMO_TEAMB_PY` at yours |
| `Team A checkout (…) is at ''` or Team A Python not found | Team A isn't next to your clone. Move it there, or `export DEMO_TEAMA_DIR=/path/to/team-a-pilot-dms`; check with `./demo.sh paths` |
| `Team B frontend not built` | `./demo.sh build` (port 5173 must be free) |
| `Team B integration database missing` | `cd ~/pilot-efb-demo/pilot-efb/backend && .venv/bin/python manage.py migrate` |
| `… is already running unmanaged (PID …): run ./demo.sh adopt` | You started it by hand. Run `./demo.sh adopt`, or stop it yourself |
| `teamb-polling did not complete a cycle` | `./demo.sh logs teamb-polling`. Usually Team A down or a token problem (sections 2–3) |
| `verify`: `Team A baseline check not available on this machine (known limitation…)` | Expected on a teammate's laptop: there's no Team A baseline capture tool. Use the Team B result; see [demo-control/README.md](demo-control/README.md#known-limitation-team-a-baseline-verification) |
| `verify`: `no Team B baseline yet` | Run `./demo.sh baseline-capture` once while everything runs |
| `verify`: differences you didn't expect | Something changed Team B's data since your capture (a new release installed during a demo is normal). To start fresh, move `team-a-local/demo-control/baseline.json` aside and capture again |

## Still stuck

Collect the output below and share it with the team.

```sh
cd ~/pilot-efb-demo/pilot-efb/docs/integrated-setup/demo-control && ./demo.sh paths && ./demo.sh status   # or the health check at the top
git -C ~/pilot-efb-demo/pilot-efb log --oneline -1
git -C ~/pilot-efb-demo/team-a-pilot-dms log --oneline -1
tail -n 40 ~/pilot-efb-demo/team-a-local/demo-control/logs/teamb-backend.log   # or the terminal output
```

**Before sharing:** check that the output contains no password, invitation code or token. Logs are designed not to contain them.
