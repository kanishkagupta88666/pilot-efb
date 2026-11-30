# Reader acknowledgment: current behaviour and server-side proposal

Status: proposal only. Nothing in this document is built. It needs approval first.

Reader acknowledgment is a pilot confirming they have seen a new revision. It is not Team A package delivery acknowledgment (`POST /api/public/ack/`), which records that the pilot app's server installed a package. The two never share code, tables or endpoints.

## Current behaviour

- The revision alert in the reader (`frontend/src/components/RevisionAlert.tsx`) shows an "Acknowledge" button for a new revision.
- `frontend/src/utils/acknowledgments.ts` stores the record in the browser's localStorage only: document ID, revision number, person ID, display name, time and a device ID.
- The person is the signed-in account, or the device name when signed out.
- Nothing reaches the server. Clearing the browser, using another iPad or another browser loses it. No administrator can see who acknowledged what.
- Reading never waits for an acknowledgment, offline or online.

## Missing on the server

- A table for acknowledgments.
- An endpoint for a pilot to record one and read their own.
- An administrator view of who has and has not acknowledged a revision.
- Offline queueing and retry, like annotation sync.

## Proposed model

`ReaderAcknowledgment` in `backend/documents/models.py`:

| Field | Type | Notes |
|---|---|---|
| `id` | UUID, primary key | Made on the device, so a retried upload is not duplicated |
| `account_id` | text, indexed | From the sign-in token, never from the request body |
| `role`, `fleet` | text | Copied at acknowledgment time, for reporting |
| `document_id` | text | Permanent document ID |
| `revision` | integer | Revision number |
| `revision_label` | text, blank | Team A date label when present, e.g. "01 DEC 2026" |
| `acknowledged_at` | datetime | Device time of the tap |
| `received_at` | datetime | Server time of receipt |
| `device_id` | text | The device's random ID |

Unique on (`account_id`, `document_id`, `revision`): the first acknowledgment wins and later ones are ignored. An audit event `revision.acknowledged` is written with the same fields, without free text.

## Proposed endpoints

| Method | Route | Who | Behaviour |
|---|---|---|---|
| POST | `/api/acknowledgments/` | Signed-in reader | Body `{id, documentId, revision, acknowledgedAt, deviceId}`. 201 on first, 200 if already recorded. 404 if the reader may not read that revision (`documents/access.py`). |
| GET | `/api/acknowledgments/mine/` | Signed-in reader | The caller's acknowledgments, so another iPad shows them |
| GET | `/api/documents/{docId}/revisions/{revision}/acknowledgments/` | Management, administrator | Who acknowledged and when, and which accounts that may read the revision have not. Pilots get 403 |

The device keeps writing to localStorage first and queues the upload, retrying on reconnect, sign-in and every minute, as annotations do. Records made while signed out stay on the device and are never uploaded under someone else's name.

## Administrator visibility

A small page under the existing audit area: per document and revision, acknowledged count over eligible readers, then a list of accounts with time and device. Eligible readers come from the demo account list and fleet applicability; with production SSO they would come from the directory.

## Emergency reading

Acknowledgment never blocks reading. The alert stays dismissible. Offline, the tap is stored and uploaded later. An expired session still records locally.

## Estimate

| Part | Effort |
|---|---|
| Model, migration, endpoints, access checks, tests | 3 to 4 hours |
| Device queue and retry, alert wiring, unit tests | 2 to 3 hours |
| Administrator page and browser test | 2 to 3 hours |
| Total | about 1 working day |
