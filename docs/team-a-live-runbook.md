# Team A live integration runbook (Monday 30 November 2026)

For the live connection to the admin portal today, ahead of the client meeting on 2 December. The background is in [team-a-integration.md](team-a-integration.md). Integration spec: v1.0, 24 November 2026, format `udl-release/1`.

**M** = verified with mocked responses and synthetic packages only. **L** = confirmed against Team A's live system.

## Results of the live run (30 November 2026)

Team A ran branch `add/fixes` at commit `23e6090`. **All 14 acceptance tests in section 5 passed live (L).** Evidence for each test:

| # | Evidence |
|---|---|
| 1 | `udl_check` printed `Consumer: Team B pilot app` and the 9 released packages |
| 2 | No token and a wrong token: 401 with `WWW-Authenticate: Bearer`; `udl_check` with a wrong token: `UdlAuthError … 401` |
| 3 | `events/`: 200 with `events` and `next`; the cursor is stored as `events.next` |
| 4 | First `udl_sync`: 8 automatic packages installed and acknowledged, the user package waiting, `errors: []`; every file's SHA-256 matched the manifest when recomputed independently |
| 5 | Repeat acknowledgment: 200 with the same `deliveredAt` |
| 6 | Revisions in review, published but not released, and nonexistent: 404 each |
| 7 | WOM rev 8 published and released live: its `scheduled` event was picked up, and it was installed and acknowledged 16.7 s after release |
| 8 | MEL-S100 stayed `offered` until P-100 requested it, then 200 `installed`, `acknowledged: true`; P-200: 404 |
| 9 | Team A's change records and Pilot EFB's comparison both match the client's keys on all seven lists, for rev 1→2 and rev 2→3 |
| 10 | Team A's classifier and Pilot EFB's annotation status agree with all four cases |
| 11 | All seven deep links resolved as P-100 and as A-001; P-200 refused |
| 12 | The note on `fm100-p00158` is listed under "Removed in Revision 3" with its original text |
| 13 | 201 with `submittedBy: "P-100"`; the four answers appeared unchanged in the recipient's inbox; invalid answers and a client-supplied `submittedBy` got 400 |
| 14 | FOM rev 13 imported from a file, then linked on its API release without reinstalling and acknowledged once. A package file from Team A's own outbox installed with matching checksums; its acknowledgment stayed parked because it was not released to this consumer |

Two defects on the Pilot EFB side were found and fixed:

- **Compliance attribute refused.** Validation now uses Team A's authoritative XSD, which adds an optional `compliance` attribute (section 8).
- **XML effective date required to match.** The installer required the XML's effective date to equal the date chosen at publication. It now takes the date from the manifest.

**Not testable live:** the `contentVersion` marking refresh in section 6. Team A's system allows SSI and other marking changes only on drafts, so a published revision's `contentVersion` never changes. That refresh is validated with simulated responses only. Live, an SSI marking made on a draft arrived with the published revision and was shown on that topic only.

For the integrated demonstration setup, see [DEMO_RUNBOOK.md](DEMO_RUNBOOK.md).

## Dates that matter today

- Today in Chicago it is 30 November. **FM-S100 15 JUL 2026 (rev 2) is current and 01 DEC 2026 (rev 3) is upcoming** until midnight Chicago tonight, which is 06:00 UTC on 1 December. A rev 3 package installed today shows as upcoming, which is correct. Team A's `in_force` event for it is dated 06:00 UTC on 1 December.
- So today **test 11 works for a pilot account (P-100)** with `on=2026-07-15`. On 2 December rev 2 is superseded, so run it as A-001 for the client meeting.
- A revision Team A publishes live with a **future** date demonstrates `scheduled`; one with **today's** date demonstrates `published`. The date must be later than the document's previous release.

## 1. Environment (repository root; do this in every terminal)

```sh
source backend/.venv/bin/activate
export UDL_INTEGRATION_ENABLED=1
export UDL_BASE_URL='http://<host given by the user>:<port>'   # no trailing slash
export UDL_POLL_INTERVAL=30          # spec minimum; events appear within about 35 s
read -rs UDL_EFB_TOKEN && export UDL_EFB_TOKEN   # paste the token, press Enter; nothing is echoed
# Optional; defaults shown:
# UDL_REQUEST_TIMEOUT=30 UDL_DOWNLOAD_TIMEOUT=300 UDL_MAX_RETRIES=3 UDL_SYNC_LOCK_SECONDS=900
# UDL_MAX_PACKAGE_BYTES=67108864 UDL_MAX_UNCOMPRESSED_BYTES=268435456 UDL_STORE_DIR=backend/udl_store
```

