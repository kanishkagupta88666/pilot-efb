# Admin portal (Team A) integration

Implements the pilot-app side of *Integration Specification: Admin Portal to
Pilot App*, v1.0, 24 November 2026 (format `udl-release/1`), which replaces
integration guide v2. The code is in `backend/udl_integration/`.

## What it does

| Spec | Implemented |
|---|---|
| 4.3 token handling | `UDL_EFB_TOKEN` is read from the server environment and sent only as `Authorization: Bearer`. It does not appear in logs, exception text, `repr`, API responses or the database. Redirects are refused, so the token can't be forwarded to another host. |
| 5.1 step 1, 11 events | `GET /api/public/events/?since=<next>`. `since` is left out on the first call. `next` is stored exactly as received, in the same transaction as the events it covers. Events are de-duplicated by their permanent `id`, and `published`, `scheduled` and `in_force` are all kept. |
| 5.1 step 2 packages | `GET /api/public/packages/`. Each offered package becomes a `ReleasedPackage` row. |
| 5.2 download policy | `automatic` packages are installed straight away. `user` packages wait until a pilot asks (endpoint below). The policy is read for each package. |
| 5.1 step 3, 8 install | Downloads the `package` route (it must be a `/api/public/` path on the portal; size is capped). Checks every file against `manifest.sha256` and installs it (see "Package checks"). |
| 5.1 step 4 ack | `POST /api/public/ack/` is sent only after a successful install. If an ack fails, it is retried on later cycles without installing again. Acknowledging is the delivery record between the two systems. It is separate from pilot read status and from annotations. |
| 16 file delivery | `manage.py udl_import <zip or folder>` runs the same checks. Once the portal can be reached, the next sync links the import to its `revisionId`. It does not acknowledge again if the portal already shows the package as delivered (pickup records delivery). |
| 5.2 state | `documents.revision_status.current_date()` now returns today's date in America/Chicago (`EFB_REVISION_TIME_ZONE`). Current, upcoming and superseded still come from `effectiveDate`, never from the package's `state`. |
| 5.2 display | Revisions are ordered by `number`. The label (`01 DEC 2026`) is stored in `metadata.label` and `metadata.udl.label`. |

### Package checks (all must pass, or nothing is installed)

- The download and its expanded size are under `UDL_MAX_PACKAGE_BYTES` and `UDL_MAX_UNCOMPRESSED_BYTES`. Each entry is checked against its declared size, so an oversized "zip bomb" is caught.
- File names must be flat and safe. These are refused: `..`, absolute paths, folders, backslashes, NUL bytes, symbolic links, encrypted entries, duplicate names, names that differ only by case, and more than 32 entries. Nothing is extracted with `extractall`.
- `format` must be `udl-release/1`. `docId`, `number`, `label`, `effectiveDate` and `contentFormat` are type-checked, and `previousRevision` must be earlier.
- Every file except `manifest.json` must be listed in `manifest.sha256` and match it. Every listed file must be present.
- XML packages need `content.xml` and `nodes.json`. PDF-only packages need `rendition.pdf` and must not have `content.xml`. `rendition.pdf` must start with `%PDF-`.
- Identity is checked across `manifest`, `nodes.json` (`docId`, `revision`), `changes.json` (`docId`, `toRevision`, `fromRevision` = `previousRevision`), `content.xml` meta (`docId`, `revision`) and the portal's listing (`docId`, `revision`). The revision is identified by `docId` and `number`, never by the file name. The effective date comes from the manifest: the approver chooses it when publishing and `content.xml` is stored unchanged (spec 3 and 9), so the file's `<effectiveDate>` may differ. It is kept as `metadata.xmlEffectiveDate` (found live on 30 November 2026: FOM rev 13, XML 2026-11-15, published 2026-12-01).
- Effective dates must rise with revision numbers.

### Installation

- XML goes through the existing `documents.ingestion.ingest_xml`, which does XSD validation and keeps the permanent node and anchor IDs. PDF-only goes through `documents.pdf_only.ingest_pdf_only`. No new document or revision models were added.
- All database writes happen in one transaction. Files are first written to `UDL_STORE_DIR/staging/` and moved into place last. Any failure rolls back the database and deletes the staged files. The tests cover a failure after ingestion and a failed reinstall over an installed revision.
- Idempotency:
  - The same package again does nothing.
  - The same text with a new `contentVersion` (a marking change) updates only the metadata.
  - Different text for an installed number is refused.
  - A revision loaded earlier from `sample-data` is adopted and keeps its row, so node IDs and annotations are kept.
