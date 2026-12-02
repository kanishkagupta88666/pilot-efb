# Integrated setup: Team A + Pilot EFB on your laptop

Everything needed to run the full integrated system locally:

- **Team A:** United Document Library (admin portal).
- **Team B:** Pilot EFB (pilot app), connected for publication alerts, package delivery, delivery acknowledgments and forms.

All data and accounts are synthetic.

## Start here

| If you… | Read |
|---|---|
| Already run Team B locally and want to add Team A | [Quick start, Path 1](PILOT-EFB-QUICK-START.md#path-1-you-already-run-team-b-locally-about-10-minutes) |
| Have a fresh laptop | [Quick start, Path 2](PILOT-EFB-QUICK-START.md#path-2-fresh-laptop-about-15-minutes) |
| Want every step explained, with what was verified | [Complete local setup guide](PILOT-EFB-COMPLETE-LOCAL-SETUP-GUIDE.md) |
| See an error, or Forms says "not available" | [Troubleshooting guide](PILOT-EFB-TROUBLESHOOTING-GUIDE.md) |
| Want to start, check and stop everything with one command | [Demo controller](demo-control/README.md) |
| Need the announcement text for the team | [Slack message](PILOT-EFB-TEAM-B-SLACK-MESSAGE.md) |

## Versions

| | Repository | Branch | Verified commit |
|---|---|---|---|
| Team B | https://github.com/kanishkagupta88666/pilot-efb | `main` | `65eab9b93975a465f7d66d4667d67a62ee9ab958` (later `main` commits are fine) |
| Team A | <Team A repository URL (private; ask Team A)> (private; Team B members have read access) | `add/fixes` | **`23e6090df07437d0ac878bf98a684ccc9afba016`**, pinned |

About the Team A version:

- **Live run:** `23e6090` passed all 14 live acceptance tests on 30 November 2026.
- **Newer heads:** `add/fixes` (now `cdfde4b`) and Team A's `main` (now `2e1d481`) differ from it only by a logo change in the admin portal. The controller still requires exactly `23e6090`.
- **Branch to avoid:** don't use `feature/follow-ups`, which has no forms API.

## Ports

| Service | Address |
|---|---|
| Team A PostgreSQL 17 | 127.0.0.1:5433 |
| Team A back end | http://127.0.0.1:8000 |
| Team A admin portal | http://127.0.0.1:5174 |
| Team B back end | http://127.0.0.1:8001 |
| Team B polling (`udl_sync --loop`) | no port |
| Team B pilot app (built, `vite preview`) | http://127.0.0.1:5173 |

## The one thing to remember

Team B's back end connects to Team A **only** when its process is started with:

- `UDL_INTEGRATION_ENABLED=1`
- `UDL_BASE_URL=http://127.0.0.1:8000`
- `UDL_EFB_TOKEN` (your own token, read from a mode-600 file)

Team B doesn't read `.env` files. Without these variables, Forms shows **"Forms are not available on this server."** The controller sets them for you.

## Security

- **Choose your own local secrets:** each person picks their own passwords and issues their own Team A token, on their own laptop.
- **Never share them:** never put a token, password, `.env` file or database in Slack, a commit or a screenshot.
- **Controller state stays out of Git:** logs, PIDs and baselines go to `team-a-local/demo-control/`, outside the repository.

## Known limitations

- **`./demo.sh verify` and Team A:** it can't check Team A's data on a teammate's laptop. There's no Team A baseline capture tool, so it checks Team B only. See [demo-control/README.md](demo-control/README.md#known-limitation-team-a-baseline-verification).
- **Operating system:** `demo.sh` is macOS only. Elsewhere, use the [manual startup](PILOT-EFB-QUICK-START.md#option-2-by-hand-in-six-terminals-fallback).