Never put the token in a file, a commit, a chat, a screenshot or a slide. Our backend runs on port **8001**; Team A uses 8000.

## 2. Start

```sh
python backend/manage.py migrate
(cd backend && python manage.py test udl_integration)        # expect OK (132 tests)
EFB_ANNOTATION_SYNC_ENABLED=1 python backend/manage.py runserver 127.0.0.1:8001   # terminal 1
cd frontend && VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npm run dev                # terminal 2
cd backend                                                                         # terminal 3: commands below
```

Our own API from a shell, signed in as P-100. First run `read -rs EFB_DEMO_PASSWORD && export EFB_DEMO_PASSWORD` with the local demo password from `generate_demo_accounts.py`:

```sh
login() { curl -s -X POST -H 'Content-Type: application/json' -d "{\"username\":\"$1\",\"password\":\"$EFB_DEMO_PASSWORD\"}" http://127.0.0.1:8001/api/auth/login/ | python -c 'import json,sys;print(json.load(sys.stdin)["token"])'; }
P=$(login P-100); A=$(login A-001)
curl -s -H "Authorization: Token $P" http://127.0.0.1:8001/api/integration/status/
```

## 3. Connectivity smoke test (read-only: no download, no acknowledgment)

```sh
curl -s -o /dev/null -w '%{http_code}\n' "$UDL_BASE_URL/api/public/packages/"                     # 401
curl -s -D - -o /dev/null "$UDL_BASE_URL/api/public/packages/" | grep -i www-authenticate          # WWW-Authenticate: Bearer
curl -s -o /dev/null -w '%{http_code}\n' -H 'Authorization: Bearer wrong' "$UDL_BASE_URL/api/public/packages/"   # 401
for r in packages/ "events/" documents/ forms/; do
  printf '%-12s ' "$r"; curl -s -o /dev/null -w '%{http_code}\n' -H "Authorization: Bearer $UDL_EFB_TOKEN" "$UDL_BASE_URL/api/public/$r"
done                                                                                                # all 200
python manage.py udl_check        # Consumer: <name>; each package: revisionId, docId, label, download, delivered or not; events count; next
```

If the first `curl` hangs instead of answering 401, the network path is the problem; go to section 7. If an authenticated call returns 401, the token is wrong or deactivated.

## 4. IDs to collect before running the tests

Write these down from `udl_check` and Team A's Distribution page. **Never acknowledge a package by hand except in test 5.**

| What | Where | Value |
|---|---|---|
| Consumer name | `udl_check` line 1 | |
| Automatic package `revisionId` (docId, label) | `udl_check`, `download=automatic` | |
| User-download package `revisionId` | `udl_check`, `download=user` | |
| FM-S100 15 JUL 2026 (rev 2) `revisionId` | `udl_check` or `GET /api/public/documents/` | |
| FM-S100 01 DEC 2026 (rev 3) `revisionId` | as above | |
| PDF-only bulletin `revisionId` (for example BUL-26-01) | as above | |
| A `revisionId` **not released to us** | Team A must name it | |
| Open form `id`, its field ids, and its recipient | `GET /api/public/forms/` and Team A | |
| Revision whose SSI marking Team A will change | Team A | |

Fixed IDs from the client's sample files (FM-S100):

- Deep links, test 11, `sample-data/deep_link_samples.json`, with `on=2026-07-15`:

  | Node | Expected number and title |
  |---|---|
  | `fm100-t1193` | 01.10.1 New Sample Topic: Engine Anti-Ice |
  | `fm100-t0098` | 03.10.2 Flow: Wing Anti-Ice |
  | `fm100-t0196` | 03.50.5 Checklist: Speedbrake Handle |
  | `fm100-t0294` | 04.20.20 Checklist: Standby Instruments |
  | `fm100-t0391` | 05.40.7 Hydraulic System B Overview |
  | `fm100-t0488` | 06.10.5 Landing Gear Indication Overview |
  | `fm100-p00673` | a block inside 03.10.1 |

- Annotation cases, test 10, `annotation_test_cases_Rev1_to_Rev2.json`, rev 1 → 2:

  | Node | Case |
  |---|---|
  | `fm100-p10029` | unchanged |
  | `fm100-p00260` | changed |
  | `fm100-p01732` | moved |
  | `fm100-p00060` | removed |

- Change record, test 9: `FM-S100_Rev2_to_Rev3.json`. The seven lists are topics added (2), removed (2), moved (2) and modified (11), and blocks added (19), removed (12) and modified (11). Team A's file also has `renumbered` and `labelOnly`, which the key doesn't.
- Removed block for test 12, rev 2 → 3: `fm100-p00158` (any id in `blocks.removed` works).

