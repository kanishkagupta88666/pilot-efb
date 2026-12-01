#!/bin/bash
# Integrated demonstration control: Team A (United Document Library) + Team B (Pilot EFB). macOS only.
# Lives in the Team B repository at docs/integrated-setup/demo-control/. Contains no credentials.
#
#   ./demo.sh paths      show the folders, files and ports this script will use (read-only)
#   ./demo.sh start      start whatever is not running (never resets or reseeds anything)
#   ./demo.sh status     state, PID and health of every service
#   ./demo.sh stop       graceful shutdown of the services this script manages (--keep-db: leave PostgreSQL)
#   ./demo.sh verify     compare data with your preservation baseline (read-only); see README.md
#   ./demo.sh adopt      take over services already running (started by hand), after verifying them
#   ./demo.sh build      rebuild the Team B frontend (first time, and after a code change)
#   ./demo.sh restart NAME  restart one service only (others untouched)
#   ./demo.sh stop NAME     stop one service only
#   ./demo.sh logs NAME  follow one service log (postgres, teama-backend, teama-frontend,
#                        teamb-backend, teamb-polling, teamb-frontend)
#
# Safety rules built in:
#   - A process is only ever signalled if its PID is in this script's run/ folder AND its
#     working directory and command line still match the expected service.
#   - A port held by anything else is reported, never killed.
#   - No migrate, load_samples, seed or ingest command is ever run.
#   - The consumer token is read from a 0600 file into the polling and backend processes only;
#     it is never printed or written anywhere.

set -u
HERE="$(cd "$(dirname "$0")" && pwd -P)"
phys() { (cd "$1" 2>/dev/null && pwd -P) || printf '%s\n' "$1"; }

# ---- Locations. Defaults assume this layout (any parent folder name works):
#   <workspace>/<your pilot-efb clone>/docs/integrated-setup/demo-control/demo.sh   (this file)
#   <workspace>/team-a-pilot-dms/      Team A repository
#   <workspace>/team-a-local/          pgdata/, secrets/team-b-efb.token, demo-control/ (state)
# Override any of them with the DEMO_* variables below.
TEAMB="$(phys "${DEMO_TEAMB_DIR:-$HERE/../../..}")"
WORKSPACE="$(phys "${DEMO_WORKSPACE:-$TEAMB/..}")"
TEAMA="$(phys "${DEMO_TEAMA_DIR:-$WORKSPACE/team-a-pilot-dms}")"
TEAMA_LOCAL="$(phys "${DEMO_TEAMA_LOCAL:-$WORKSPACE/team-a-local}")"
TEAMB_PY="${DEMO_TEAMB_PY:-$TEAMB/backend/.venv/bin/python}"
TEAMA_PY="${DEMO_TEAMA_PY:-$TEAMA/backend/.venv/bin/python}"
PGDATA_DIR="${DEMO_PGDATA:-$TEAMA_LOCAL/pgdata}"
TOKEN_FILE="${DEMO_TOKEN_FILE:-$TEAMA_LOCAL/secrets/team-b-efb.token}"
if [ -z "${PG_BIN:-}" ]; then
  if command -v brew >/dev/null 2>&1 && [ -d "$(brew --prefix postgresql@17 2>/dev/null)/bin" ]; then
    PG_BIN="$(brew --prefix postgresql@17)/bin"
  else PG_BIN="/opt/homebrew/opt/postgresql@17/bin"; fi
fi
# Logs, PIDs and the Team B baseline live outside the repository.
STATE="${DEMO_STATE:-$TEAMA_LOCAL/demo-control}"
RUN="$STATE/run"
LOGS="$STATE/logs"
BASELINE_FILE="$STATE/baseline.json"

# ---- Ports
PG_PORT="${DEMO_PG_PORT:-5433}"
TEAMA_PORT="${DEMO_TEAMA_PORT:-8000}"
TEAMA_UI_PORT="${DEMO_TEAMA_UI_PORT:-5174}"
TEAMB_PORT="${DEMO_TEAMB_PORT:-8001}"
TEAMB_UI_PORT="${DEMO_TEAMB_UI_PORT:-5173}"