- Stored files:
  - `UDL_STORE_DIR/packages/<docId>/<number>-<sha12>/` holds manifest, nodes, changes, content and rendition.
  - `UDL_STORE_DIR/pdf/<docId>_<number>_<sha12>.pdf` holds the PDF the reader serves.
- Added to `DocumentVersion.metadata`, without changing existing keys:
  - `label` and `pdf`.
  - `udl.{revisionId, label, number, effectiveDate, revisionDate, publishedAt, stateAtExport, contentVersion, changeSummary, classification, compliance, complianceTagsUsed, ssiTopics, applicability, ownerDepartment, contentFormat, download, previousRevision, counts, source, outline, packageSha256, contentSha256, nodesSha256, delivery, installedAt, files}`.

### Where installed revisions show up (no changes to these endpoints)

| Feature | How |
|---|---|
| Library, revision status | `GET /api/documents/`: the new `DocumentVersion`, with status from Chicago `effectiveDate`. Tested for upcoming → current → superseded. |
| XML reader | `.../revisions/<n>/navigation/` and `.../topics/<id>/` (tested) |
| PDF reader | `.../revisions/<n>/pdf/` serves `metadata.pdf`. The package store's `pdf/` folder was added to the allowed PDF folders. Tested. |
| Search | `search.published_documents()` indexes the current revision only, so an upcoming one appears on its effective date. Tested. |
| Comparison, annotation carry-forward | `GET /api/documents/<doc>/changes/?from=&to=` compares by node ID across installed revisions (tested). Annotations are keyed by node ID, which installation keeps. The package's `changes.json` is stored and readable with `installer.read_installed_json(version, "changes.json")`. |
| Offline | `.../revisions/<n>/offline-package/` (tested) |
| Revision alerts | `GET /api/integration/events/` (below) |

## Pilot-app endpoints added (`/api/integration/`)

All of these need a signed-in account (the existing `SignedTokenAuthentication`/`TokenAuthentication`) and `UDL_INTEGRATION_ENABLED=1`. Without sign-in they return 401; with the integration off they return 403. None returns manual content, the token or the base URL.

| Method | Route | Response |
|---|---|---|
| GET | `status/` | `{enabled, configured, pollIntervalSeconds, lastEventsPoll, packages: {offered, installed, failed}, acknowledgmentsPending, syncRunning, staleMarkings}` |
| GET | `packages/` | `{packages: [{revisionId, docId, revision, title, label, effectiveDate, download, status: offered\|installed\|failed, source: api\|file, requestedAt, installedAt, deliveredAt, acknowledged, error}]}` |
| POST | `packages/<revisionId>/download/` | A pilot chooses a `user` package. It is installed and acknowledged synchronously. Returns 200 `{package, errors}` when installed, 502 when installation failed, 503 when the portal can't be reached, 404 when not offered, 409 `sync_in_progress` when a sync cycle holds the lock for more than 15 s. |
| GET | `events/?after=<localId>` | `{events: [{localId, id, type, at, docId, revision, revisionId, label, effectiveDate, download, receivedAt}]}`, newest first, up to 200 |
| GET | `forms/` | `{forms: [form]}`: the portal's open forms, fetched on each call. A form with a `docId` shows only to callers who can read that manual. |
| GET | `forms/<id>/` | `{form, submittedBy}`. `submittedBy` is the name the portal will record, built from the account. 404 `form_not_found`. |
| POST | `forms/<id>/submissions/` | Body `{answers: {fieldId: value}}`. See "Forms" below. |

Frontend contract (for the Main Coordinator, since no frontend files were changed):

