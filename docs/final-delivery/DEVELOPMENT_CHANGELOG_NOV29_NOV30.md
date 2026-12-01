# Pilot EFB — Development Change Log, 29–30 November 2026 (public version)

**For:** project managers, senior managers and consultants. Written in plain language; technical references are kept so every statement can be traced.
**Reporting window:** 29 November 2026, 00:00 to 30 November 2026, 20:10 CST (the feature freeze). All times are **Central Standard Time (CST)**.
**Evidence:**
- Git history and pull requests on GitHub (`kanishkagupta88666/pilot-efb`);
- the live acceptance runbook;
- pull request descriptions;
- the local service status and data checks;
- measurements taken during the final UI review;
- internal tracking records (not published).

Times are the commit times recorded in Git. Some work done late on 29 November was committed after midnight, so it appears under 30 November.

---

## 1. Starting position (29 November)

**Already built, but spread across separate branches:**

| Area | Where it lived | Owner |
|---|---|---|
| XML pipeline, REST API, deep links, PostgreSQL option | `main` and `feature/postgresql-support` | Technical lead |
| Offline use, PDF controls, search, annotation sync, comparison | `Hriday`, `Hriday-offline` | Consultant |
| Library and reader redesign, checklists, alerts, offline messages, dark mode | `Sakshi`, `TEST-UI-backend`, `sakshi-final-ui` (carried in `Hriday-offline`) | Consultant |
| Sign-in screens and session handling | `sign-in-frontend` | Consultant |
| Back-end sign-in: accounts, tokens, login | `feature/backend-auth` | Consultant |
| Team A connection (adapter, importer) | `feature/team-a-integration` | Technical lead |

**Not yet merged:** almost all of the above. `main` was at `b9fb976`, only about a quarter of the planned prototype.

**Not verified:**
- the combined application had never been tested as a whole;
- nothing had been tested against Team A's real system;
- there was no physical iPad test.

**Missing from the Team A integration:**
- fleet rules on new manuals;
- forms;
- marking updates;
- protection against two syncs running at once;
- the 14 formal acceptance tests, none of which had been run.

---

## 2. Chronological development log