# ---- Verified versions
TEAMA_COMMIT="${DEMO_TEAMA_COMMIT:-23e6090}"   # Pilot-DMS add/fixes, passed the 14 live acceptance tests
TEAMB_REQUIRED="e08cc8a 58c5a00"               # both integration fixes must be in Team B's HEAD

# ---- Service table: name|working directory (for the cwd check)|port|match1|match2|health URL
SERVICES="
teama-backend|$TEAMA/backend|$TEAMA_PORT|manage.py runserver|127.0.0.1:$TEAMA_PORT|http://127.0.0.1:$TEAMA_PORT/api/schema/
teama-frontend|$TEAMA/frontend|$TEAMA_UI_PORT|vite|$TEAMA_UI_PORT|http://127.0.0.1:$TEAMA_UI_PORT/
teamb-backend|$TEAMB/backend|$TEAMB_PORT|manage.py runserver|127.0.0.1:$TEAMB_PORT|http://127.0.0.1:$TEAMB_PORT/api/health/
teamb-polling|$TEAMB/backend|-|manage.py udl_sync|--loop|-
teamb-frontend|$TEAMB/frontend|$TEAMB_UI_PORT|vite preview|$TEAMB_UI_PORT|http://127.0.0.1:$TEAMB_UI_PORT/api/health/
"
START_ORDER="teama-backend teama-frontend teamb-backend teamb-polling teamb-frontend"
STOP_ORDER="teamb-polling teamb-frontend teamb-backend teama-frontend teama-backend"

umask 077

say()  { printf '%s\n' "$*"; }
ok()   { printf '  [ok]   %s\n' "$*"; }
warn() { printf '  [warn] %s\n' "$*"; }
fail() { printf '  [FAIL] %s\n' "$*"; }

field() { # field NAME INDEX
  printf '%s\n' "$SERVICES" | awk -F'|' -v n="$1" -v i="$2" '$1==n {print $i}'
}

pid_cwd() { lsof -a -p "$1" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p'; }
pid_cmd() { ps -o command= -p "$1" 2>/dev/null; }
alive()   { kill -0 "$1" 2>/dev/null; }

# Does PID belong to service NAME? (same working directory and both command fragments)
matches() {
  local pid="$1" name="$2" cwd cmd
  alive "$pid" || return 1
  cwd="$(pid_cwd "$pid")"; cmd="$(pid_cmd "$pid")"
  [ "$cwd" = "$(field "$name" 2)" ] || return 1
  case "$cmd" in *"$(field "$name" 4)"*) ;; *) return 1 ;; esac
  case "$cmd" in *"$(field "$name" 5)"*) ;; *) return 1 ;; esac
  return 0
}

managed_pids() { # live, verified PIDs recorded for NAME
  local name="$1" pid
  [ -f "$RUN/$name.pid" ] || return 0
  while read -r pid; do
    [ -n "$pid" ] && matches "$pid" "$name" && printf '%s\n' "$pid"
  done < "$RUN/$name.pid"
}

listener() { lsof -nP -tiTCP:"$1" -sTCP:LISTEN 2>/dev/null | head -1; }

http_code() { curl -s -o /dev/null -m 5 -w '%{http_code}' "$1" 2>/dev/null; }

wait_http() { # URL SECONDS
  local i=0 code
  while [ $i -lt "$2" ]; do
    code="$(http_code "$1")"; [ "$code" = "200" ] && return 0
    sleep 1; i=$((i + 1))
  done
  return 1
}