- Alert pilots on each new event from `events/`. Keep the highest `localId` seen and send it as `after`.
- List `packages/` entries with `download == "user"` and `status != "installed"`, each with a Download button that POSTs to `.../download/`.
- Show `metadata.label` (when present) instead of "Rev N". Keep ordering by `revision`.
- Show an SSI marking for topics in `metadata.udl.ssiTopics`. Compliance filtering can use `metadata.udl.compliance` (the tag list) and `nodes.json`. An endpoint that serves the stored `nodes.json` is not built yet; see limitations.

## Environment variables

| Variable | Default | Meaning |
|---|---|---|
| `UDL_INTEGRATION_ENABLED` | off | `1` turns on the commands and the `/api/integration/` endpoints |
| `UDL_BASE_URL` | none | The portal's back end, for example `http://localhost:8000` or `http://<host>:8000` (no trailing slash needed) |
| `UDL_EFB_TOKEN` | none | The consumer token. Keep it secret: never commit it or put it in front-end code. |
| `UDL_REQUEST_TIMEOUT` | `30` | Seconds, for JSON routes |
| `UDL_DOWNLOAD_TIMEOUT` | `300` | Seconds, for `package.zip` |
| `UDL_POLL_INTERVAL` | `45` | Seconds between cycles with `--loop`. Values below 30 are raised to 30 (spec 6). |
| `UDL_MAX_RETRIES` | `3` | Retries for network errors, 5xx and 429, with backoff of 1, 2, 4 s |
| `UDL_MAX_PACKAGE_BYTES` | 64 MiB | Download limit. The largest sample package is about 3.7 MB. |
| `UDL_MAX_UNCOMPRESSED_BYTES` | 256 MiB | Expanded limit. The largest sample package is about 10 MB. |
| `UDL_MAX_INSTALL_ATTEMPTS` | `5` | Automatic retries of a failing package. A pilot request always retries. |
| `UDL_SYNC_LOCK_SECONDS` | `900` | How long before a sync lock left by a crashed process can be taken over (at least 60) |
| `UDL_STORE_DIR` | `backend/udl_store` | Must be inside the project folder. It is in `.gitignore`. |
| `EFB_REVISION_TIME_ZONE` | `America/Chicago` | The zone where effective dates change |

## Commands for the live connection

Run from `backend/`, with the token pasted from the private channel. It is never written to a file in the repository:

```sh
export UDL_INTEGRATION_ENABLED=1
export UDL_BASE_URL=http://<team-a-host>:8000
read -rs UDL_EFB_TOKEN && export UDL_EFB_TOKEN       # paste, then Enter
python manage.py migrate
python manage.py udl_check                 # acceptance tests 1 and 3: consumer name, packages, events
python manage.py udl_sync                  # one cycle: events, packages, install, ack
python manage.py udl_sync --loop           # every UDL_POLL_INTERVAL seconds (Ctrl-C stops)
python manage.py udl_install <revisionId>  # install a user-download package now
python manage.py udl_import ~/outbox/      # file-based fallback (spec 16)
```

Raw acceptance checks from spec 20, which also send the token only in the header:

```sh
curl -i -H "Authorization: Bearer $UDL_EFB_TOKEN" "$UDL_BASE_URL/api/public/packages/"
curl -i "$UDL_BASE_URL/api/public/packages/"        # expect 401 with WWW-Authenticate: Bearer
```

Afterwards: `unset UDL_EFB_TOKEN`. Because a LAN connection over plain HTTP exposes the token, ask Team A to deactivate the consumer and issue a new one.

## Open items for Team A

1. **`compliance` attributes in `content.xml`: resolved 30 November 2026.** Team A confirmed that its XSD (`backend/core/schema/sample-fltpub.xsd`, branch add/fixes 23e6090) is authoritative. It is the client's schema plus an optional `compliance` attribute (`xs:NMTOKENS`) on chapters, sections, topics and blocks. We validate against a copy, `backend/documents/schema/udl-fltpub.xsd`, and the client's `sample-data/schema/sample-fltpub.xsd` stays unchanged. See "Compliance attributes and the XSD".
2. The network path (spec 4.1/22.3), the consumer name and the token handover through a private channel.
3. Confirm with Team A that packages for user-download documents appear in `packages` with `download: "user"`, so acceptance test 8 can be shown.
4. Run acceptance tests 9–11 (changes key, annotation cases, deep links) against FM-S100 packages from Team A's server. These use the client's sample files, not the synthetic test data.
5. A PDF-only package is parsed with the existing bulletin parser (`pdf_only.parse_pdf`), which expects the sample bulletins' layout. A bulletin with another layout would be refused rather than installed with no structure. Alternatively, the manifest's `outline` could be used instead.