| Date / time (CST) | What we changed | Why | How it helped | How we verified it | Commit / PR / evidence | Status |
|---|---|---|---|---|---|---|
| 29 Nov, 23:52 | Merged all consultant work (`Hriday-offline`, which carries the other consultant branches) into one integration branch | One application instead of many branches | Everyone's work in one place, with original authors kept | Back-end and browser suites | `ed1f163` | Done |
| 29 Nov, 23:54 | Merged the PostgreSQL option and the Team A guide update | Production-style database; the latest spec | Runs on SQLite or PostgreSQL | CI on both databases | `2928398`, `758dada`, `6fa492f` | Done |
| 30 Nov, 00:04–00:09 | Added Team A's release package importer and merged the Team A adapter | Receive manuals from Team A | Packages can be installed | Mocked tests | `4685f57`, `bf7b133`, `feeb6ed` | Done |
| 00:07 | Server-side fleet, history and overlap rules | Pilots must see only their fleet's manuals | Security enforced on the server, not the screen | `test_access.py` | `e03ba28` | Done |
| 00:07 | Clear the previous account's saved manuals at sign-in | Shared iPads | No data leaks between pilots | Browser tests | `bd2ef6f` | Done |
| 00:11 | Fleet rules for Team A integration screens; offline status in Chicago time | Consistency | Same answer online and offline | Unit tests | `f69ab73`, `b1869da` | Done |
| 00:13 | Record which fleet each new Team A manual is for | New manuals had no fleet information | New manuals reach only the right pilots | Tests | `fd8058d` | Done |
| 00:14–00:23 | Integration tracker, startup steps, verification fixes, test results in README | Traceability | Others can run it | Team independent run at `4bafcc8`: 372 back end, 124 unit, 38 Playwright | `48775d4`, `4bafcc8`, `6b4cc91`, `42ee515`, `0226189` | Done |
| 00:39 | Closed Team A acceptance gaps; acknowledgment retry rules | Spec conformance | Permanent refusals are not retried | Tests | `24beefe` | Done |
| 00:43 | Notes private to each account; show Team A releases, labels and SSI | Privacy; spec | Pilots see release alerts | Tests | `7fd7d67` | Done |
| 01:04 | Emergency reading after session expiry; orphaned notes; SQLite locking; signed-in browser tests | Safety and reliability | Saved manuals readable even if the session expires | New signed-in suite | `a53b260` | Done |
| 01:10–01:18 | Same metadata order on both databases; front-end checks in CI; reader acknowledgment proposal; port 5173; superseded-revision changes for pilots; docs | Database compatibility; CI coverage | CI passes on both databases | CI at `3c0393c`: 381 back end, 130 unit, 38 + 9 signed-in | `2b00bf9`, `57c6a38`, `c8072d8`, `01c5d2e`, `77026c3`, `3c0393c` | Done |
| 01:29–01:42 | Forms API, marking (`contentVersion`) refresh, sync lock, forms screen | Spec sections 8 and 13; acceptance test 13 | Pilots can send forms; no double syncs | 419 tests on both databases | `3bdebfd`, `2f1c7a9`, `fceb067`, `bdcacfe`, `85a4f7d`, `a931f8d`, `2a460a1` | Done |
| 01:45–01:49 | Browser tests for forms; README results | Evidence | — | CI at `6c57cb6`: 419/419, 138, 38, 14 | `2d27aff`, `6c57cb6` | Done |
| **02:08** | **PR #21 merged** (with PR #20, PostgreSQL) | Bring the integrated app to `main` | `main` has the whole application | CI passed | `2695921` (#21), `2928398` (#20) | Done |
| 02:00–02:46 | Final README, architecture and iPad documents; CI on pushes to `main`; **PR #22 merged** | Handover | Documented and checked on `main` | CI | `632f486`, `9426c34`, `5d1a592`, `21918ef` | Done |
| Morning–midday | Team A local environment set up ; `feature/follow-ups` inspected and rejected; `add/fixes` `23e6090` chosen | The correct Team A version had to be identified | Testing against the right code | Inspection | Team report | Done |
| 13:10 | Accept Team A's authoritative XSD (`compliance` attribute) | Team A packages were being refused | Packages install | Live tests | `58c5a00` | Done |
| 13:19 | Take the effective date from the package manifest | The XML date could differ from the publish date | Installation no longer fails | Live tests | `e08cc8a` | Done |
| ~13:00–13:30 | **All 14 acceptance tests run live against Team A: 14 of 14 passed** | Formal acceptance | Proven end to end | Evidence for each test | `docs/team-a-live-runbook.md` | Done |
| 13:30 | Live results and the demonstration runbook | Repeatable demo | Anyone can set it up | — | `fa2ef61` | Done |
| **14:04** | **PR #23 merged** | Live fixes on `main` | — | CI on PR and `main` | `0cacbd9` | Done |
| ~14:05 | Demo password rotated without displaying it; all four accounts checked | Fresh credentials | — | All four signed in; wrong password refused | Team report | Done |
| 15:10 | Welcome the signed-in account by name | Personal experience | "Welcome, Pilot 100", etc. | Unit and browser tests | `cd63014` | Done |
| **15:26** | **PR #24 merged** | — | — | CI | `1792e43` | Done |
| 15:27 | iPad portrait library fix | Titles showed one letter per line | Readable on iPad portrait | Layout tests at 8 widths | `8f13365` | Done |
| 15:36 | Greeting replaces the time-of-day line; open pages load new releases | Stale pages after deployment | Users get the new build | Unit tests | `b65ea57` | Done |
| 16:08–19:52 | Compact table, consistent summary cards, full revision labels; font-independent desktop test | Final polish; a CI failure on Linux fonts | Cleaner library; reliable CI | 153 unit, 38, 28 signed-in | `3e653d5`, `76c7c09`, `5effe9c`, `fc082d1` | Done |
| **20:00** | **PR #25 merged → `main` `7842413`** | Final release | — | `frontend` and `playwright` CI passed | `7842413` | Done |
| ~20:00–20:10 | Final app deployed on 5173; services detached; data checked | Demo readiness | Runs without any terminal open | Status: six OK; verify: PRESERVED, BASELINE OK | Local control script | Done |
| **20:10** | **Feature freeze** | — | — | — | — | In effect |