# ---------------------------------------------------------------- checks
check_versions() {
  local head c rc=0
  head="$(git -C "$TEAMA" rev-parse --short=7 HEAD 2>/dev/null)"
  if [ "$head" = "$TEAMA_COMMIT" ]; then ok "Team A checkout at $TEAMA_COMMIT (add/fixes)"
  else fail "Team A checkout ($TEAMA) is at '$head', expected $TEAMA_COMMIT"; rc=1; fi
  head="$(git -C "$TEAMB" rev-parse --short=7 HEAD 2>/dev/null)"
  for c in $TEAMB_REQUIRED; do
    git -C "$TEAMB" merge-base --is-ancestor "$c" HEAD 2>/dev/null || { fail "Team B HEAD '$head' ($TEAMB) lacks $c"; rc=1; }
  done
  [ $rc -eq 0 ] && ok "Team B checkout at $head (includes $TEAMB_REQUIRED)"
  if [ -n "$(git -C "$TEAMB" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
    fail "Team B checkout has modified tracked files"; rc=1
  fi
  return $rc
}

check_prereqs() {
  local rc=0 mode
  [ -x "$TEAMB_PY" ] || { fail "Team B Python not found: $TEAMB_PY"; rc=1; }
  [ -x "$TEAMA_PY" ] || { fail "Team A Python not found: $TEAMA_PY"; rc=1; }
  [ -x "$PG_BIN/pg_ctl" ] || { fail "pg_ctl not found in $PG_BIN (set PG_BIN)"; rc=1; }
  [ -d "$PGDATA_DIR" ] || { fail "Team A PostgreSQL data folder missing: $PGDATA_DIR"; rc=1; }
  [ -f "$TEAMA/backend/.env" ] || { fail "Team A backend/.env missing"; rc=1; }
  if [ -s "$TOKEN_FILE" ]; then
    mode="$(stat -f '%Lp' "$TOKEN_FILE")"
    [ "$mode" = "600" ] || { fail "token file must be mode 600 (is $mode): $TOKEN_FILE"; rc=1; }
  else
    fail "consumer token file missing or empty: $TOKEN_FILE"; rc=1
  fi
  [ -f "$TEAMB/frontend/dist/index.html" ] || { fail "Team B frontend not built: run ./demo.sh build"; rc=1; }
  [ -f "$TEAMB/backend/db.sqlite3" ] || { fail "Team B integration database missing: $TEAMB/backend/db.sqlite3 (run manage.py migrate)"; rc=1; }
  [ -f "$TEAMB/backend/auth_data/demo_accounts.json" ] || { fail "Team B demo accounts missing (run generate_demo_accounts.py)"; rc=1; }
  return $rc
}

ensure_state() { mkdir -p "$RUN" "$LOGS"; }

# ---------------------------------------------------------------- postgres
# Only ever through pg_ctl and this data folder. Other PostgreSQL servers on this Mac are never touched.
pg_up() { "$PG_BIN/pg_isready" -q -h 127.0.0.1 -p "$PG_PORT" 2>/dev/null; }

start_postgres() {
  if pg_up; then ok "postgres already accepting connections on $PG_PORT"; return 0; fi
  if [ -n "$(listener "$PG_PORT")" ]; then fail "port $PG_PORT held by PID $(listener "$PG_PORT"), not this cluster; not touching it"; return 1; fi
  printf '\n=== %s start ===\n' "$(date '+%F %T')" >> "$LOGS/postgres.log"
  LC_ALL=en_US.UTF-8 "$PG_BIN/pg_ctl" -D "$PGDATA_DIR" -o "-p $PG_PORT -c listen_addresses=127.0.0.1" \
    -l "$LOGS/postgres.log" -w -t 60 start >/dev/null 2>&1
  if pg_up; then ok "postgres started on $PG_PORT (PID $(head -1 "$PGDATA_DIR/postmaster.pid"))"
  else fail "postgres did not start; see $LOGS/postgres.log"; return 1; fi
}

stop_postgres() {
  if ! pg_up && [ ! -f "$PGDATA_DIR/postmaster.pid" ]; then ok "postgres not running"; return 0; fi
  LC_ALL=en_US.UTF-8 "$PG_BIN/pg_ctl" -D "$PGDATA_DIR" -m fast -w -t 60 stop >/dev/null 2>&1 \
    && ok "postgres stopped (data kept)" || fail "postgres stop failed; see $LOGS/postgres.log"
}

# ---------------------------------------------------------------- app services
# Start a command fully detached: its own session (no controlling terminal, so no SIGHUP or
# terminal reads when the launching Terminal closes), stdin from /dev/null, ignoring SIGHUP.
# macOS has no setsid(1); perl's POSIX::setsid is part of the base system.
DETACH="/usr/bin/perl -MPOSIX -e POSIX::setsid()>=0||die(\"setsid:\$!\");exec(@ARGV)||die(\"exec:\$!\") --"

launch() { # NAME -> starts the process, records its PID
  local name="$1" log="$LOGS/$1.log" pid
  printf '\n=== %s start ===\n' "$(date '+%F %T')" >> "$log"
  case "$name" in
    teama-backend)
      # Clean environment: Team A reads backend/.env, and an exported shell variable would override it.
      ( cd "$TEAMA/backend" && exec nohup $DETACH env -i HOME="$HOME" PATH="$PATH" LANG="${LANG:-en_US.UTF-8}" \
          "$TEAMA_PY" manage.py runserver "127.0.0.1:$TEAMA_PORT" --noreload ) < /dev/null >> "$log" 2>&1 & pid=$! ;;
    teama-frontend)
      ( cd "$TEAMA/frontend" && exec nohup $DETACH env -i HOME="$HOME" PATH="$PATH" LANG="${LANG:-en_US.UTF-8}" \
          ./node_modules/.bin/vite --host 127.0.0.1 --port "$TEAMA_UI_PORT" --strictPort ) < /dev/null >> "$log" 2>&1 & pid=$! ;;
    teamb-backend|teamb-polling)
      local token args
      token="$(cat "$TOKEN_FILE")"
      if [ "$name" = teamb-backend ]; then args="manage.py runserver 127.0.0.1:$TEAMB_PORT --noreload"
      else args="-u manage.py udl_sync --loop"; fi
      ( cd "$TEAMB/backend" && exec nohup $DETACH env -i HOME="$HOME" PATH="$PATH" LANG="${LANG:-en_US.UTF-8}" \
          UDL_INTEGRATION_ENABLED=1 UDL_BASE_URL="http://127.0.0.1:$TEAMA_PORT" UDL_POLL_INTERVAL=30 \
          UDL_EFB_TOKEN="$token" EFB_ANNOTATION_SYNC_ENABLED=1 EFB_DEVICE_AUDIT_ENABLED=1 \
          "$TEAMB_PY" $args ) < /dev/null >> "$log" 2>&1 & pid=$!
      token="" ;;
    teamb-frontend)
      ( cd "$TEAMB/frontend" && exec nohup $DETACH env -i HOME="$HOME" PATH="$PATH" LANG="${LANG:-en_US.UTF-8}" \
          API_PROXY_TARGET="http://127.0.0.1:$TEAMB_PORT" \
          ./node_modules/.bin/vite preview --host 127.0.0.1 --port "$TEAMB_UI_PORT" --strictPort ) < /dev/null >> "$log" 2>&1 & pid=$! ;;
  esac
  printf '%s\n' "$pid" > "$RUN/$name.pid"
}