## Forms (spec 13, acceptance test 13)

Code: `udl_integration/forms.py` and the forms views in `udl_integration/views.py`. Every route needs sign-in and `UDL_INTEGRATION_ENABLED=1` (401 or 403 otherwise). Errors use the usual envelope, `{"error": {"code", "message", "details"}}`.

Form shape (from `GET /api/public/forms/`, checked before it is shown):

```json
{"id": 2, "title": "Station irregularity report", "description": "…", "docId": null,
 "fields": [{"id": "f1", "label": "Flight number", "kind": "text", "required": true, "help": "", "choices": []},
            {"id": "f5", "label": "Severity", "kind": "choice", "required": true, "help": "", "choices": ["Low", "High"]}]}
```

A form with an unknown `kind` or an empty choice list is left out and logged, not shown half-working.

Submitting, `POST /api/integration/forms/<id>/submissions/` with `{"answers": {"f1": "XY123", "f2": "2026-12-02", "f3": true, "f4": 1200.5, "f5": "High", "f6": "…"}}`:

| Kind | Value |
|---|---|
| `text` | string, at most 10,000 characters |
| `long_text` | string, at most 50,000 characters |
| `number` | JSON number, not a string or boolean |
| `date` | `"YYYY-MM-DD"`, and a real date |
| `choice` | exactly one of `choices`; otherwise "Choose one." |
| `yes_no` | `true` or `false`; otherwise "Choose yes or no." |

An optional field can be left out, `null` or `""`. A required field that is blank gets "This field is required." (a `yes_no` gets "Choose yes or no.").

| Response | When |
|---|---|
| 201 `{formId, id, submittedAt, submittedBy}` | The portal accepted it |
| 400 `invalid_form`, with `details.fields` keyed by field id, `answers`, `submittedBy` or `form` | Our checks (all errors at once). The portal's own 400s arrive in the same shape, for example `{"form": ["This form changed while it was open. Open it again and fill it in again."]}`. A body containing `submittedBy` or any key other than `answers` is also refused. |
| 404 `form_not_found` | The form is closed, unknown, or tied to a manual the caller can't read |
| 503 `submission_outcome_unknown` | The portal didn't confirm. The submission is **not** retried, because the portal may have filed it. The pilot should check with the recipients before resending. |
| 502 `portal_refused` / `portal_bad_response`; 503 `portal_unavailable` / `portal_not_configured` | Connection or credential problems. The token is never shown. |

`submittedBy` is always built on the server from the signed-in account: `Full Name (username)` for a Django account with a name, otherwise the account id, for example `P-100`. It is cut to 120 characters. The browser can't set it. The portal can't verify the pilot's name (spec 13); the pilot app vouches for it through sign-in.

## Marking-only updates (`contentVersion`)

Team A changes `contentVersion` only for markings made in the portal (SSI), never for text, and a marking change doesn't release a new package (spec 8). Two paths handle it:

1. **During each sync** (`udl_integration/markings.py`): `GET /api/public/documents/` reports `contentVersion` for each document's `inForce` and `upcoming` revisions. When it differs from the installed `metadata.udl.contentVersion`, the sync:
   - fetches `GET /api/public/revisions/{id}/` (the manifest, for `contentVersion`, `compliance` and `classification`) and `GET /api/public/revisions/{id}/tree/`;
   - checks that the tree is for the same document and revision and names exactly the installed chapter, section and topic IDs, and every installed block ID;
   - updates `ssiTopics`, `complianceTagsUsed`, `compliance`, `classification` and `contentVersion` in one transaction;
   - replaces the stored `nodes.json` after commit.

   Content rows, node IDs and annotations are not touched. If any step fails, the old markings stay, `metadata.udl.markingsStale = {portalContentVersion, since, error}` is set, `status/` counts it in `staleMarkings`, and the next cycle retries.
2. **A re-released package with the same text, PDF and effective date** updates metadata and the package folder without re-ingesting. A changed PDF or text takes the full install path. Different text under an installed revision number is still refused.