---

## 3. Internal integration changes (plain language)

- **Consultant branch review.** Each branch was checked for what it contained, what it conflicted with and what was superseded. Work was merged with merge commits, so every consultant's authorship is kept.
- **Back end.** Brought the XML pipeline, the Team A adapter and the database option together into one server.
- **Sign-in.** The server accounts and tokens were joined to the sign-in screens. Every request now carries the signed-in identity.
- **Fleet permissions.** The server decides what each account may read: its fleet, history and the overlap period. Things a user may not see return "not found", so other fleets' manuals stay hidden.
- **Front end.** The interface redesign, the offline and PDF features and the sign-in screens now run as one app.
- **Offline.** Whole manuals are saved per account. They are cleared when someone else signs in, and remain readable in an emergency after the session expires.
- **Annotation sync.** Notes made offline are sent to the server when the connection returns, and they are private to each account.
- **Conflict resolution.** Overlapping changes, mostly in shared styles and the library, were resolved by keeping the later, tested version.
- **Database compatibility.** Results are now identical on SQLite and PostgreSQL (`2b00bf9`).
- **Regression fixes.** Fixes from the verification reviews (`6b4cc91`, `a53b260`, `01c5d2e`).

---

## 4. Team A integration changes (plain language)

| Topic | How it works |
|---|---|
| Connection | Pilot EFB's **server** calls Team A's API with a private consumer token. The iPad never sees the token |
| Discovery | Every 30 seconds Pilot EFB asks Team A "what's new since last time?" and remembers where it stopped (the cursor) |
| Automatic and manual downloads | Team A decides per document. Automatic ones install straight away; "user" ones wait for the pilot to press Download |
| Revision events | "Published", "scheduled" and "in force" events become alerts in the library |
| Integrity | Each file's SHA-256 fingerprint must match Team A's manifest, and unsafe archives are refused. If anything is wrong, nothing is installed |
| Delivery acknowledgment | After a successful install, Pilot EFB tells Team A. Team A's Distribution page then shows "delivered". Repeating it is harmless |
| Permissions | New manuals carry their fleet. Pilots only see their own fleet's packages and alerts |
| Forms | Pilots fill in Team A's forms in Pilot EFB. The server sends them as the signed-in pilot, and they reach the recipient's inbox |
| Metadata refresh | If Team A changes markings (such as SSI) on an installed revision, Pilot EFB re-reads them. Team A's system only allows this on drafts, so it is tested with simulated data only |
| File fallback | Without a network link, Team A's outbox files can be imported with the same safety checks |
| 14 formal tests | Run live on 30 November against Team A `add/fixes` `23e6090`: **14 of 14 passed** |

---

## 5. Problems encountered and solutions

