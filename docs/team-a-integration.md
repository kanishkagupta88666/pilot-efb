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
- Identity is checked across `manifest`, `nodes.json` (`docId`, `revision`), `changes.json` (`docId`, `toRevision`, `fromRevision` = `previousRevision`), `content.xml` meta (`docId`, `revision`, `effectiveDate`) and the portal's listing (`docId`, `revision`). The revision is identified by `docId` and `number`, never by the file name.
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
| GET | `status/` | `{enabled, configured, pollIntervalSeconds, lastEventsPoll, packages: {offered, installed, failed}, acknowledgmentsPending}` |
| GET | `packages/` | `{packages: [{revisionId, docId, revision, title, label, effectiveDate, download, status: offered\|installed\|failed, source: api\|file, requestedAt, installedAt, deliveredAt, acknowledged, error}]}` |
| POST | `packages/<revisionId>/download/` | A pilot chooses a `user` package. It is installed and acknowledged synchronously. Returns 200 `{package, errors}` when installed, 502 when installation failed, 503 when the portal can't be reached, 404 when not offered. |
| GET | `events/?after=<localId>` | `{events: [{localId, id, type, at, docId, revision, revisionId, label, effectiveDate, download, receivedAt}]}`, newest first, up to 200 |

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

1. **`compliance` attributes in `content.xml`.** Spec 9 puts `compliance="IOSA ETOPS"` on elements, but our copy of `sample-data/schema/sample-fltpub.xsd` does not allow that attribute (none of the sample XML files uses it). A package whose `content.xml` carries it is refused at XSD validation. This is tested and pinned in `test_compliance_attributes_in_content_xml_are_refused_by_the_local_schema`. Confirm with Team A whether their `content.xml` will include it. If it will, add `<xs:attribute name="compliance" type="xs:string" use="optional"/>` to the chapter, section, topic and block types in the XSD (or take Team A's XSD), then update that test.
2. The network path (spec 4.1/22.3), the consumer name and the token handover through a private channel.
3. Confirm with Team A that packages for user-download documents appear in `packages` with `download: "user"`, so acceptance test 8 can be shown.
4. Run acceptance tests 9–11 (changes key, annotation cases, deep links) against FM-S100 packages from Team A's server. These use the client's sample files, not the synthetic test data.
5. A PDF-only package is parsed with the existing bulletin parser (`pdf_only.parse_pdf`), which expects the sample bulletins' layout. A bulletin with another layout would be refused rather than installed with no structure. Alternatively, the manifest's `outline` could be used instead.

## Forms and compliance (inspected, not built)

- Forms (spec 13): the client has `forms()` and `submit_form()`. `submit_form` is never retried, because a submission isn't idempotent. No endpoint or UI is built. A pilot-app endpoint would need to take the signed-in pilot's name as `submittedBy` (at most 120 characters) and return the portal's field errors as they are.
- Compliance: the tag list and SSI topics are kept in metadata, and the full `nodes.json` is stored. A filter in the reader is frontend work.

## Known limitations

- Polling runs as a management command (`udl_sync --loop`), not inside the web server. Run it as a separate process during the demonstration.
- `POST .../download/` installs inside the request, which can take seconds for large packages.
- `nodes.json` page numbers (`pdfPage`) are stored but not served. The PDF reader still maps nodes through the PDF outline, as it does today.
- Pilot alerts are only stored and served (`events/`). There are no push notifications, which the spec does not require.
- Concurrent `udl_sync` processes are not locked against each other. Run only one.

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
| Test 13, forms | Not built. `UdlClient.forms()` and `submit_form()` exist; no endpoint or screen |
| Marking-only updates (new `contentVersion` without a new release) | Not built. Needs a comparison of the documents list with the stored `contentVersion` |
| `compliance=` attributes in `content.xml` | Open with Team A: the local `sample-fltpub.xsd` refuses them |

For the live run, set `UDL_POLL_INTERVAL=30`.

From 1 December 2026 (Chicago), FM-S100 Rev 3 is in force and Rev 2 is superseded. Superseded revisions open only for roles in `EFB_HISTORY_ROLES` (administrators by default). So run acceptance test 11 (the seven samples with `on=2026-07-15`) signed in as A-001: a pilot account gets 404 "revision not found" for that date, by design. Without `on=`, pilots resolve the same links in Rev 3.