Limit: the documents list carries `contentVersion` only for in-force and upcoming revisions. A marking change on a superseded revision isn't seen. Superseded revisions open only for `EFB_HISTORY_ROLES`.

## SSI: what is and isn't protected

- **Source:** `ssi: true` on topics in `nodes.json` and the tree (spec 5.2). The installer and the marking refresh store those topic IDs in `metadata.udl.ssiTopics`, and the reader marks those topics (built on the integration branch). The whole-manual SSI marking isn't in the package yet (spec 5.2), so it can't be shown.
- **Marking, not authorization:** the pilot app shows SSI. It does not restrict SSI topics beyond the existing fleet, history and overlap access rules. Every pilot who can read a manual can read its SSI topics, online and offline. Spec 4.2 says the consumer token reads all released content including SSI, and spec 5.2 says "protection and marking on the device are the pilot app's responsibility". **Who may read SSI on the pilot side has not been defined by Team A or the client.** It can't be validated or built without that policy.
- **Staleness:** a topic newly marked SSI is unmarked until the next successful refresh. While a refresh is failing, the revision is flagged `markingsStale`, which the reader could show as a warning. Devices that saved a manual offline keep the markings they downloaded until they download it again.
- **Token:** server-side only. It never reaches the browser, logs or the database (tested).

## Compliance attributes and the XSD (investigation)

Reproduced with the synthetic manual (`backend/udl_integration/tests/factory.py`) against `sample-data/schema/sample-fltpub.xsd`:

| Change to a valid `content.xml` | Result |
|---|---|
| none | valid |
| `<chapter id="fmt1-c01" number="01" compliance="IOSA">` | `Element '{urn:sample:fltpub:1.0}chapter', attribute 'compliance': The attribute 'compliance' is not allowed.` |
| the same on `section`, `topic` (`compliance="IOSA ETOPS"`) or `para` | the same error for that element |
| `ssi="true"` on a topic | `… attribute 'ssi': The attribute 'ssi' is not allowed.` |

Why: the XSD declares only `id` and `number` on chapter, section and topic, only `id` on blocks (plus the MEL attributes), and no `xs:anyAttribute`. None of the eight sample XML files uses `compliance`. Spec 9 is inconsistent with itself: the tree lists `compliance?` on every element, but it also says the file is "validated against the client's `sample-fltpub.xsd`", and "the client's production schema, SSI attribute, link attribute and compliance attribute will be confirmed separately; the format version will change with them".

Earlier decision (until 30 November): the XSD stayed unchanged until an authoritative schema existed.

**Resolution, 30 November 2026.** Team A confirmed its extended XSD as authoritative: the client's schema plus `<xs:attribute name="compliance" type="xs:NMTOKENS"/>` on the eight element types, and nothing else. `documents/xml_validation.py` now validates against a copy of it, `backend/documents/schema/udl-fltpub.xsd`; `CLIENT_XSD_PATH` keeps the client's original. Secure parsing, permanent-ID, cross-reference and ingestion checks are unchanged. Every client sample is still valid, and Team A's `WOM_Rev9_compliance-test.xml` is now accepted. `ssi` is still refused, because SSI is carried per topic in `nodes.json` and is not an XML attribute. A comma-separated compliance value is refused too. `documents.tests.AuthoritativeSchemaTests` pins that compliance is the only difference between the two schemas.

## Synchronization lock

`udl_integration/locking.py`: a lease row (`SyncCursor` name `sync.lock`). It is taken with one conditional UPDATE, which is atomic on SQLite and PostgreSQL, and there is no long transaction and no new infrastructure.

- `run_cycle` takes it and skips with `skipped: "Another synchronization is running."` if it's held.
- A pilot download request waits up to 15 s, then returns 409.
- The holder renews the lease between packages. It's released in `finally`, so a failure releases it. A crashed holder's lease can be taken over after `UDL_SYNC_LOCK_SECONDS`.
- Installation is idempotent and acknowledgment is idempotent on the portal anyway, so the lock removes duplicate downloads and ack calls rather than being the only guard.

## Known limitations