| # | What went wrong | Why it mattered | What we did | How we checked | Result |
|---|---|---|---|---|---|
| 1 | Branch integration conflicts | Work could be lost | Merged branch by branch with merge commits, keeping the later tested version | Full suites after each merge | Resolved |
| 2 | PostgreSQL returned metadata in a different order from SQLite | Tests and screens differed by database | One fixed key order (`2b00bf9`) | CI on both databases | Resolved |
| 3 | New Team A manuals had no fleet information | Pilots could have seen the wrong fleet's manuals | Read applicability from Team A's documents list (`fd8058d`); unknown applicability is hidden from pilots | Tests; live test 8 (P-200 got 404) | Resolved |
| 4 | Expired session blocked reading | A pilot could lose access in flight | Emergency reading of saved manuals (`a53b260`) | Signed-in tests | Resolved |
| 5 | Notes visible across accounts on a shared device | Privacy | Notes private per account; saved data cleared when the account changes (`7fd7d67`, `bd2ef6f`) | Browser tests | Resolved |
| 6 | Offline revision status used UTC, not Chicago time | Wrong status around midnight | Chicago time on the device (`b1869da`) | Unit tests | Resolved |
| 7 | Team A's `feature/follow-ups` lacked the forms API and the compliance XSD | Acceptance tests could not pass | Validated `add/fixes` `23e6090` instead | Live tests | Resolved |
| 8 | Team A XML used a `compliance` attribute our schema refused | Packages were rejected | Adopted Team A's authoritative XSD (`58c5a00`) | Live tests; all four tag categories preserved | Resolved |
| 9 | The XML effective date differed from the date chosen at publication | Installation failed | Use the manifest date (`e08cc8a`) | Live tests 7 and 14 | Resolved |
| 10 | SSI: Team A marks individual topics, has no manual-level class, and doesn't allow changes after publication | Metadata refresh can't be shown live | Topic-level marking shown; refresh tested with simulated data; documented | Live: marking shown on that topic only | **Known limitation** |
| 11 | Two syncs could run at once | Duplicate installs | Synchronization lock (`2f1c7a9`) | Tests; duplicates prevented live | Resolved |
| 12 | Acknowledgment retries | Endless retries on permanent errors | Retry only temporary failures (`24beefe`) | Tests; live test 6 | Resolved |
| 13 | The app server stopped when its Terminal window closed | The demo would fail | Services started fully detached (`setsid`, input from `/dev/null`) by the local control script | the control script's status check | Resolved |
| 14 | Greeting and stale-page concerns | Users might see an old build | Confirmed port 5173 serves the newest build; open pages now load new releases when idle (`b65ea57`) | Unit tests; hash check | Resolved |
| 15 | iPad portrait: titles one letter wide (16–56 px) | Unreadable | Two-line rows below 1100 px (`8f13365`) | Layout tests at 8 widths, 4 accounts | Resolved |
| 16 | Summary cards of different sizes and styles | Inconsistent look | Equal height and one value style (`3e653d5`) | Desktop layout tests | Resolved |
| 17 | A Playwright layout test failed on Linux CI because of fonts | False CI failure | Made the check font-independent (`5effe9c`) | CI passed on `7842413` | Resolved |
| 18 | Screenshot capture got stuck | Delayed evidence | The capture was stopped safely and replacement screenshots were generated | Replacement screenshots generated | Resolved (reported) |
| 19 | Offline saving does not start immediately after in-app sign-in | The offline demo could fail | Documented workaround: reload or press **Check for updates**, then wait | Latest P-100 check: 10 revisions saved in about one minute (earlier: 9) | **Known limitation** |

---

## 6. Pull request history

| PR | Purpose | Main changes | Verification | Merge commit (CST) | Status |
|---|---|---|---|---|---|
| #20 | Add optional PostgreSQL support (SQLite stays the default) | Database option | CI on both databases | `2928398` (30 Nov, 02:08) | Merged |
| #21 | Final Pilot EFB Integration: authentication, offline access, fleet authorization and DMS integration | All consultant work; access control; Team A adapter, forms, sync lock | CI: 419/419, 138, 38, 14 | `2695921` (02:08) | Merged |
| #22 | docs: final README, technical documentation and CI configuration | README, architecture, iPad documents; CI on `main` | CI | `21918ef` (02:46) | Merged |
| #23 | Integration/team a live | Authoritative XSD; manifest date; live runbook; `DEMO_RUNBOOK.md` | 14 of 14 live; CI | `0cacbd9` (14:04) | Merged |
| #24 | frontend: welcome the signed-in account by name on the library | Display names for the four accounts | Unit and browser tests | `1792e43` (15:26) | Merged |
| #25 | Final/library refinements | iPad portrait layout, greeting, compact table, summary cards, auto-update | 153 unit, 38, 28 signed-in; `frontend` and `playwright` CI | `7842413` (20:00) | Merged |

There are no open pull requests.

---

## 7. Final UI improvements (measured on A-001's demonstration data)

