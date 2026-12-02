# Offline reading, search, PDF and notes sync

How the iPad app works with no network: what is saved, where, when it is updated, and how to test it.

Owner: Hriday (search, offline and synchronization).

## What works offline

With the network off, the app:

- starts from the Home Screen or a browser tab;
- shows the library, with revision status worked out from the saved dates;
- opens every saved revision: its outline, topics, deep links, checklists and PDF;
- searches the saved manuals and opens a result at its paragraph;
- lets the pilot highlight, add notes and bookmark, and sends those changes when the network returns.

Comparisons between revisions (change bars and the compare page) are not saved, so they need the network.

## What is saved, and where

| What | Where | Why there |
|---|---|---|
| The app: HTML, scripts, styles, the PDF worker, icons | Cache Storage, through the service worker | The browser serves it before any app code runs |
| API answers: library, navigation, every topic, the PDF outline | IndexedDB `pilot-efb`, store `offline-responses`, keyed by API path | Structured data; the API client looks it up by the same path it would request |
| PDF renditions | IndexedDB, store `offline-pdfs`, one Blob per revision | Large binary files; the PDF view opens them directly |
| Which revisions are saved, when, and how big | IndexedDB, store `offline-packages` | Drives the "Saved on this iPad" panel and the update check |
| Search index | IndexedDB, store `search-index` (existing) | Refreshed with every update check |
| Notes, highlights and bookmarks | IndexedDB, store `annotations` (existing) | Changes wait here, marked unsynced, until the server confirms them |

The database went from version 3 to version 4. The upgrade only adds the three new stores, so notes and queued audit events already on a device are kept.

## Rules

1. **Which revisions are saved.** Every revision a pilot sees in the library: the current one and the upcoming ones. Superseded revisions are not saved.
2. **A released revision never changes.** It is kept until it leaves the pilot's list, either when it is superseded or when the library stops listing it (for example, the overlap rule hides it from pilots). It is then removed from the device.
3. **Network first for the library.** The library and revision status are always asked of the server first. The saved copy is used only when the network fails or the server is down (HTTP 502, 503 or 504).
4. **Status offline uses the server's clock rule.** It is worked out from the saved effective dates and today's date in America/Chicago (Team A specification v1.0), the same rule as `backend/documents/revision_status.py`. A saved upcoming revision that reaches its effective date while offline becomes current, and the one it replaces is labelled superseded.
5. **No half-saved revisions.** A revision is downloaded in full, then written in one IndexedDB transaction. If the download fails or the app closes, nothing changes, and the pilot keeps the revision already on the device.
6. **Removal waits for the server.** Old revisions are removed only after the server's library has been read and the new revisions are saved, never from the device's clock alone. A library read from the device copy (the server refused the session with HTTP 401, was down, or could not be reached) is flagged `fromDevice` by the API client and decides nothing: the sync saves nothing and removes nothing. Only a library the authenticated server returned can supersede and remove a saved revision. Regression tests: `src/offline/syncPruning.test.ts`.
7. **Updates are automatic.** The app checks at start-up, on reconnect, when it returns to the foreground and every 15 minutes. It downloads what is missing, removes what is no longer listed and refreshes the search index. The pilot can turn automatic saving off and use **Save now** instead.

## Parts

| File | Role |
|---|---|
| `frontend/sw/service-worker.js` | The service worker. It keeps the app shell. Page loads ask the network first and fall back to the saved page; files ask the saved copy first. `/api/` requests pass straight through |
| `frontend/sw/vitePlugin.ts` | At build time, writes the list of files into the worker and a version derived from their contents, so each release installs a fresh cache and deletes the old one |
| `frontend/public/manifest.webmanifest`, `frontend/public/icons/` | Installing to the Home Screen: name, icons, standalone display |
| `frontend/src/offline/registerServiceWorker.ts` | Registers the worker, in built releases only (never on the development server) |
| `frontend/src/offline/offlinePackages.ts` | Download, save, remove, and the update check |
| `frontend/src/offline/offlineStore.ts` | Reads the saved copy (used by the API client and the PDF view) |
| `frontend/src/offline/revisionStatus.ts` | Revision status worked out on the device |
| `frontend/src/offline/OfflinePanel.tsx` | The "Saved on this iPad" panel and the "On this iPad" chip in the library |
| `frontend/src/api/client.ts` | When a GET fails, it answers from the saved manual, then from pages read earlier (`auth/savedReading.ts`) |
| `backend/documents/views.py` (`offline_package`) | One response per revision for the download |

### Download endpoint

`GET /api/documents/{docId}/revisions/{revision}/offline-package/` (gzip-compressed)

```json
{
  "documentId": "FM-S100",
  "revision": 2,
  "revisionDate": "2026-07-01",
  "effectiveDate": "2026-07-15",
  "navigation": { "...": "exactly what navigation/ returns" },
  "topics": [ { "...": "exactly what topics/{topicId}/ returns, one per topic, in outline order" } ],
  "pdfOutline": { "...": "exactly what pdf/outline/ returns" }
}
```

