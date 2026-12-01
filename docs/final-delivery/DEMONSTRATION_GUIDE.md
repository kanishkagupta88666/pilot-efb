# Pilot EFB — Final Demonstration Guide (public version)

**For:** the presenters and the project manager, for the 1 December rehearsal and the 2 December 2026 client meeting.
**Prepared:** 30 November 2026, after the feature freeze (8:10 PM CST).
**Status:** public version. Credentials, credential locations, machine-specific paths, internal decision records and internal screenshots are omitted.

## Baseline this guide assumes

| Item | Value | How it was confirmed |
|---|---|---|
| Team B (Pilot EFB) | `main` at **`7842413`** (PR #25 merged). PRs #21–#25 merged; no open pull requests | GitHub, 30 Nov |
| Team A (admin portal) | Team A's private repository, branch `add/fixes`, commit **`23e6090`** | the control script's status check |
| Services | Six services healthy: PostgreSQL 5433, Team A back end 8000, admin portal 5174, Pilot EFB back end 8001, polling process, Pilot EFB app 5173. The service worker (`/sw.js`) is served | the control script's status check, 30 Nov |
| Data | Team B: 13 revisions, 7,208 nodes, 12 Team A deliveries, **PRESERVED**. Team A: **BASELINE OK** | the control script's verify check, 30 Nov |
| Live acceptance | **14 of 14** formal Team A acceptance tests passed against Team A's running application | `docs/team-a-live-runbook.md` |
| Automated tests | 425 backend tests (each run on SQLite and on PostgreSQL), 153 frontend unit tests, 38 Playwright regression tests, 28 signed-in Playwright tests. That is **644 distinct test cases** and **1,069 executions**, counted across the reported validation runs | team report; PR #25 |

> **Polling:** the default interval is 45 seconds; the demonstration environment uses 30 seconds.

> The 644 and 1,069 figures are a **cumulative inventory** across the reported runs. They are not one single run against `7842413`. GitHub CI on `7842413` ran the checks that apply to that frontend-only change (`frontend` and `playwright`), and both passed. The backend suites last ran in CI on the earlier merges.

### Final deployment evidence (30 November)

**Sources:** the team's final deployment report (8:10 PM CST) and an independent terminal check (about 8:18 PM CST). Items marked † were also re-checked read-only (the control script's status check, the control script's verify check, and a read-only database query). The others are **reported deployment evidence**.

| Item | Result |
|---|---|
| Deployed commits | Team B `7842413` †; Team A `23e6090` † |
| CI on `main` | `frontend` and `playwright` passed †. Backend checks were not triggered, because PR #25 changed only the frontend |
| Team B data | 13 revisions, 7,208 XML nodes, 13 package records, 2 annotations, 3 publish events, 61 stored files, 12 Team A deliveries. Audit events rose from 21 to 175 (expected: sign-ins and device events). **PRESERVED** † |
| Team A data | **BASELINE OK** † |
| Services | All six healthy and independent of terminal windows †; service worker HTTP 200 †; polling reported no errors † |
| Cleanup | The stuck screenshot capture was stopped safely and replacement screenshots generated; temporary preview and test database processes stopped (reported) |
| Offline | Latest P-100 check: **10** revisions saved; an earlier check showed 9 (reported) |
| iPad | Basic compatibility reported by the technical lead. **Comprehensive physical-device acceptance remains unverified** |
| Pull requests | All approved branches merged; none open †. Feature freeze in effect |

---

## 1. Demonstration objective

### The problems the airline client described

Pilots read operational manuals on an iPad. The client described these weaknesses in the current viewer (summarized in general terms):

- **Static pages.** Manuals are long PDFs. Finding a procedure means scrolling or page-jumping, and page numbers change with every revision.
- **Fragile links and notes.** A link or a note that points to a page breaks, or points at the wrong text, when the next revision moves the content.
- **Unclear revisions.** During the overlap period, when one revision is in force and the next is approved but not yet effective, pilots can open the wrong one.
- **Slow, opaque distribution.** It is hard for the publisher to know whether a revision has actually reached every device.
- **Connectivity.** Pilots need to read and search manuals without a network.
- **Requested features:** fillable forms, SSI markings, notifications of new releases, and automatic or pilot-chosen downloads.

### What the prototype now does

| Problem | What the prototype does |
|---|---|
| Static pages | Manuals are displayed from XML as structured, searchable topics, with a PDF view alongside |
| Fragile links and notes | Every chapter, section, topic and block has a **permanent ID**. Deep links, notes, highlights and bookmarks attach to that ID, so they survive revisions |
| Unclear revisions | Each revision shows **Current** or **Upcoming**, worked out in America/Chicago time. Pilots never see superseded revisions |
| Opaque distribution | Team A publishes and releases. Pilot EFB detects the release, verifies it, installs it and sends a **delivery acknowledgment**, which Team A's Distribution page shows as "delivered" |
| Connectivity | Whole manuals are saved on the device. Reading, search and notes work offline, and notes sync after reconnecting |
| Requested features | Forms reach the recipient's inbox in Team A's portal. SSI markings display per topic. Downloads follow Team A's automatic or pilot-chosen policy |

### Why the integrated workflow matters

The value is the end-to-end chain: **an author's upload in Team A reaches a pilot's iPad in about 15–17 seconds**, verified by checksum and confirmed back to the publisher. Team A owns authoring, review, publication and distribution. Team B (Pilot EFB) owns the pilot's reading experience. The two are **separate applications with separate back ends and databases**, connected only through Team A's specification v1.0 API.

### What changed since the midpoint

The team's technical plan names **XML rendering and deep linking** as the midpoint goal, so those are treated as the midpoint baseline. Everything else in the table below was added or completed after it:

- sign-in and fleet-based access;
- offline reading, search and annotation sync;
- revision-safe annotations;
- comparison;
- live Team A integration, including forms;
- the final responsive library.


---

## 2. Feature prioritization

- **P0:** must demonstrate.
- **P1:** demonstrate if time permits.
- **P2:** backup demonstration or for Q&A.
- **"Midpoint":** "Yes" is inferred from the technical plan. "Not evidenced" means no midpoint record exists.

| Feature | Available at midpoint | New or improved since midpoint | Business value | Priority | Verification evidence |
|---|---|---|---|---|---|
| Team A publish → pilot install (events, download, SHA-256, install, acknowledgment) | No | New | Revisions reach pilots in seconds, with proof of delivery | **P0** | Live tests 1, 3, 4, 5, 7. WOM rev 8 installed 16.7 s after release; rev 9 within 15 s |
| Revision alerts in the library ("New releases") | No | New | Pilots know at once that something changed | **P0** | Live test 7; `AdminPortalReleases.test.tsx` |
| Personalized sign-in and fleet-specific library | Not evidenced | New | Each pilot sees only their fleet's manuals | **P0** | Live tests 8, 11; `access.e2e.ts`; four accounts verified 30 Nov |
| Current and upcoming revision status (Chicago time) | Not evidenced | New | No wrong-revision mistakes during the overlap | **P0** | Backend tests; `revision_status.py`; summary card "Next revision" |
| Native XML reader, all block types | Yes | Improved | Structured, readable procedures | **P0** | Playwright `reader-ui.e2e.ts` |
| Permanent-ID deep links | Yes | Improved (dated `?on=` links; access checks) | Links never break across revisions | **P0** | Live test 11 (7 of 7) |
| Revision-safe notes, highlights and bookmarks (4 cases) | No | New | A pilot's notes are never silently lost or misplaced | **P0** | Live tests 10, 12; `carryforward.e2e.ts` |
| Offline reading, search, annotation sync | No | New | Works in the air and on the ramp | **P0** | `offline.e2e.ts`, `device.e2e.ts`; 30 Nov: 9 revisions saved, offline WOM read, offline highlight synced (desktop browser) |
| Forms to the Team A recipient inbox | No | New | Pilot feedback reaches the right person | **P0** | Live test 13: P-100's form reached the form recipient account; all four answers matched |
| Revision comparison and change bars | Not evidenced | New | See exactly what changed | **P1** | Live test 9 (seven lists, rev 1→2 and 2→3) |
| Pilot-chosen download | No | New | Large or optional documents download on demand | **P1** | Live test 8 (MEL-S100) |
| PDF view and PDF-only bulletins (page, zoom, find, back to topic) | Not evidenced | New | Familiar page view when needed | **P1** | Playwright; PDF-only bulletins opened live |
| Interactive checklists | Not evidenced | New | Tick-through procedures | **P1** | Playwright |
| Keyword search (online and offline) | Not evidenced | New | Find procedures fast | **P1** | `test_search`; offline index |
| Responsive iPad library (portrait and landscape), welcome by name | No | New (PR #24, #25) | Comfortable on the iPad in both orientations | **P1** | Measured: 820 px title 56 px → 497 px; signed-in layout tests at 8 widths |
| Management (M-001) and administrator (A-001) views | No | New | Oversight across fleets; history for admins | **P1** | `access.e2e.ts` |
| SSI marking per topic | No | New | Sensitive topics are visibly marked | **P2** | Live: marking made on a draft showed on that topic only |
| Compliance tags preserved | No | New | Ready for future filtering | **P2** | All four categories preserved live (filtering not built) |
| File-based fallback (`udl_import`) | No | New | Delivery without a network link between systems | **P2** | Live test 14: genuine Team A outbox package |
| Light and dark mode | Not evidenced | New | Night cockpit use | **P2** | Unit tests |
| Integrity checks: tampered package, invalid token, unreleased revision | No | New | Security story for Q&A | **P2** | Live tests 2, 4, 6 |

---

## 3. Recommended demonstration sequence (integrated workflow)

Team A presents its own steps. The order follows Team A's specification section 19.

### Team A (admin portal, `http://127.0.0.1:5174`)

1. **Upload.** The owner contact (the WOM owner-contact account for WOM; the FOM and FM owner-contact account for FOM and FM) uploads a new XML revision and submits it for review. Team A validates it against its authoritative XSD.
2. **Review and approval.** The reviewer (the reviewer account) approves. The reviewer must not be the uploader or the submitter.
3. **Publication.** The approver (the approver account) publishes with an effective date.
4. **Distribution.** The administrator (the Team A administrator account) releases the revision to the consumer `Team B pilot app`. Releasing is a separate step from publishing.
5. **Download policy.** Each document is set to **automatic** or **user** (pilot-chosen) download, under Library → document → Organize.
6. **Delivery confirmation.** The Distribution page shows the revision as **delivered** once Pilot EFB acknowledges it.

### Transition: Team A to Team B

Say: *"Team A has released it. Nobody touches Pilot EFB. Watch the pilot's library."*

### Integration (Pilot EFB polling process; show the terminal or describe it)

1. **Event detection.** Every 30 seconds the polling process calls `GET /api/public/events/?since=<cursor>` on Team A and stores the cursor.
2. **Server-to-server call.** It authenticates with Team A's **consumer token**. The token lives only in Pilot EFB's server environment; the iPad never has it.
3. **Package download.** `GET /api/public/packages/` lists packages, and the release package is downloaded.
4. **SHA-256 verification.** Every file is checked against `manifest.sha256`. Unsafe ZIP paths are rejected. Nothing is installed unless every check passes.
5. **Installation.** A new `DocumentVersion` is created, keyed by permanent node IDs.
6. **Acknowledgment.** `POST /api/public/ack/` runs only after a successful install. Repeating it returns the same `deliveredAt`.
7. **Pilot notification.** The revision appears under **New releases** in the library, labelled with Team A's date label, for example "15 DEC 2026 (Rev 8)".

### Team B (Pilot EFB, `http://127.0.0.1:5173`)

1. **Sign-in.** Sign in as P-100 → "Welcome, Pilot 100".
2. **Fleet library.** P-100 sees SAMPLE-100 and ALL documents; P-200 sees SAMPLE-200 and ALL.
3. **Management and administrator access.** M-001 sees every fleet. A-001 also sees superseded revisions.
4. **Current, upcoming and history.** The revision selector shows Current and Upcoming chips. Only A-001 sees history.
5. **XML reader.** Open FM-S100 and show a checklist, a caution or warning, and a table.
6. **PDF.** Switch to Print view: page jump, zoom, find, back to topic. Then open Bulletin 26-01 (PDF only).
7. **Search.** Run a keyword search across manuals.
8. **Deep link.** Open `http://127.0.0.1:5173/open?doc=FM-S100&node=fm100-t0098` → "Flow: Wing Anti-Ice". The link format is in section 8.
9. **Checklist.** Tick items, then reset.
10. **Notes, highlights and bookmarks.** Highlight a block, add a note and bookmark the topic.
11. **Comparison.** Open Compare for FM-S100 Rev 2 → Rev 3 and show the change bars.
12. **Removed content.** Show "Removed in Revision N" in the annotations panel.
13. **Offline.** Follow the preparation in section 10, switch the network off, then read and search.
14. **Sync.** Highlight while offline, reconnect, and show that it synced.
15. **Forms.** As P-100, open **Forms** → "Manual feedback" → submit. Switch to the admin portal as the FOM and FM owner-contact account and show the inbox.
16. **Responsive iPad layout.** Rotate, or resize to 820 px portrait: the two-line table layout keeps titles readable.

---

## 4. The four annotation scenarios

**Source:** `sample-data/revision-keys/annotation_test_cases_Rev1_to_Rev2.json`. These are the client's own test cases. They are verified in the browser by `frontend/e2e-auth/carryforward.e2e.ts` and live against Team A's classifier (test 10).

| Case | Document | From → to | Permanent node ID | Expected behaviour |
|---|---|---|---|---|
| Unchanged | FM-S100 | Rev 1 → Rev 2 | `fm100-p10029` | Carries forward silently |
| Modified | FM-S100 | Rev 1 → Rev 2 | `fm100-p00260` | Carries forward, flagged for review, and shows "As it read when you annotated it (Revision 1)" |
| Moved | FM-S100 | Rev 1 → Rev 2 | `fm100-p01732` | Follows its node to the new location. The number changes; the ID does not |
| Removed | FM-S100 | Rev 1 → Rev 2 | `fm100-p00060` | Listed under "Removed in Revision 2" with its original text. Nothing is deleted |
| Removed (live test 12) | FM-S100 | Rev 2 → Rev 3 | `fm100-p00158` | Listed under "Removed in Revision 3" with its original text |

### Demonstration steps (as A-001)

Rev 1 and Rev 2 are superseded on 2 December, so only an administrator can open them.

1. Sign in as **A-001**. Open FM-S100 and choose **Rev 1** in the revision selector.
2. Find each of the four nodes and add a highlight or note to each. Use search, or deep links such as `/open?doc=FM-S100&node=fm100-p00260&rev=1`.
3. Switch to **Rev 2**. Open **Your annotations**:
   - unchanged: present, no flag;
   - modified: flagged, with the original text;
   - moved: present at the new topic number;
   - removed: under "Removed in Revision 2".
4. Explain: *"The note is attached to the permanent ID of the content, not to a page. When content moves, the note follows. When it changes, the pilot is asked to review. When it is removed, the pilot is told, and the note is kept."*

**Notes:**
- Making annotations adds records to the Team B database. This is expected; the control script's verify check checks revisions, packages, stored files and deliveries, not annotation counts.
- Rehearse the exact node locations on 1 December. Topic numbers come from the data, so look them up live rather than reading them from slides.

---

## 5. User account scenarios

All four are synthetic Pilot EFB accounts. The demonstration password is provided privately by the technical lead. Never show it on screen.

| Account | Display | Role | Fleet → XML applicability | Library contents | History (superseded) | Show |
|---|---|---|---|---|---|---|
| **P-100** | "Welcome, Pilot 100" | Pilot | `fleet_1` → `SAMPLE-100` | FM-S100, MEL-S100, plus ALL: FOM, WOM, Bulletins 26-01 and 26-02 | No: a superseded revision returns "not found" | Main pilot journey: reading, offline, forms, pilot-chosen download (MEL-S100) |
| **P-200** | "Welcome, Pilot 200" | Pilot | `fleet_2` → `SAMPLE-200` | FM-S200, plus ALL documents. **No** FM-S100 or MEL-S100 | No | Fleet isolation: FM-S100 is absent, and its URL returns not found |
| **M-001** | "Welcome, Management" | Management | All fleets | Every document, current and upcoming | No | Oversight across fleets |
| **A-001** | "Welcome, Administrator" | Administrator | All fleets | Every document and every revision | **Yes** | Dated deep links, annotation cases on old revisions, audit |

**Data isolation.** When a different account signs in on the same device, the previous account's saved manuals and notes are cleared. Notes are private to each account.

---

## 6. Demonstration scripts

Durations are **recommendations** until the project manager confirms the available time.

- **Presenters:** TA = Team A presenter; P1 = Team B technical presenter; P2 = Team B pilot-view presenter.
- **Applications:** Portal = Team A admin portal (5174); App = Pilot EFB (5173); Term = polling terminal.

### 6.1 Recommended 15–20 minute demonstration

| Time | Presenter | Application | Action | Expected result | What to explain | Backup plan |
|---|---|---|---|---|---|---|
| 0:00 | P1 | Slide | Problem and architecture diagram | — | Two systems, one API; Team A publishes, Team B reads | — |
| 1:30 | P2 | App | Sign in as P-100 | "Welcome, Pilot 100"; fleet library; Current and Upcoming chips | Personal, fleet-specific, clear revision state | Library screenshot |
| 3:00 | P2 | App | Open FM-S100 Rev 3; checklist; caution; table | Structured topics render | Native XML, not a scanned page | Screenshot |
| 4:30 | P2 | App | Deep link `fm100-t0098` | Opens "Flow: Wing Anti-Ice" | Permanent ID, not a page number | Second sample link |
| 5:30 | P2 | App | Print view; page jump; find; back to topic | PDF page with search hits | PDF when needed, linked to the same IDs | Bulletin 26-01 |
| **6:30** | **→ TA** | Portal | Upload, approve, publish, release a new revision | Released to `Team B pilot app` | Review chain, effective date, release | Team A recording |
| 9:00 | P1 | Term / App | Wait for the polling cycle; show **New releases** | Installed and acknowledged within about 35 s | SHA-256 check, install, acknowledgment, no human step | `udl_import` from the outbox (section 10) |
| **10:00** | **→ TA** | Portal | Distribution page | "Delivered" | The publisher has proof of delivery | Explain; screenshot |
| **10:30** | **→ P2** | App | Annotation carry-forward as A-001 (section 4) | Four cases behave as expected | Notes survive revisions | Show `carryforward` test result |
| 13:00 | P2 | App | Compare FM-S100 Rev 2 → 3 | Change list and change bars | Matched the client keys live (test 9) | — |
| 14:00 | P2 | App | Forms: submit "Manual feedback" as P-100 | 201; confirmation | Sent as the signed-in pilot | — |
| **14:45** | **→ TA** | Portal | Sign in as the FOM and FM owner-contact account; open the inbox | Submission with the same four answers | Closed loop to Team A | Screenshot |
| **15:30** | **→ P2** | App | Offline: network off, reload, read WOM, search, highlight; reconnect | Opens offline; the highlight syncs | Works without a network | Offline reader screenshot |
| 18:00 | P1 | Slide | 14 of 14 live; 644 tests; limitations | — | Evidence, honestly scoped | — |
| 19:30 | All | — | Q&A | — | — | — |

### 6.2 Ten-minute version

| Time | Presenter | Application | Action | Expected result | What to explain | Backup plan |
|---|---|---|---|---|---|---|
| 0:00 | P1 | Slide | Architecture | — | Two systems, one API | — |
| 1:00 | P2 | App | P-100 sign-in; open FM-S100; deep link | Library and topic | Fleet, revision state, permanent IDs | Screenshots |
| **3:00** | **→ TA** | Portal | Publish and release (pre-staged up to the release step) | Released | — | Recording |
| 4:30 | P1 | App | New releases appear | Installed and acknowledged | Verified, confirmed delivery | `udl_import` |
| **5:30** | **→ P2** | App | A-001: the "modified" and "removed" annotation cases only | Flag; removed list | Notes are never lost | Test result |
| 7:30 | P2 | App | Offline read | Opens offline | — | Screenshot |
| 9:00 | P1 | Slide | 14 of 14 live; limitations | — | — | — |

### 6.3 Five-minute emergency version (no live Team A, or a technical failure)

| Time | Presenter | Application | Action | Expected result | What to explain | Backup plan |
|---|---|---|---|---|---|---|
| 0:00 | P1 | Slide | Architecture and the 14 of 14 live table | — | Validated live on 30 Nov | — |
| 1:00 | P2 | App or screenshots | P-100 library; FM-S100 topic; deep link | — | Core reading value | Screenshots |
| 2:30 | P2 | App or screenshots | Annotation "removed" case; offline reader | — | Revision-safe, offline | Screenshots |
| 4:00 | P1 | Slide | Limitations and next steps | — | Honest scope | — |

### Speaking notes

- **Opening.** *"Pilots today read long PDFs whose page numbers, links and notes break with each revision, and publishers can't see whether a revision has reached every iPad. We built two cooperating applications: Team A's portal, where manuals are authored, reviewed and released, and Pilot EFB, where pilots read them, online and offline."*
- **Handing to Team A.** *"Here's the publishing side. Team A will take a new revision through review and release it."*
- **Taking it back.** *"No one touches the pilot app. Within one polling cycle, the server downloads the package, checks every file's fingerprint, installs it and confirms delivery back to Team A."*
- **Annotations.** *"A note is attached to the content's permanent ID. Watch what happens when the content changes, moves or disappears."*
- **Offline.** *"The manuals were saved to the device when the pilot signed in. Now there's no network, and everything still works."*
- **Close.** *"All 14 of Team A's formal acceptance tests passed against their real system. This is a prototype: production SSO, SSI security and device management are next steps, not part of today."*

---

## 7. Important demonstration evidence

| Evidence | What to show | Source |
|---|---|---|
| 14 of 14 live acceptance | Table of the tests with the evidence for each | [docs/team-a-live-runbook.md](../team-a-live-runbook.md); [technical handover guide, section 14](TECHNICAL_HANDOVER_AND_ACCESS_GUIDE.md#14-testing-and-verification) |
| Automated tests | 425 backend tests (each run on SQLite and PostgreSQL), 153 unit, 38 regression, 28 signed-in. 644 distinct, 1,069 executions across the reported runs | GitHub Actions; [README](../../README.md#testing-and-validation) |
| Publication-to-installation time | WOM rev 8: **16.7 s** after release. WOM rev 9: **within 15 s** | Live test 7 |
| Annotation carry-forward | Four cases; removed-content list | `frontend/e2e-auth/carryforward.e2e.ts`; live tests 10 and 12 |
| Offline reading | Offline reader; "N revisions saved" | Team screenshots, kept outside the repository |
| Final responsive library | Library for each account; iPad portrait and landscape | Team screenshots, kept outside the repository |
| Team A delivery confirmation | Distribution page showing "delivered" | **Live only.** Capture at the rehearsal |
| Architecture diagram | Two systems, separate databases, one API | [Technical handover guide, section 2](TECHNICAL_HANDOVER_AND_ACCESS_GUIDE.md#2-final-system-architecture); [docs/ARCHITECTURE.md](../ARCHITECTURE.md) |

**To capture at the rehearsal:** Team A's Distribution "delivered" page, the forms inbox and New releases arriving.
---

## 8. Effective dates on 2 December

"Today" is computed in America/Chicago, and status changes at midnight Chicago time. **Do not rely on the 30 November screenshots for revision state.**

| Document | State on 30 Nov | State on 2 Dec |
|---|---|---|
| FM-S100 | Rev 2 (15 JUL 2026) current; Rev 3 (01 DEC 2026) upcoming | **Rev 3 current; Rev 2 superseded** (A-001 only) |
| WOM | Rev 7 current; Rev 8 (15 DEC 2026) and Rev 9 (15 JAN 2027) installed live as upcoming | Unchanged: Rev 7 current, Rev 8 and 9 upcoming |
| FOM | Rev 12 current; Rev 13 (effective **2026-12-01**, `contentVersion` 2) upcoming | **Rev 13 current; Rev 12 superseded.** Effective date verified read-only in the Team B database |
| MEL-S100, FM-S200, bulletins | Current | Current |

**Consequences:**

- **Next revision card.** On 30 Nov it read "FM-S100 · Rev 3 · Effective 1 Dec 2026". On 2 Dec the nearest upcoming revision in the data is **WOM Rev 8 (effective 15 Dec 2026)**, verified in the database; confirm on screen at the rehearsal.
- **Dated deep links.** The seven samples in `sample-data/deep_link_samples.json` target FM-S100 **Rev 2**. With `on=2026-07-15` they require **A-001**; a pilot gets "not found" by design.
- **Undated links.** Without a date, a link opens the node in the **current** revision (Rev 3), where some numbers differ. For example, `fm100-t0196` is 03.50.5 in Rev 2 but differs in Rev 3.
- **The seven samples:**
  - `fm100-t1193` (01.10.1)
  - `fm100-t0098` (03.10.2)
  - `fm100-t0196` (03.50.5)
  - `fm100-t0294` (04.20.20)
  - `fm100-t0391` (05.40.7)
  - `fm100-t0488` (06.10.5)
  - `fm100-p00673` (03.10.1, paragraph level)

  Numbers are for Rev 2.
- **Publishing live.** The new revision must have an effective date **later than the document's previous release**. WOM Rev 8 and 9 were already used on 30 Nov, so a live WOM publication needs a new revision file dated after 15 JAN 2027. A future date shows `scheduled`; today's date shows `published`. **Not prepared on 30 Nov, by decision.** Preparing and agreeing this revision file with Team A is a **1 December rehearsal task**.

**Link formats** (checked in `frontend/src/components/OpenNodeRoute.tsx` and `backend/config/urls.py`):

- **In the app:** `/open?doc=FM-S100&node=<id>` opens the current revision. Add `&rev=<number>` for a specific revision; a superseded `rev` needs A-001.
- **Dated (`on=`):** server API only. Use `GET /api/documents/FM-S100/resolve-node/?nodeId=<id>&on=2026-07-15` with an A-001 token. This is how live test 11 ran. The app's `/open` route has no `on` parameter, so to show this in the browser use `&rev=2` as A-001.

---

## 9. Pre-demonstration checklist

| Check | How | Pass condition |
|---|---|---|
| Service health | the local control script's status check | Six services `[ok]`; `/sw.js 200` |
| Repository versions | Same command, "Versions" line | Team A `23e6090`, Team B `7842413` |
| Data preserved | the local control script's verify check | "PRESERVED" and "TEAM A BASELINE: OK" |
| Accounts | Sign in as each of P-100, P-200, M-001, A-001 | Welcome line correct |
| Consumer token valid | the control script's status check: the polling line shows `errors none` | No 401 errors |
| Sample revisions | Library as A-001 | FM-S100 Rev 0–3, WOM 7–9, FOM 12–13, MEL-S100 9, FM-S200 4, bulletins |
| Offline preparation | Section 10 steps 1–3 | "N revisions saved" complete |
| Physical iPad | [docs/IPAD_ACCEPTANCE_CHECKLIST.md](../IPAD_ACCEPTANCE_CHECKLIST.md) | Basic compatibility reported; **full checklist not performed**. HTTPS is needed for offline use on an iPad. Otherwise present on desktop |
| Network | Laptop on power; Wi-Fi known; services bound to 127.0.0.1 | — |
| Backup screenshots | Folders in section 7, plus the three missing captures | Open in an image viewer before starting |
| File-based fallback | Outbox ZIP in an empty folder; `python manage.py udl_import <folder>` | Reports installed or "already installed" |
| Revision file for the live publication | Agreed with Team A | Effective date later than the last release |

---

## 10. Known limitations and fallback plans

### Offline saving (known limitation)

Automatic saving starts on a page load **after** sign-in, not immediately after the in-app sign-in. To prepare:

1. Sign in.
2. Reload the library once, or press **Check for updates**.
3. Wait until "N revisions saved" appears under "Saved on this iPad". The latest P-100 check saved **10** revisions in about one minute (an earlier check showed 9).
4. Switch the network off.
5. Demonstrate offline reading.


### Other limitations to state honestly

| Topic | What exists | What does not |
|---|---|---|
| Authentication | Prototype accounts in a local file; signed session tokens | Production SSO with the client's identity provider; token revocation |
| Acknowledgment | **Server-side delivery acknowledgment** to Team A (system to system) | Server-side **pilot reading** acknowledgment (read-and-sign). Pilot acknowledgment is stored on the device only; a server design is a proposal |
| SSI | Visual SSI marking per topic, from Team A's `nodes.json` | SSI access control, protected offline storage, manual-level SSI classification (Team A does not expose it) |
| Metadata-only updates | Built and tested with simulated data | **Cannot be shown live.** Team A only allows marking changes on drafts, so a published revision's `contentVersion` never changes |
| iPad | Responsive layout measured at iPad widths in desktop Chromium; basic compatibility on a device reported by the technical lead | **Comprehensive physical-device acceptance unverified**: Safari offline, Home Screen and the full checklist |
| Architecture | Separate back ends and databases, connected by API | No shared database. A shared-backend option is a pending stakeholder decision, not built |

### Fallbacks

| Failure | Fallback |
|---|---|
| Team A portal fails | Team A recording or screenshots. Pilot EFB still shows already-installed revisions |
| Polling or token fails | `udl_import` from Team A's outbox, then say it is the file fallback |
| Offline fails | Offline reader screenshot; explain the preparation step |
| Whole environment fails | Five-minute emergency script (section 6.3) with screenshots |

---

## 11. What not to demonstrate

| Item | Reason |
|---|---|
| `/author` and `/audit` pages in Pilot EFB | They overlap Team A's authoring and audit. Authoring is behind a feature flag |
| Compliance **filtering** | Not built; tags are only preserved |
| SSI as "security" | It is a marking only |
| Read-and-sign, or reader acknowledgment as an audit record | Proposal only |
| Notes in the PDF view | XML only |
| Contextual, hyphenation-independent search; video; graphic change detection; Dispatch role | Out of scope (spec section 21) or not built |
| Metadata refresh on a published revision | Not reproducible against Team A |
| "Production-ready", "certified", "compliant" | Not claimed |
| A shared database with Team A | Not the as-built design |
| Push notifications | Not built (optional in the spec) |

---

## 12. Final demonstration checklist (print)

### 1 December rehearsal

- [ ] Status check: six services OK; versions `23e6090` and `7842413`
- [ ] Verify check: PRESERVED and BASELINE OK
- [ ] All four Pilot EFB accounts sign in; the Team A accounts sign in
- [ ] Revision states checked against section 8 after midnight Chicago time
- [ ] **Rehearsal task:** prepare and agree the new revision file with Team A (effective date after 15 JAN 2027 for WOM). Not prepared on 30 Nov
- [ ] Full 15–20 minute run timed; Team A handovers practised
- [ ] Annotation node locations rehearsed as A-001
- [ ] Offline preparation rehearsed (sign in → reload → wait → network off)
- [ ] Missing screenshots captured: Distribution "delivered", forms inbox, New releases
- [ ] File-fallback outbox ZIP ready in an empty folder
- [ ] iPad decision: HTTPS validation done, or desktop presentation agreed
- [ ] Durations confirmed with the PM
- [ ] Slides: architecture, 14 of 14, tests, limitations

### 2 December, before the meeting

- [ ] Laptop on power; notifications off; password not visible anywhere
- [ ] Status and verify checks
- [ ] Sign in as P-100; reload; wait for "N revisions saved"
- [ ] Browser zoom 100%; tabs open: app 5173, portal 5174, slides
- [ ] Screenshot folder open as a backup
- [ ] Team A presenter ready on the portal; consumer active

### After the meeting

- [ ] Stop services only if agreed; data is kept
- [ ] Ask Team A to deactivate the consumer token if the environment is retired