| Item | Before | After |
|---|---|---|
| Greeting | "Good afternoon" | "Welcome, Pilot 100", "Welcome, Pilot 200", "Welcome, Management" or "Welcome, Administrator" (time of day only when nobody is signed in) |
| Title width, desktop 1280–1920 px | about 300 px (26–27% of the table), up to 3 lines | about 380 px (about 34%), at most 2 lines |
| Title width, iPad portrait 820 px | **56 px**, up to 53 lines, sideways scroll | **497 px**, 2 lines, no scroll |
| Title width, iPad landscape 1180 px | 274 px | 353 px |
| Row height, desktop | 103–126 px | 71–90 px |
| Revision drop-downs | Uneven widths (207–219 px) | One width (220 px), full labels |
| Revision and effective dates | "15 JUL 2026 (Rev 2)"; a single revision showed a bare number | Full name everywhere, e.g. "01 SEP 2026 (Rev 1)" |
| Current / Upcoming / On this iPad badges | Mixed positions | "On this iPad" under the status chip; badges aligned |
| Summary cards | 127 px; Next revision on one line ("… Takes effect 1 Dec 2026") | Equal height (104 px); "FM-S100 · Rev 3" with "Effective 1 Dec 2026" underneath |
| iPad portrait and landscape | Portrait unusable | Both usable; tested at 768, 810, 820, 834, 1024, 1180, 1194 and 1366 px |

**Sources:** measurements taken during the final UI review; PR #25.

---

## 8. Testing progression

| Point | Back end (SQLite / PostgreSQL) | Frontend unit | Playwright regression | Signed-in Playwright | Source |
|---|---|---|---|---|---|
| `4bafcc8` (00:15) | 372 | 124 | 38 | — | Team's own run |
| `3c0393c` (01:18) | 381 / 381 | 130 | 38 | 9 | CI and agent report |
| `6c57cb6` (01:49) | 419 / 419 | 138 | 38 | 14 | CI; team report (609 distinct, 1,028 executions) |
| `fa2ef61` (13:30) | 425 / 425 | 138 | 38 | 14 | team report (615 distinct, 1,040 executions) |
| `7842413` (20:00) | 425 / 425 | 153 | 38 | 28 | team report; PR #25 |

- **Distinct test cases:** different tests. 644 at the end.
- **Executions:** runs. The 425 back-end tests run on both databases, so there are 1,069 executions. These numbers add up results from the reported runs; they are not one single run of everything against the final commit.
- **Live acceptance:** 14 of 14, counted separately.

---

## 9. Documentation completed

| Document | Purpose | Location |
|---|---|---|
| README | Setup, test results, Team A connection | `pilot-efb/README.md` |
| Architecture, back-end, front-end, offline, security, access control, tech stack | Technical reference | `pilot-efb/docs/` |
| `team-a-integration.md` | How the adapter works | `pilot-efb/docs/` |
| `team-a-live-runbook.md` | Live acceptance procedure and evidence | `pilot-efb/docs/` |
| `DEMO_RUNBOOK.md` | Set up both systems and run the demo | `pilot-efb/docs/` |
| `IPAD_ACCEPTANCE_CHECKLIST.md` | Device test sheet | `pilot-efb/docs/` |
| `READER_ACKNOWLEDGMENT_PROPOSAL.md` | Proposal only (not built) | `pilot-efb/docs/` |
| Internal trackers and decision records | Internal coordination | Kept outside the repository |
| Final delivery documents | Demonstration, handover, change log | [docs/final-delivery/](README.md) |

---

## 10. Contribution breakdown

Authorship of every change, including each consultant's original commits, is preserved in this repository's Git history; consultant branches were merged with merge commits, not rewritten. Individual contribution assessments are maintained internally and are not published here.

| Group | Contribution in this window |
|---|---|
| Team B technical lead | Final integration, access control, Team A live integration, final UI refinements, pull requests #20–#25 |
| Team B consultants | Offline and PDF features, interface design, sign-in front end and back end (developed earlier, integrated in this window) |
| Team A | Admin portal, authoritative XSD, release packages, forms and test data; hosted the live acceptance tests |
---

## 11. Final deployment and cleanup