start_service() {
  local name="$1" port url pids holder i
  port="$(field "$name" 3)"; url="$(field "$name" 6)"
  pids="$(managed_pids "$name")"
  if [ -n "$pids" ]; then ok "$name already running (PID $(echo $pids))"; return 0; fi
  if [ "$port" != "-" ]; then
    holder="$(listener "$port")"
    if [ -n "$holder" ]; then
      if matches "$holder" "$name"; then fail "$name is already running unmanaged (PID $holder): run ./demo.sh adopt"
      else fail "port $port is held by an unrelated process (PID $holder: $(pid_cmd "$holder" | cut -c1-80)); not touching it"; fi
      return 1
    fi
  else
    for i in $(pgrep -f "manage.py udl_sync --loop" 2>/dev/null); do
      if matches "$i" "$name"; then fail "$name is already running unmanaged (PID $i): run ./demo.sh adopt"; return 1; fi
    done
  fi
  launch "$name"
  if [ "$url" != "-" ]; then
    if wait_http "$url" 60; then ok "$name started (PID $(cat "$RUN/$name.pid"), $url -> 200)"
    else fail "$name did not become healthy; see $LOGS/$name.log"; return 1; fi
  else
    i=0; while [ $i -lt 45 ]; do
      tail -n 3 "$LOGS/$name.log" | grep -q '"offered"' && break; sleep 1; i=$((i + 1))
    done
    if managed_pids "$name" >/dev/null && tail -n 3 "$LOGS/$name.log" | grep -q '"offered"'; then
      ok "$name started (PID $(cat "$RUN/$name.pid")); first cycle: $(poll_summary)"
    else fail "$name did not complete a cycle; see $LOGS/$name.log"; return 1; fi
  fi
}