## 5. The 14 acceptance tests

Run them in terminal 3 (`backend/`). In the commands below, `$PKG_ID`, `$NOT_OURS`, `$FORM_ID` and so on come from section 4.

| # | Command | Expected | Status |
|---|---|---|---|
| 1 | `python manage.py udl_check` | `Consumer:` matches Team A's consumer name | M; L |
| 2 | Smoke test lines 1–3 | 401 with `WWW-Authenticate: Bearer`. `UDL_EFB_TOKEN=wrong python manage.py udl_check` prints `UdlAuthError: … returned 401: This token is not valid or has been deactivated.` | M; L |
| 3 | `curl -s -H "Authorization: Bearer $UDL_EFB_TOKEN" "$UDL_BASE_URL/api/public/events/" \| python -m json.tool \| head -30` | 200 with `events` (oldest first) and `next` | M; L |
| 4 | `python manage.py udl_sync` | `"installed": [<automatic ids>]` and `"errors": []`. Checksum verification happens inside; a bad file shows `<name> does not match its checksum` and nothing is installed | M; L |
| 5 | Look at the `"acknowledged"` list from test 4, then: `curl -s -X POST -H "Authorization: Bearer $UDL_EFB_TOKEN" -H 'Content-Type: application/json' -d "{\"revision\": $PKG_ID}" "$UDL_BASE_URL/api/public/ack/" -w ' %{http_code}\n'` | 201 the first time (done by `udl_sync`), 200 with the same `deliveredAt` on the manual repeat. The Distribution page shows "delivered" | M; L |
| 6 | `curl -s -X POST -H "Authorization: Bearer $UDL_EFB_TOKEN" -H 'Content-Type: application/json' -d "{\"revision\": $NOT_OURS}" "$UDL_BASE_URL/api/public/ack/" -w ' %{http_code}\n'` | 404, `"… has not been released to <consumer> …"` | M; L |
| 7 | `python manage.py udl_sync --loop` (leave it running). Team A publishes and releases a new revision | Within about 35 s: `"new_events": ["<id>:published"]` or `":scheduled"`, then the package installed and acknowledged (or under `waiting_for_pilot`), and it appears in "New releases" in the app | M; L |
| 8 | With the loop running, check that the user package is in `"waiting_for_pilot"`. Then, as P-100, press Download in "New releases", or `curl -s -X POST -H "Authorization: Token $P" http://127.0.0.1:8001/api/integration/packages/$USER_PKG_ID/download/` | Not downloaded before the request. Then 200, `"status": "installed"`, `"acknowledged": true`. A 409 `sync_in_progress` means retry in a minute | M; L |
| 9 | The comparison script in section 5a | `all seven lists match` | M (our comparison); L (Team A's file) |
| 10 | The classify loop in section 5b | Four lines with `OK` | M (ours); L (theirs) |
| 11 | The deep-link loop in section 5c, as P-100 today (A-001 from 1 December) | Seven lines with `OK` | M; L |
| 12 | In the app, as P-100: open FM-S100 15 JUL 2026, add a note on block `fm100-p00158`, then open 01 DEC 2026 (installed in test 4 or 8) | The note shows in the orphaned list with its original text; the pilot is told | M (our logic); L (with Team A's rev 3) |
| 13 | Section 5d | 201 `{"formId", "id", "submittedAt", "submittedBy": "P-100"}`, and it appears in the recipient's inbox on Team A's side. A missing required field returns 400 with `details.fields` | M (backend); L |
| 14 | Section 7, file fallback | Each package reports `installed`; the next successful sync links it and acknowledges only if Team A has not already recorded delivery | M; L |

### 5a. Test 9: change record compared with the client's key

```sh
python manage.py shell -c '
import json, glob
from pathlib import Path
pkg = sorted(glob.glob("udl_store/packages/FM-S100/0003-*/changes.json"))[-1]
got, key = json.load(open(pkg)), json.load(open("../sample-data/revision-keys/FM-S100_Rev2_to_Rev3.json"))
ok = True
for group, lists in (("topics", ("added","removed","moved","modified")), ("blocks", ("added","removed","modified"))):
    for name in lists:
        ids = lambda xs: sorted(x if isinstance(x, str) else x["id"] for x in xs)
        same = ids(got[group][name]) == ids(key[group][name])
        ok &= same
        print(f"{group}.{name}: {len(got[group][name])} vs {len(key[group][name])}", "OK" if same else "DIFFERENT")
print("all seven lists match" if ok else "MISMATCH")'
```

### 5b. Test 10: Team A's classify compared with the key

```sh
python manage.py shell -c '
import json
from udl_integration.client import UdlClient
c, cases = UdlClient(), json.load(open("../sample-data/revision-keys/annotation_test_cases_Rev1_to_Rev2.json"))["cases"]
for case in cases:
    r = c.classify("FM-S100", 1, 2, case["anchorNodeId"])
    print(case["anchorNodeId"], case["case"], "->", r["case"], "OK" if r["case"] == case["case"] and r["guidance"] == case["expected"] else "DIFFERENT")'
```

Compare each line with what our app shows for the same note. `(cd backend && python manage.py test documents.test_annotations)` checks our side against the same four cases.

### 5c. Test 11: deep links by date

```sh
for pair in "fm100-t1193|01.10.1" "fm100-t0098|03.10.2" "fm100-t0196|03.50.5" "fm100-t0294|04.20.20" "fm100-t0391|05.40.7" "fm100-t0488|06.10.5" "fm100-p00673|03.10.1"; do
  n=${pair%%|*}; want=${pair##*|}
  got=$(curl -s -H "Authorization: Token $P" "http://127.0.0.1:8001/api/documents/FM-S100/resolve-node/?nodeId=$n&on=2026-07-15" | python -c 'import json,sys;d=json.load(sys.stdin);print(d.get("topic",{}).get("number") or d)')
  echo "$n $got $([ "$got" = "$want" ] && echo OK || echo "expected $want")"
done
```

Team A's resolver as a cross-check: `python manage.py shell -c 'from udl_integration.client import UdlClient; print(UdlClient().resolve("FM-S100","fm100-t0043","2026-07-15")["node"]["number"])'` should print 02.20.3; with `2026-12-01` it should print 03.50.4.

### 5d. Test 13: form submission

```sh
curl -s -H "Authorization: Token $P" http://127.0.0.1:8001/api/integration/forms/ | python -m json.tool     # note $FORM_ID and field ids/kinds
curl -s -H "Authorization: Token $P" http://127.0.0.1:8001/api/integration/forms/$FORM_ID/                 # "submittedBy": "P-100"
# Invalid on purpose (empty answers): expect 400 with details.fields for every required field.
curl -s -X POST -H "Authorization: Token $P" -H 'Content-Type: application/json' -d '{"answers": {}}' http://127.0.0.1:8001/api/integration/forms/$FORM_ID/submissions/ -w ' %{http_code}\n'
# Valid, using the real field ids: text "…", number 12, date "2026-11-30", choice exactly as listed, yes_no true/false.
curl -s -X POST -H "Authorization: Token $P" -H 'Content-Type: application/json' -d '{"answers": {"f1": "XY123", "f3": true}}' http://127.0.0.1:8001/api/integration/forms/$FORM_ID/submissions/ -w ' %{http_code}\n'
```

Send it **once**. A 503 `submission_outcome_unknown` means: ask Team A whether it arrived before sending it again.

## 6. contentVersion (marking-only) test

1. Check the starting point:
   ```sh
   python manage.py shell -c 'from documents.models import DocumentVersion as V; v=V.objects.get(document_id="<DOC>", revision=<N>); u=v.metadata["udl"]; print(u["contentVersion"], u["ssiTopics"][:10])'
   ```
2. Team A marks a topic SSI (or unmarks one) on that delivered revision in the admin portal. Its `contentVersion` goes up, and no new package is released.
3. Confirm the portal exposes it:
   ```sh
   curl -s -H "Authorization: Bearer $UDL_EFB_TOKEN" "$UDL_BASE_URL/api/public/documents/" | python -m json.tool | grep -n contentVersion
   ```
   If the value there didn't change, the refresh can't be triggered; this is a question for Team A.
4. `python manage.py udl_sync` → expect `"markings_refreshed": [<revisionId>]`.
5. Repeat step 1: the new `contentVersion` and SSI topic list. `status/` shows `"staleMarkings": 0`. The reader marks the topic SSI. Notes on that revision are unchanged.
6. If an error starting `Markings for …` appears instead, the revision is flagged stale and retried each cycle. `node IDs differ` means Team A changed more than markings, which needs a new revision.

## 7. Failure recovery and file fallback

| Symptom | Action |
|---|---|
| `curl` hangs or `UdlNetworkError` | Check the host and port (`nc -vz <host> <port>`), the firewall, and that Team A's server listens on the network and not only on localhost. Otherwise use the file fallback below |
| 401 on authenticated calls | Wrong or deactivated token. Team A issues a new consumer; run `read -rs UDL_EFB_TOKEN` again |
| 403 `machine credential of kind: efb` | Team A gave a user or authoring token, not an EFB consumer token |
| `skipped: "Another synchronization is running."` | A second `udl_sync` is running. Stop the extra one. A lease left by a crash frees itself after 15 minutes, or immediately with `python manage.py shell -c 'from udl_integration.models import SyncCursor; SyncCursor.objects.filter(name="sync.lock").update(value="")'` once you are sure nothing else is running |
| Package `failed` | Read `error` in `GET /api/integration/packages/` (as A-001) or the sync JSON. Checksum or identity errors: send the text to Team A; it is retried automatically up to 5 times. Schema errors: section 8 |
| Ack not confirmed | Retried next cycle without reinstalling. `Not released to this app` waits until Team A lists the package |
| Wrong content installed for a test | Don't edit the database. The importer refuses a different text under the same revision number. Ask Team A for a new revision |

**File fallback (spec 16, test 14).** Team A runs EFB pickup and sends us the outbox files `{docId}_{effectiveDate}.package.zip` through a private channel. Put them in a new empty folder outside the repository, then:

```sh
python manage.py udl_import /path/to/outbox/                         # verifies checksums, identity and schema like an API install
python manage.py udl_import --revision-id <id> /path/to/one.package.zip   # when Team A tells us the id
```

Expected: `installed: <docId> <label> (revision N) from <file>`, or `already installed`. Failures are listed with their reason, and nothing partial is kept. Pickup already records delivery on Team A's side. When the API becomes reachable, `udl_sync` links the imports to their ids and acknowledges only packages Team A hasn't already recorded as delivered.

## 8. Diagnosing an XML schema refusal

Symptom: `content.xml was refused: XML assembly is invalid … attribute '<x>' is not allowed` (or another XSD message).

```sh
python manage.py shell -c '
import tempfile, pathlib
from django.conf import settings
from udl_integration.client import UdlClient
from udl_integration.package import open_package
from documents.xml_validation import validate_xml
rid = <revisionId>
pkg = open_package(UdlClient().download_package(f"/api/public/revisions/{rid}/package.zip"),
                   max_bytes=settings.UDL_MAX_PACKAGE_BYTES, max_uncompressed=settings.UDL_MAX_UNCOMPRESSED_BYTES)
path = pathlib.Path(tempfile.mkdtemp()) / "content.xml"; path.write_bytes(pkg.file("content"))
r = validate_xml(xml_path=path)
print("valid" if r.is_valid else "\n".join(f"line {e.line}: {e.message}" for e in r.errors[:20]))
print("kept at", path)'
```

This downloads and verifies the package but **does not install or acknowledge it**; Team A's audit records one download. Then:

- `compliance` is allowed: we validate against Team A's authoritative XSD (`backend/documents/schema/udl-fltpub.xsd`). `attribute 'ssi' is not allowed` is correct, because SSI comes from `nodes.json`. Any other `not allowed` attribute is outside Team A's own XSD, so send Team A the message. Don't edit the XSD by hand during the session.
- Any other XSD message: send Team A the line numbers and messages printed above.
- To confirm our XSD accepts the client's own files: `python manage.py test documents.tests` (validates the sample XML).

## 9. SSI: unresolved access and offline protection requirements

What the app does: it shows an SSI marking on topics that Team A's `nodes.json` or tree marks `ssi: true`, kept current by the contentVersion refresh. It flags a revision as `markingsStale` while a refresh is failing.

What the app does **not** do (no policy exists yet):

1. **Read authorization.** Any account that may read a manual under fleet, history and overlap rules can read its SSI topics. Spec 4.2: the consumer token can read all released SSI content. Spec 5.2: protection on the device is the pilot app's responsibility. Neither Team A nor the client has said which pilots may read SSI.
2. **Whole-manual SSI.** It is not in the package yet (spec 5.2), so it can't be shown or enforced.
3. **Offline storage.** Saved manuals, including SSI topics, are kept in the browser's offline storage like any other topic. There is no separate encryption, expiry or wipe rule for SSI. A device keeps old markings until it downloads the manual again.
4. **Audit.** Team A's audit records package downloads. The pilot app doesn't log individual SSI topic views.

Needed before production, from Team A and the client: who may read SSI on the pilot side; whether SSI may be stored offline and under what protection; how whole-manual SSI will be carried in the package; and whether SSI views must be audited. For today's demo, use only synthetic data and say that SSI is marked, not restricted.

## 10. After the session

```sh
unset UDL_EFB_TOKEN    # in every terminal
```

Ask Team A to deactivate the demo consumer, because the token crossed a network over HTTP. Installed packages stay in `backend/udl_store/` and the database; both are ignored by Git.