- Polling runs as a management command (`udl_sync --loop`), not inside the web server. Run it as a separate process during the demonstration.
- `POST .../download/` installs inside the request, which can take seconds for large packages.
- `nodes.json` page numbers (`pdfPage`) are stored but not served. The PDF reader still maps nodes through the PDF outline, as it does today.
- Pilot alerts are only stored and served (`events/`). There are no push notifications, which the spec does not require.
- Forms are fetched from the portal on each request (no cache), so the forms screen needs the portal to be reachable.

## Notes for the Main Coordinator's merge

New app `backend/udl_integration/` has its own migration, `udl_integration/0001_initial`, which depends only on `documents`. Nothing changes in the `documents` migrations.

Shared files touched:

| File | Change |
|---|---|
| `backend/config/settings.py` | `"udl_integration"` added to `INSTALLED_APPS`. A `UDL_*` and `EFB_REVISION_TIME_ZONE` block added at the end of the file. |
| `backend/config/urls.py` | `include` import and `path("api/integration/", include("udl_integration.urls"))` |
| `backend/documents/revision_status.py` | `current_date()` uses the America/Chicago date (spec 5.2) |
| `backend/documents/pdf_rendition.py` | `_allowed_pdf_roots()` adds `UDL_STORE_DIR/pdf` to the PDF-only folders |
| `backend/documents/test_api.py` | The date-provider test now expects the Chicago zone |
| `.gitignore` | `backend/udl_store/` |

When this is merged onto `integration/final-2026-11-29`, the new `/api/integration/` endpoints need sign-in already. If fleet access (`documents/access.py`) should also filter which packages and events a pilot sees, apply `access.reader_for` in `udl_integration/views.py`. Installed revisions themselves are read through the existing document views, so they get the coordinator's access checks automatically.

## Changes on the integration branch (30 November 2026)

From the acceptance review against specification v1.0:

| Item | Status |
|---|---|
| Test 8, user downloads and alerts in the app | Built. The library shows "New releases": the latest publish events and the manuals waiting for the pilot, each with a Download button (`frontend/src/components/AdminPortalReleases.tsx`). Shown only with sign-in on and the integration enabled |
| Test 11, deep links by date | Built. `GET /api/documents/{docId}/resolve-node/?nodeId=&on=YYYY-MM-DD` resolves in the revision in force on that date, with the same access checks; 404 "No released revision of {docId} is in force on {date}." when none is |
| Spec 5.2, date labels | Built. Revisions show the portal's label, for example "01 DEC 2026 (Rev 3)", when present |
| Spec 5.2 and 14, SSI | Built. Topics the portal marked SSI carry `"ssi": true` in the topic and navigation payloads (only when marked, so contract payloads are unchanged) and show an SSI marking in the reader |
| New-manual applicability | Built. Each sync reads `GET /api/public/documents/` and stores `applicability` on the package; pilots see packages and events for their fleet and ALL; unknown applicability is hidden from pilots |
| Acknowledgment refused as "not released" | Fixed. It is recorded and not retried every cycle; it is retried when the package appears in the packages list |
| Test 13, forms | Backend built on `feature/team-a-acceptance-completion` (see "Forms"); the frontend screen is Terminal 1's |
| Marking-only updates (new `contentVersion` without a new release) | Built on `feature/team-a-acceptance-completion` (see "Marking-only updates") |
| `compliance=` attributes in `content.xml` | Accepted (Team A's authoritative XSD, 30 November). `ssi=` is still refused |

For the live run, set `UDL_POLL_INTERVAL=30`.

From 1 December 2026 (Chicago), FM-S100 Rev 3 is in force and Rev 2 is superseded. Superseded revisions open only for roles in `EFB_HISTORY_ROLES` (administrators by default). So run acceptance test 11 (the seven samples with `on=2026-07-15`) signed in as A-001: a pilot account gets 404 "revision not found" for that date, by design. Without `on=`, pilots resolve the same links in Rev 3.

## Live acceptance runbook (1 December 2026)

Status key: **M** = verified with mocked responses and synthetic packages only. **L** = confirmed against Team A's live system. All 14 tests passed live on 30 November 2026, against Team A's branch `add/fixes` at commit `23e6090`. The evidence is in [team-a-live-runbook.md](team-a-live-runbook.md). The marking-only `contentVersion` refresh could not be run live, because Team A allows marking changes only on drafts.

### 0. Start (repository root, terminal 1)

Our backend runs on **8001**, because Team A uses 8000.

```sh
source backend/.venv/bin/activate
python backend/manage.py migrate                       # includes udl_integration 0001-0002
(cd backend && python manage.py test udl_integration)  # expect OK
(cd backend && EFB_DEMO_PASSWORD='<local demo password>' python generate_demo_accounts.py)
export UDL_INTEGRATION_ENABLED=1 UDL_POLL_INTERVAL=30
export UDL_BASE_URL=http://<team-a-host>:8000          # agreed network path
read -rs UDL_EFB_TOKEN && export UDL_EFB_TOKEN         # paste from the private channel
EFB_ANNOTATION_SYNC_ENABLED=1 python backend/manage.py runserver 127.0.0.1:8001
```

Terminal 2 needs the same `export` lines, then `cd backend`. Terminal 3: `cd frontend && VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npm run dev`.

To call our endpoints from a shell:

```sh
TOKEN=$(curl -s -X POST -H 'Content-Type: application/json' -d '{"username":"P-100","password":"<pw>"}' http://127.0.0.1:8001/api/auth/login/ | python -c 'import json,sys;print(json.load(sys.stdin)["token"])')
curl -s -H "Authorization: Token $TOKEN" http://127.0.0.1:8001/api/integration/status/
```

Preloaded sample revisions are optional. Packages for the same revision with the same text are adopted in place, keeping node IDs and annotations.

### The 14 tests

| # | Do | Expect | Status |
|---|---|---|---|
| 1 | `python manage.py udl_check` | `Consumer: <name Team A gave>`, the released packages with `revisionId`/`download`, an events count and `next` | M; L |
| 2 | `curl -i "$UDL_BASE_URL/api/public/packages/"` and the same with `-H "Authorization: Bearer wrong"` | 401 and `WWW-Authenticate: Bearer` on both. `UDL_EFB_TOKEN=wrong python manage.py udl_check` prints `UdlAuthError … 401` | M (our handling); L (header) |
| 3 | Covered by `udl_check` (first call without `since`) | `Events in the last 30 days: N; next=<timestamp>` | M; L |
| 4 | `python manage.py udl_sync` | JSON `installed: [ids]`, `errors: []`. Files under `backend/udl_store/packages/<docId>/`. A checksum failure appears in `errors` as `<file> does not match its checksum` and nothing is installed | M; L (real ~3.7 MB package) |
| 5 | The same `udl_sync`, then run it again | `acknowledged: [ids]` the first time, `[]` the second. Team A's Distribution page shows "delivered". The raw repeat, `curl -X POST … /api/public/ack/ -d '{"revision": <id>}'`, returns 200 with the same `deliveredAt` | M; L |
| 6 | `curl -i -X POST -H "Authorization: Bearer $UDL_EFB_TOKEN" -H 'Content-Type: application/json' -d '{"revision": <id Team A confirms is NOT released to us>}' "$UDL_BASE_URL/api/public/ack/"` | 404 naming our consumer. Don't use a real released id, since that would acknowledge it | M; L |
| 7 | Terminal 2: `python manage.py udl_sync --loop`. Team A publishes and releases a revision | A new entry in `new_events` within about 35 s, the package installed and acknowledged (or listed under `waiting_for_pilot`), and the "New releases" panel shows it | M; L |
| 8 | A user-download document | `udl_sync` lists it under `waiting_for_pilot` and doesn't download it. A pilot presses Download in "New releases", or `curl -X POST -H "Authorization: Token $TOKEN" http://127.0.0.1:8001/api/integration/packages/<id>/download/`, or `python manage.py udl_install <id>`. Expect 200, `status: installed`, `acknowledged: true` | M; L |
| 9 | `diff <(python -m json.tool backend/udl_store/packages/FM-S100/0003-*/changes.json) <(python -m json.tool sample-data/revision-keys/FM-S100_Rev2_to_Rev3.json)`, or compare the seven lists by eye if the key's layout differs | Same IDs in topics added, removed, moved, modified and renumbered, and blocks added, removed and modified. Our own comparison already matches the key (existing tests) | M (ours); L (Team A's file) |
| 10 | In `python manage.py shell`, for each case in `sample-data/revision-keys/annotation_test_cases_Rev1_to_Rev2.json`: `from udl_integration.client import UdlClient; UdlClient().classify("FM-S100", 1, 2, "<node>")` | Each `case` matches the key, and our app shows the same handling | M (ours); L (theirs) |
| 11 | Signed in as **A-001**: `/api/documents/FM-S100/resolve-node/?nodeId=<id>&on=2026-07-15` for each of the seven in `sample-data/deep_link_samples.json` | Each returns the expected number and title. A pilot gets 404 for this date after 1 December, by design | M; L |
| 12 | Put a note on a block that is in `blocks.removed` (key `FM-S100_Rev2_to_Rev3.json`) in 15 JUL 2026, then install 01 DEC 2026 | The note moves to the orphaned list and the pilot is notified | M; L |
| 13 | As P-100: `curl -s -H "Authorization: Token $TOKEN" http://127.0.0.1:8001/api/integration/forms/`, then `curl -s -X POST -H "Authorization: Token $TOKEN" -H 'Content-Type: application/json' -d '{"answers": {…}}' http://127.0.0.1:8001/api/integration/forms/<id>/submissions/` (or the forms screen, once built) | 201 `{formId, id, submittedAt, submittedBy: "P-100"}`, and the submission appears in the recipients' inbox in the admin portal. A missing required field returns 400 with `details.fields` | M (backend); L; frontend pending |
| 14 | Team A exports to the outbox; then `python manage.py udl_import <outbox folder>` | `installed: <docId> <label> … from <file>` for each file. The next `udl_sync` (once reachable) links each to its `revisionId` and acknowledges it only if Team A hasn't already recorded delivery | M; L |