stop_service() {
  local name="$1" pids pid i
  pids="$(managed_pids "$name")"
  if [ -z "$pids" ]; then
    rm -f "$RUN/$name.pid"
    local port holder; port="$(field "$name" 3)"
    holder=""; [ "$port" != "-" ] && holder="$(listener "$port")"
    if [ -n "$holder" ]; then warn "$name: not managed by this script; port $port still held by PID $holder (left alone)"
    else ok "$name not running"; fi
    return 0
  fi
  for pid in $pids; do kill -TERM "$pid" 2>/dev/null; done
  i=0; while [ $i -lt 15 ]; do
    pids="$(for pid in $pids; do alive "$pid" && echo "$pid"; done)"
    [ -z "$pids" ] && break; sleep 1; i=$((i + 1))
  done
  for pid in $pids; do matches "$pid" "$name" && kill -KILL "$pid" 2>/dev/null; done
  rm -f "$RUN/$name.pid"
  ok "$name stopped"
}

adopt_service() {
  local name="$1" port found="" pid parent
  port="$(field "$name" 3)"
  if [ "$port" != "-" ]; then
    pid="$(listener "$port")"
    [ -n "$pid" ] && matches "$pid" "$name" && found="$pid"
    # A runserver autoreloader parent or an "npm exec" wrapper is part of the same service.
    if [ -n "$found" ]; then
      parent="$(ps -o ppid= -p "$found" | tr -d ' ')"
      [ -n "$parent" ] && [ "$parent" != 1 ] && matches "$parent" "$name" && found="$parent
$found"
    fi
  else
    for pid in $(pgrep -f "manage.py udl_sync --loop" 2>/dev/null); do
      matches "$pid" "$name" && found="$found
$pid"
    done
  fi
  found="$(printf '%s\n' "$found" | sed '/^$/d')"
  if [ -n "$found" ]; then printf '%s\n' "$found" > "$RUN/$name.pid"; ok "$name adopted (PID $(echo $found))"
  elif [ -n "$(managed_pids "$name")" ]; then ok "$name already managed"
  else warn "$name: nothing matching is running"; fi
}

poll_summary() {
  tail -n 20 "$LOGS/teamb-polling.log" 2>/dev/null | grep '"offered"' | tail -1 | "$TEAMB_PY" -c '
import json, sys
line = sys.stdin.read().strip()
if not line: print("no cycle yet"); sys.exit()
d = json.loads(line)
print("offered %d, installed %s, acknowledged %s, waiting %s, errors %s" % (len(d["offered"]), d["installed"], d["acknowledged"], d["waiting_for_pilot"], d["errors"] or "none"))' 2>/dev/null
}

# ---------------------------------------------------------------- commands
cmd_paths() {
  say "Folders and files (override with DEMO_* variables; see README.md)"
  say "  Team B repository   $TEAMB"
  say "  Team A repository   $TEAMA"
  say "  Team A local data   $TEAMA_LOCAL"
  say "  PostgreSQL data     $PGDATA_DIR"
  say "  Token file          $TOKEN_FILE  ($( [ -s "$TOKEN_FILE" ] && echo "present, mode $(stat -f '%Lp' "$TOKEN_FILE")" || echo missing))"
  say "  Team B Python       $TEAMB_PY"
  say "  Team A Python       $TEAMA_PY"
  say "  PG_BIN              $PG_BIN"
  say "  Logs, PIDs, baseline $STATE"
  say "Ports: postgres $PG_PORT, Team A $TEAMA_PORT / $TEAMA_UI_PORT, Team B $TEAMB_PORT / $TEAMB_UI_PORT"
}