- **Final merge.** PR #25 → `main` `7842413` (20:00).
- **Deployment.** The built app on port 5173 serves `7842413`, and the service worker (`/sw.js`) is served.
- **Post-merge CI.** `frontend` and `playwright` passed on `7842413`. The back-end jobs did not run, because that change was frontend-only.
- **Accounts.** All four (P-100, P-200, M-001, A-001) verified.
- **Offline.** Offline reading verified (screenshot kept outside the repository).
- **Data.** Team B PRESERVED (13 revisions, 7,208 nodes, 12 Team A deliveries). Team A BASELINE OK.
- **Temporary processes (reported).** The stuck screenshot capture was stopped and screenshots regenerated. Temporary preview and test database processes were stopped. The demonstration database was untouched.
- **Independent check (about 8:18 PM CST).** 13 revisions, 7,208 XML nodes, 13 package records, 2 annotations, 3 publish events, 61 stored files, 12 Team A deliveries; audit events rose from 21 to 175. Team B PRESERVED, Team A BASELINE OK, six services healthy, service worker HTTP 200, polling without errors.
- **CI note.** Backend checks were not triggered on `7842413`, because PR #25 was frontend-only.
- **iPad.** Basic compatibility was reported by the technical lead; comprehensive physical-device acceptance remains unverified.
- **Next-day task.** The revision file for a live publication on 2 December was deliberately not prepared tonight; it is a rehearsal preparation task.
- **Detached services.** Six services run independently of any Terminal window or interactive session.
- **Repository.** No open PRs; all approved work merged.
- **Feature freeze:** 20:10 CST.

---

## 12. Before versus after

| Area | Start of 29 November | End of 30 November |
|---|---|---|
| Development | Features scattered across consultant branches | All approved features in one application on `main` |
| Integration | Team A connection untested | **14 of 14** formal tests passed live |
| Testing | No combined test run | 644 test cases (1,069 executions) across the reported runs |
| Deployment | Nothing running for a demo | Six detached services, healthy and checked |
| Documentation | Partial, out of date | README, technical guides, runbooks, trackers, handover |
| Demo readiness | Not possible end to end | Live end-to-end demo possible; scripts prepared |

---

## 13. What remains

| Category | Items |
|---|---|
| Demo preparation | 1 Dec rehearsal; prepare and agree the live-publication revision file with Team A (not done tonight); revision states after 1 Dec; a new revision file for live publishing; missing screenshots (Distribution "delivered", forms inbox) |
| Final presentation | Slides; presenter roles; timing confirmed by the PM |
| Final technical report | Testing report; consolidated limitations |
| Physical iPad acceptance | Basic compatibility reported; **comprehensive acceptance unverified**; needs HTTPS for offline testing |
| Stakeholder decisions | SSI policy and granularity; compliance filtering; naming; package format sign-off; acceptance criteria; shared-backend proposal; visual alignment with Team A |
| Known limitations | Offline saving needs a reload after sign-in; prototype authentication; SSI marking only; metadata refresh not testable live |
| Deferred production work | SSO, SSI security, encrypted offline storage, MDM, retention, hosting and HTTPS, load testing. These are deliberately out of the prototype, **not unfinished committed work** |

---

## 14. Executive summary

**In two days, Pilot EFB went from scattered pieces to a complete, integrated, tested prototype, frozen and ready for the client.**

On 29 November, the work of six contributors sat in separate branches, and only about a quarter of the planned prototype was on the main line. Nothing had been tested against Team A's real system. By 8:10 PM on 30 November:

- **One application.** Every approved feature from every consultant was merged and is on `main` (`7842413`) through PRs #21–#25.
- **Proven with Team A.** All **14 of 14** of Team A's formal acceptance tests passed against their real system. A revision published by Team A reached the pilot app in about **15–17 seconds**, verified by fingerprint and confirmed back to the publisher.
- **Tested.** 644 automated test cases (1,069 executions across the reported runs), on two databases and in the browser.
- **What pilots get:**
  - their own fleet's manuals;
  - a clear current or upcoming revision;
  - links and notes that survive revisions;
  - offline reading;
  - forms that reach the right person in Team A's portal.
- **Ready to demonstrate.** All six services run on their own and were checked healthy. No data was lost, and Team A's data is unchanged.

**Business impact:** the prototype shows how a manual change can move from author to pilot in seconds, with proof of delivery, and without breaking pilots' links or notes. This is the core problem the client described.

**Honest limits:**
- not yet tested on a physical iPad;
- sign-in is a prototype, not the client's SSO;
- SSI is a visible marking, not a security control.

Those, and the production items such as device management and encryption, are next-phase decisions, not unfinished work.

**Next steps:**
1. Rehearsal on 1 December.
2. iPad check if possible.
3. Client demonstration on 2 December.
