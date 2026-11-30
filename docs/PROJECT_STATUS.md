# Project status

Pilot EFB is a complete prototype, integrated on `main` (merge of pull request #21, 30 November 2026). This page summarizes what the application does, how it was validated and where its boundaries are. The README is the full technical introduction.

## Implemented

| Area | Summary |
|---|---|
| Document processing | XSD validation, metadata, hierarchy and block extraction, normalized assembly, atomic ingestion; PDF outline mapping; PDF-only documents |
| Reading | Library with revision status, structured reader, PDF view with navigation, zoom and find, cross-references, checklists |
| Search and links | Keyword search with filters, online and offline; permanent-ID deep links, by revision or by date |
| Revisions | Status from effective dates in America/Chicago; comparison per topic and per revision; alerts |
| Annotations | Highlights, notes, bookmarks; carry-forward across revisions; server persistence; cross-device and offline sync |
| Accounts and access | Prototype sign-in with signed sessions; pilot, management and administrator roles; fleet and revision access enforced on the server |
| Offline | Installable PWA, service worker, saved revisions and PDFs, offline search, emergency reading, account isolation on shared devices |
| Integration with Team A | Events, packages, validation, installation, delivery acknowledgment, file fallback, marking-only refresh, sync lock, forms, release alerts and user downloads |
| Databases | SQLite by default; PostgreSQL by configuration |

## Validation

| Suite | Result |
|---|---:|
| Backend, SQLite | 425 passed |
| Backend, PostgreSQL | 425 passed |
| Frontend unit | 138 passed |
| Playwright regression | 38 passed |
| Playwright signed-in workflows | 14 passed |
| TypeScript and production build | Passed |
| Fresh clone of `main` following the README | Verified |
| Live Team A acceptance tests (30 November 2026) | 14 of 14 passed |

The integration with Team A was validated live on 30 November 2026 against Team A's branch `add/fixes` at commit `23e6090`: all 14 formal acceptance tests passed ([team-a-live-runbook.md](team-a-live-runbook.md)). Refreshing markings on an already published revision is validated with simulated responses only, because Team A allows marking changes only before publication. The automated suites use mocked responses, synthetic release packages and a stand-in portal. Browser tests run in desktop Chrome. Physical iPad testing ([IPAD_ACCEPTANCE_CHECKLIST.md](IPAD_ACCEPTANCE_CHECKLIST.md)) is a separate procedure.

## Prototype boundaries

- Accounts are local prototype accounts, not an enterprise identity provider. Sessions expire after `EFB_SESSION_DAYS` and cannot be revoked earlier.
- SSI topics are marked, not restricted; see [ACCESS_CONTROL.md](ACCESS_CONTROL.md).
- Reader acknowledgment is stored on the device.
- `melItem` blocks in the MEL sample are skipped during ingestion.
- `content.xml` is validated against Team A's authoritative XSD, which adds an optional `compliance` attribute. `ssi` attributes are refused, because SSI is carried in `nodes.json`.
- No production deployment, HTTPS or web server configuration is included.

## Delivery history

| Pull request | Merged | Delivered |
|---|---|---|
| #1 | 8 Oct 2026 | Foundation and synthetic client data |
| #2 | 8 Oct 2026 | XML inspection report |
| #3 | 8 Oct 2026 | Provisional JSON contract |
| #4 | 8 Oct 2026 | XSD validation |
| #5 | 8 Oct 2026 | Document library and reader prototype |
| #6 | 8 Oct 2026 | Metadata extraction |
| #7 | 9 Oct 2026 | Hierarchy extraction |
| #8 | 9 Oct 2026 | Topic content extraction |
| #9 | 9 Oct 2026 | Normalized document assembly |
| #10 | 9 Oct 2026 | Validated database ingestion |
| #11 | 9 Oct 2026 | Read-only document REST API |
| #12 | 10 Oct 2026 | Repository documentation |
| #14 | 10 Oct 2026 | Permanent-ID deep-link resolver |
| #15, #16 | 12–14 Oct 2026 | Frontend connected to the document API |
| #18 | 30 Oct 2026 | Repository cleanup |
| #20 | 30 Nov 2026 | Optional PostgreSQL support |
| #21 | 30 Nov 2026 | Final integration: sign-in and access control, offline PWA, PDF, search, annotations and sync, revision comparison, checklists, Team A integration and forms |

Pull request #21 brought in the work of the team's branches through merge commits, so each contributor's commits keep their authorship. The merge log is in [INTEGRATION_TRACKER.md](INTEGRATION_TRACKER.md).