cmd_start() {
  ensure_state
  say "Checks"; check_versions && check_prereqs || { say "Not starting: fix the items above."; exit 1; }
  say "Starting (order: postgres, Team A, Team B)"
  start_postgres || exit 1
  local name rc=0
  for name in $START_ORDER; do start_service "$name" || rc=1; done
  say ""; cmd_status
  exit $rc
}

cmd_stop() {
  ensure_state
  say "Stopping (order: polling, Team B, Team A, postgres)"
  local name
  for name in $STOP_ORDER; do stop_service "$name"; done
  if [ "${1:-}" = "--keep-db" ]; then ok "postgres left running (--keep-db)"; else stop_postgres; fi
}

cmd_status() {
  ensure_state
  local name port url pids holder code i
  say "Versions"; check_versions >/dev/null 2>&1 && ok "Team A $TEAMA_COMMIT, Team B $(git -C "$TEAMB" rev-parse --short=7 HEAD)" || check_versions
  say "Services"
  if pg_up; then ok "$(printf '%-17s %-5s PID %s  accepting connections' postgres "$PG_PORT" "$(head -1 "$PGDATA_DIR/postmaster.pid" 2>/dev/null)")"
  else fail "$(printf '%-17s %-5s not accepting connections' postgres "$PG_PORT")"; fi
  for name in $START_ORDER; do
    port="$(field "$name" 3)"; url="$(field "$name" 6)"; pids="$(managed_pids "$name")"
    if [ -n "$pids" ]; then
      if [ "$url" != "-" ]; then code="$(http_code "$url")"
        [ "$code" = 200 ] && ok "$(printf '%-17s %-5s PID %-12s health 200' "$name" "$port" "$(echo $pids)")" \
                          || fail "$(printf '%-17s %-5s PID %-12s health %s' "$name" "$port" "$(echo $pids)" "$code")"
      else ok "$(printf '%-17s %-5s PID %-12s %s' "$name" "" "$(echo $pids)" "$(poll_summary)")"; fi
    else
      holder=""
      if [ "$port" != "-" ]; then holder="$(listener "$port")"
      else for i in $(pgrep -f "manage.py udl_sync --loop" 2>/dev/null); do matches "$i" "$name" && holder="$i"; done; fi
      if [ -n "$holder" ] && matches "$holder" "$name"; then warn "$(printf '%-17s %-5s running but NOT managed (PID %s): ./demo.sh adopt' "$name" "$port" "$holder")"
      elif [ -n "$holder" ]; then fail "$(printf '%-17s %-5s port held by an UNRELATED process (PID %s); not touched' "$name" "$port" "$holder")"
      else fail "$(printf '%-17s %-5s not running' "$name" "$port")"; fi
    fi
  done
  code="$(http_code "http://127.0.0.1:$TEAMB_UI_PORT/sw.js")"
  [ "$code" = 200 ] && ok "service worker served by the built app (/sw.js 200)" || warn "service worker not served (/sw.js $code)"
  say "Logs: $LOGS/<service>.log   PIDs: $RUN/<service>.pid"
}

cmd_adopt() {
  ensure_state
  say "Adopting running services (verified by working directory and command line)"
  local name; for name in $START_ORDER; do adopt_service "$name"; done
  pg_up && ok "postgres is managed through pg_ctl and its data folder (nothing to adopt)"
}

