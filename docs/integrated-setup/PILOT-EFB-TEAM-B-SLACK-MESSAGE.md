# Slack message for Team B

Copy the text below the line into Slack.

---

*Run the full integrated app (Team A + Pilot EFB) on your laptop*

Everything is in our repo: https://github.com/kanishkagupta88666/pilot-efb/tree/main/docs/integrated-setup
Start with the quick start: https://github.com/kanishkagupta88666/pilot-efb/blob/main/docs/integrated-setup/PILOT-EFB-QUICK-START.md

*Why Forms says "Forms are not available on this server":* the Pilot EFB back end was started without `UDL_INTEGRATION_ENABLED=1`. Forms also need Team A running locally with your own token. The code is fine.

*Steps (macOS):*
1. *Already run Team B?* Follow Path 1: update `main`, move your standalone database aside, migrate, build. Otherwise follow Path 2.
2. Clone Team A (`manojkmohan5/Pilot-DMS`, pinned to `23e6090`) *next to* your Team B clone.
3. Set up PostgreSQL 17 on 5433, `load_samples`, `seed_sample_forms`, create your own token in a 600 file, and release the manuals to it.
4. Start everything: `cd docs/integrated-setup/demo-control && ./demo.sh start`. Then `./demo.sh status`, `./demo.sh verify` and `./demo.sh stop`. There's a six-terminal fallback in the quick start.
5. Check: sign in at http://127.0.0.1:5173 as P-100 and open Forms. You should see two forms. Send one, then find it in the admin portal (http://127.0.0.1:5174) as alex.rivera.

*Rules:* choose your own local passwords. Never paste a token or password in Slack or Git. Problems: see `PILOT-EFB-TROUBLESHOOTING-GUIDE.md` in the same folder.