### Marking-only update check (spec 8)

Ask Team A to change an SSI marking on a delivered revision, which raises its `contentVersion`. On the next `udl_sync`:
- Expect `markings_refreshed: [revisionId]`.
- `status/` shows `staleMarkings: 0`.
- The reader marks the newly marked topic SSI.
- Node IDs and notes are unchanged.

If the JSON has an error starting `Markings for …`, the revision is flagged stale and retried each cycle.

### Failure recovery

| Symptom | Action |
|---|---|
| `UdlAuthError … 401` | The token is wrong or deactivated. Ask Team A for a new consumer, `read -rs UDL_EFB_TOKEN` again |
| `UdlNetworkError` / timeouts | Check host, port and firewall. `curl -i $UDL_BASE_URL/api/public/packages/` should get 401, not hang. Otherwise use the file fallback (test 14) |
| `skipped: "Another synchronization is running."` | Another `udl_sync` is running. Stop it; a lease left by a crash frees itself after `UDL_SYNC_LOCK_SECONDS` |
| Package `failed` with a checksum or identity error | It is retried automatically, up to 5 times. Send the error text to Team A. A pilot's Download retries regardless |
| `content.xml was refused … attribute '<x>' is not allowed` | Team A's XML carries an attribute outside its own authoritative XSD (`compliance` is allowed). Send Team A the message and line |
| Ack failed | It is retried next cycle without reinstalling. "Not released to this app" waits until the package is listed |
| Forms 503 `submission_outcome_unknown` | Don't resubmit blindly. Ask Team A whether it arrived in the inbox |

Afterwards: `unset UDL_EFB_TOKEN` in every terminal and ask Team A to deactivate the consumer.

### Still needed from Team A

1. Host, port and network path; a demo consumer token through a private channel; the consumer name.
2. Released packages: one automatic, one user-download, FM-S100 15 JUL 2026 and 01 DEC 2026, and a PDF-only bulletin.
3. A revision id not released to us (test 6).
4. Resolved: `content.xml` may carry `compliance`, validated against Team A's XSD. SSI is not an XML attribute.
5. An open form with a recipient (test 13), and confirmation of their 400 message format.
6. The pilot-side SSI policy: who may read SSI topics, and whether offline storage of SSI is allowed.
7. An outbox pickup for the file fallback (test 14).
8. A marking change on a delivered revision, to show the `contentVersion` refresh.