cmd_build() {
  ensure_state
  if [ -n "$(managed_pids teamb-frontend)" ] || [ -n "$(listener "$TEAMB_UI_PORT")" ]; then
    say "Stop the Team B frontend first (port $TEAMB_UI_PORT is in use)."; exit 1; fi
  check_versions || exit 1
  [ -x "$TEAMB/frontend/node_modules/.bin/vite" ] || { fail "run npm ci in $TEAMB/frontend first"; exit 1; }
  ( cd "$TEAMB/frontend" && env VITE_AUTH_MODE=api VITE_DATA_SOURCE=api ./node_modules/.bin/vite build ) >> "$LOGS/teamb-frontend-build.log" 2>&1 \
    && { git -C "$TEAMB" rev-parse --short=7 HEAD > "$RUN/teamb-dist.commit"; ok "Team B frontend built from $(cat "$RUN/teamb-dist.commit")"; } \
    || { fail "build failed; see $LOGS/teamb-frontend-build.log"; exit 1; }
}

baseline() { # baseline.py capture|verify, with a clean environment
  env -i HOME="$HOME" PATH="$PATH" DEMO_TEAMB_BACKEND="$TEAMB/backend" DEMO_TOKEN_FILE="$TOKEN_FILE" \
    DEMO_BASELINE="$BASELINE_FILE" DEMO_TEAMA_URL="http://127.0.0.1:$TEAMA_PORT" \
    "$TEAMB_PY" "$HERE/baseline.py" "$1" 2>&1 | grep -v "objects imported" | sed 's/^/  /'
  return "${PIPESTATUS[0]}"
}

cmd_verify() { # read-only comparison with the preservation baselines
  ensure_state
  local rc=0
  say "Team B baseline ($BASELINE_FILE)"
  if [ ! -f "$BASELINE_FILE" ]; then
    warn "no Team B baseline yet; capture one while everything runs: ./demo.sh baseline-capture"; rc=1
  else baseline verify || rc=1; fi
  say "Team A baseline ($TEAMA_LOCAL/team-a-baseline.json)"
  # Known limitation: there is no capture tool for the Team A baseline in this repository.
  # The check runs only where a verify script and its baseline already exist (the original demo laptop).
  if [ -f "$TEAMA_LOCAL/verify-team-a-baseline.py" ] && [ -f "$TEAMA_LOCAL/team-a-baseline.json" ]; then
    ( cd "$TEAMA/backend" && env -i HOME="$HOME" PATH="$PATH" LANG="${LANG:-en_US.UTF-8}" "$TEAMA_PY" manage.py shell \
        < "$TEAMA_LOCAL/verify-team-a-baseline.py" 2>&1 ) | grep -v "objects imported" | sed 's/^/  /' | tee "$RUN/.teama-verify"
    grep -q "TEAM A BASELINE: OK" "$RUN/.teama-verify" || rc=1; rm -f "$RUN/.teama-verify"
  else warn "Team A baseline check not available on this machine (known limitation, see README.md); Team B result above stands"; fi
  exit $rc
}

case "${1:-}" in
  paths)  cmd_paths ;;
  start)  cmd_start ;;
  stop)   shift
          case " $START_ORDER " in
            *" ${1:-none} "*) ensure_state; stop_service "$1" ;;   # one service only: ./demo.sh stop <name>
            *) cmd_stop "${1:-}" ;;
          esac ;;
  status) cmd_status ;;
  adopt)  cmd_adopt ;;
  build)  cmd_build ;;
  verify) cmd_verify ;;
  baseline-capture) ensure_state; say "Capturing the Team B baseline (read-only; refuses to overwrite)"; baseline capture; exit $? ;;
  restart) # one service only: ./demo.sh restart <name>
    case " $START_ORDER " in *" ${2:-} "*) ;; *) say "usage: ./demo.sh restart <$(echo $START_ORDER | tr ' ' '|')>"; exit 2 ;; esac
    ensure_state
    check_versions >/dev/null && check_prereqs >/dev/null || { check_versions; check_prereqs; exit 1; }
    stop_service "$2"; start_service "$2"; exit $? ;;
  logs)   [ -n "${2:-}" ] && exec tail -f "$LOGS/$2.log" || say "usage: ./demo.sh logs <service>" ;;
  *) sed -n '2,16p' "$0"; say "   ./demo.sh baseline-capture   capture your own Team B baseline (once, while running)"; exit 2 ;;
esac