`pdfOutline` is `null` when the revision has no PDF. The PDF itself comes from the existing `pdf/` endpoint. An unknown document or revision returns the usual 404 errors.

Without this endpoint, FM-S100 would take about 1,200 requests (one per topic). A test checks that every part is identical to what its own endpoint returns, because the device stores each part under that endpoint's path.

This endpoint was added after `contracts/provisional-contract.md` was written; the contract is kept as historical reference. Like every read endpoint, it needs sign-in and returns only revisions the account may read.

## PDF controls

The PDF view (`frontend/src/components/PdfPrintView.tsx`) now has:

- **Page jump.** Type a page number and tap Go, or use the previous and next buttons. **Back to topic** returns to the topic's own pages. Change bars show on the topic's pages only.
- **Zoom.** 50% to 300% in fixed steps, plus **Fit width**. Pinch with two fingers on the iPad, or pinch on a trackpad.
- **Find in PDF.** Searches the text of every page (1,080 pages in FM-S100 take a few seconds the first time, then it is instant). It lists the pages with a snippet and marks the matches on the page. This is plain text matching, separate from the search index.

The PDF opens from the copy saved on the iPad when one exists, otherwise from the server.

## Notes sync

- **Owner.** Notes belong to the signed-in account when sign-in is on (`VITE_AUTH_MODE=api`). The server takes the owner from the sign-in token and ignores any name in the request. Without sign-in, the device's name is used, as before.
- **Outbox.** Every change is saved on the device first and marked unsynced. It is sent on reconnect, on return to the app, right after sign-in and every minute. The newest `updatedAt` wins.
- **Server.** The sync endpoint accepts the signed tokens from `POST /api/auth/login/` (`SignedTokenAuthentication`), as well as DRF tokens for scripts. Pilots and management can sync their own notes. Only admin accounts hold the authoring and audit permissions.
- **Switching it on.** Set `EFB_ANNOTATION_SYNC_ENABLED=1` on the server and run the frontend with `VITE_AUTH_MODE=api`. Demo accounts come from `backend/generate_demo_accounts.py`.

## Testing

| Level | File | What it checks |
|---|---|---|
| Backend | `backend/documents/test_offline.py` | The package matches the reader endpoints; a note follows a signed-in pilot to a second iPad; another pilot cannot see it; bad or missing tokens are refused; a pilot cannot author |
| Backend | `backend/documents/test_annotations.py` (`test_client_annotation_cases`) | The airline's four annotation cases, Rev 1 to Rev 2, from `sample-data/revision-keys/annotation_test_cases_Rev1_to_Rev2.json` |
| Frontend unit | `frontend/src/offline/offline.test.ts` | Status rules (including a revision taking effect offline); the API client serving saved copies offline and when the server is down; unsaved requests still report a network error |
| Frontend unit | `frontend/src/components/pdfControls.test.ts` | Zoom steps; Find in PDF |
| Browser | `frontend/e2e/offline.e2e.ts` | With the network switched off: cold start, library, deep link, PDF with zoom and page jump, offline search. A note made offline is sent on reconnect. A missing revision is downloaded on reconnect |

The browser tests build the app and serve it with `vite preview` on port 5201, because the service worker runs only in a built release:

```bash
cd frontend && E2E_PYTHON=../backend/.venv/bin/python npm run test:e2e
```

To try it by hand: run the backend, then `npx vite build && npx vite preview` in `frontend/` with `VITE_DATA_SOURCE=api VITE_AUTH_MODE=api`, and sign in. Open the library and wait for "N revisions saved". Then switch the network off, or stop both servers, and reload.

## Still to check on a real iPad

- **Storage.** The sample library is about 21.5 MB on the device (8 revisions, 4 of them full-size FM-S100 revisions with 1,080-page PDFs). The panel shows usage and the browser's quota.
- **Safari clearing data.** Safari can delete a website's saved data after about seven days without use. Apps added to the Home Screen are exempt. The panel reminds iPad users to install the app, and the app asks the browser to keep its storage (`navigator.storage.persist()`). Both still need testing on a real iPad.
- **Pinch to zoom** and the 44-point touch targets on the PDF controls.

## Defect corrected on 2 December 2026: removal on the device clock

When FM-S100 Rev 3 took effect (2026-12-01), a pilot whose session had expired lost the saved Rev 2. The 401 made the app read the library from the device copy, with statuses recomputed from the device clock (Rev 3 current, Rev 2 superseded), and the sync treated that copy as the server's answer and removed Rev 2. This broke rule 6. The signed-in browser test `session.e2e.ts` exposed it because the test server pins its own day (2026-11-29) while the browser clock was real.

Correction: `getDocumentLibraryFromApi` marks a library read from the device (`fromDevice`), and `syncOfflineLibrary` ignores such a library like a failed request. The browser test now sets the browser clock to the server's pinned day (`pinBrowserDay`); the application fix makes the test pass even without it.

Remaining limitation: statuses shown while offline are still worked out from the device clock (rule 4), so a wrong device clock can mislabel a revision as current or superseded on screen. It no longer removes anything.
