# Frontend guide

The frontend is a React and TypeScript progressive web app in `frontend/`, laid out for an iPad in portrait and landscape. It provides the document library, the structured and PDF readers, search, revision comparison, annotations, checklists, offline reading, sign-in, admin portal release alerts and forms.

It runs in one of two modes:

- **API mode**, the normal configuration: `VITE_DATA_SOURCE=api` and `VITE_AUTH_MODE=api`, with the backend on port 8001. Every feature is available, and the user signs in.
- **Mock mode** (`VITE_DATA_SOURCE` unset): the library and reader show built-in sample content from `contracts/provisional-sample.json`, with no backend. It exists for component development and unit tests.

- [Architecture](#architecture)
- [Data source](#data-source)
- [Feature modules](#feature-modules)
- [Routing](#routing)
- [Screens and components](#screens-and-components)
- [Content blocks](#content-blocks)
- [Deep links](#deep-links)
- [TypeScript types](#typescript-types)
- [Mock data](#mock-data)
- [Styling and responsive behaviour](#styling-and-responsive-behaviour)
- [Testing](#testing)
- [Behaviour notes](#behaviour-notes)

## Architecture

```mermaid
flowchart TD
    MAIN["main.tsx"] --> APP["App.tsx<br/>routes"]
    APP --> LIB["DocumentLibrary"]
    APP --> READER["Reader<br/>(mock)"]
    APP --> APIREADER["ApiReader<br/>(API)"]
    APP --> OPEN["OpenNodeRoute<br/>/open deep links"]
    READER --> LAYOUT["ReaderLayout"]
    APIREADER --> LAYOUT
    LAYOUT --> TOPBAR["TopBar"]
    LAYOUT --> OUTLINE["Outline, SectionTopics"]
    READER --> HEADER["TopicHeader"]
    APIREADER --> HEADER
    READER --> BLOCKS["ContentBlocks"]
    APIREADER --> BLOCKS
    LIB --> MOCK["data/mockData.ts"]
    LIB --> CLIENT["api/client.ts"]
    APIREADER --> CLIENT
    OPEN --> CLIENT
    MOCK --> JSON["contracts/provisional-sample.json"]
    CLIENT --> API["Django REST API"]
```

| File | Role |
|---|---|
| `src/main.tsx` | Renders `<App />` in `StrictMode` and imports `styles.css` |
| `src/App.tsx` | Defines the routes. Exports `AppRoutes` (used by tests) and `App` wrapped in `BrowserRouter` |
| `src/config/dataSource.ts` | Reads `VITE_DATA_SOURCE` and `VITE_API_BASE_URL` |
| `src/api/client.ts` | Typed fetch functions. Every response is shape-checked before use |
| `src/data/mockData.ts` | Synchronous mock equivalents of the API functions |
| `src/types/api.ts` | Types for every API response |
| `src/components/DocumentLibrary.tsx` | Library page (mock and API versions) |
| `src/components/Reader.tsx` | Reader page for mock data |
| `src/components/ApiReader.tsx` | Reader page for API data, with loading, error and retry states |
| `src/components/ReaderLayout.tsx` | Shared reader frame: top bar, sidebar, breadcrumbs, content area, right panel, status bar |
| `src/components/TopBar.tsx` | The grey bar at the top of every page |
| `src/components/Outline.tsx` | Chapter, section and topic sidebar; breadcrumb helper |
| `src/components/OnThisPage.tsx` | The "On this page" panel: jump links to the open topic's notes, cautions, warnings, tables and checklists |
| `src/components/TopicHeader.tsx` | Topic number, title and revision details |
| `src/components/ContentBlocks.tsx` | Renders a topic's blocks, including cross-reference links |
| `src/components/OpenNodeRoute.tsx` | Resolves `/open?doc=…&node=…` links through the API |
| `src/components/RevisionSelector.tsx` | Revision chip, or a dropdown when several revisions exist |
| `src/components/RequestStates.tsx` | Loading, empty and error messages |
| `src/components/NotFound.tsx` | Unknown routes |
| `src/utils/formatDate.ts` | Turns `2026-07-15` into `15 Jul 2026` |
| `src/utils/readerLink.ts` | Builds a reader URL from a resolver response |
| `src/styles.css` | All styles |

There is no global state library. State lives in component state inside each reader.

## Data source

`src/config/dataSource.ts` exports two values:

| Variable | Values | Default |
|---|---|---|
| `VITE_DATA_SOURCE` | `mock` or `api`. Anything else throws at startup | `mock` |
| `VITE_API_BASE_URL` | Prefix for API requests, trailing slashes removed | empty, so requests go to the same origin |
| `VITE_AUTH_MODE` | `api` turns on sign-in (`src/auth/runtime.ts`); `mock` uses demo sessions in development only | unset |

`vite.config.ts` runs the development server on port 5173 and proxies `/api` to `http://127.0.0.1:8001` (or `API_PROXY_TARGET`), for both `npm run dev` and `vite preview`, so the base URL can stay empty. To run in API mode:

```sh
cd frontend
VITE_AUTH_MODE=api VITE_DATA_SOURCE=api npm run dev
```

`DocumentLibrary` and `Reader` check `DATA_SOURCE` and render either the mock or the API version.

### API client

All functions in `src/api/client.ts` return `ApiResult<T>`: either `{ ok: true, data }` or `{ ok: false, error }`. They never throw. Every function accepts an `AbortSignal`, and the readers cancel requests when the route changes.

| Function | Endpoint |
|---|---|
| `getDocumentLibraryFromApi` | `GET /api/documents/` |
| `getRevisionNavigationFromApi` | `GET /api/documents/{docId}/revisions/{revision}/navigation/` |
| `getTopicContentFromApi` | `GET /api/documents/{docId}/revisions/{revision}/topics/{topicId}/` |
| `resolveNodeFromApi` | `GET /api/documents/{docId}/resolve-node/?nodeId=…[&revision=…]` |
| `getRevisionChangesFromApi`, `getNodeChangesFromApi` | `GET /api/documents/{docId}/changes/…` |
| `getPdfOutlineFromApi`, `pdfFileUrl` | PDF outline and file |
| `searchFromApi`, `getSearchIndexFromApi` | Search and the offline search index |
| `syncAnnotationsFromApi`, `getAnnotationStatusFromApi` | Annotation sync and carry-forward status |

Every request carries `Authorization: Token` when signed in (`src/auth/runtime.ts`). When a read fails because the network is down, the server is unavailable or the session is refused, the client answers from the copy saved on the device, if there is one. Forms use their own client, `src/api/forms.ts`.

Errors are classified as `network`, `non-json`, `invalid-json`, `invalid-response`, `http` or `aborted`. HTTP errors keep the contract's `code`, `message` and `details`.

## Routing

| Path | Component | Notes |
|---|---|---|
| `/` | `DocumentLibrary` | Home page |
| `/reader/:docId/:revision` | `Reader` | Optional query: `nodeId`, plus `topicId`, `chapterId`, `sectionId` and `targetType` when opened by the resolver |
| `/open?doc=…&node=…[&rev=…]` | `OpenNodeRoute` | Permanent-ID entry point. Calls the resolver, then redirects to the reader. API mode only |
| `/search` | `SearchPage` | Search with filters, online or offline |
| `/compare/:docId` | `ComparePage` | Differences between two revisions |
| `/forms`, `/forms/:formId` | `FormsListPage`, `FormPage` | Admin portal forms |
| `/sign-in` | `AuthSignInPage` | Sign-in and sign-out |
| `/author/:docId`, `/audit` | `AuthorPage`, `AuditPage` | Administrators only; authoring is off by default on the server |
| `*` | `NotFound` | "Page not found" |

`AuthBoundary` wraps every route: without a valid session it sends the user to sign in, except for manuals already saved on the device, which stay readable (emergency reading).

## Feature modules

| Feature | Code |
|---|---|
| Sign-in and session | `src/auth/` (`AuthSignInPage.tsx`, `session.ts`, `AuthBoundary.tsx`, `savedReading.ts`) |
| Offline storage and sync | `src/offline/` (`offlinePackages.ts`, `offlineStore.ts`, `OfflinePanel.tsx`, `deviceOwner.ts`, `revisionStatus.ts`), `sw/service-worker.js`; see [OFFLINE.md](OFFLINE.md) |
| Annotations | `src/annotations/annotations.tsx`, `src/utils/annotationStore.ts`, `components/Annotations.tsx`, `YourAnnotations.tsx`, `AffectedAnnotations.tsx` |
| Revision comparison and alerts | `components/ChangeMarkers.tsx`, `ComparePage.tsx`, `RevisionAlert.tsx`, `utils/acknowledgments.ts` |
| PDF | `components/PdfPrintView.tsx`, `pdfControls.ts`, `utils/pdfLocate.ts` |
| Search | `components/SearchPage.tsx`, `utils/searchIndex.ts`, `utils/offlineSearchStore.ts` |
| Checklists | `components/ContentBlocks.tsx` (in topics), `ChecklistSection.tsx` (library) |
| Admin portal | `components/AdminPortalReleases.tsx`, `FormsPage.tsx`, `src/api/forms.ts` |

## Screens and components

### Document library

A compact table with one row per document:

| Column | Content |
|---|---|
| Document | Document type (for example `FM`), title, and document ID underneath |
| Revision | The revision number, or a revision dropdown if the document has more than one |
| Revision date, Effective date | Formatted as `1 Jul 2026` |
| Status | Chip showing Current, Upcoming or Superseded, from the API's revision status |
| (action) | "Open" button, labelled for screen readers as "Open {title}" |

The whole row opens the reader. Taps on the button or the dropdown keep their own behaviour.

### Reader

`Reader` (mock) and `ApiReader` (API) own the data loading, topic selection and deep-link logic. Both render the same frame through `ReaderLayout`:

| Area | Content |
|---|---|
| Top bar | "Pilot EFB" (links to the library), manual title, `{docId} · Revision {n}`, "Back to library" |
| Left sidebar | "Contents": chapters and sections expand and collapse; topics open. Numbers are shown in monospace. The open topic has a blue bar |
| Breadcrumbs | Document type, then chapter, section and topic titles |
| Content | `TopicHeader`, then `ContentBlocks` |
| Right panel | "On this page": the open topic's notes, cautions, warnings, tables and checklists, each with a short preview. Tapping one scrolls to it |
| Status bar | Pinned to the bottom: topic number, section and topic title, classification, revision and effective date |

Paragraphs and lists are left out of "On this page" because they have no headings; the panel lists only the blocks a pilot is likely to look for. An earlier version listed the other topics in the section, but with the real manual that repeated the left sidebar.

The sidebar scrolls itself so the open topic stays visible, for example after a deep link opens a topic far down the list.

`ApiReader` also validates that every response matches what was requested (document, revision, topic and its parents). A mismatch is shown as an error rather than displayed.

## Content blocks

`ContentBlocks` switches on each block's `type`:

| Block type | Rendered as |
|---|---|
| `para` | A paragraph |
| `note`, `caution`, `warning` | An `<aside>` with a label and a coloured left bar: grey for note, amber for caution, red for warning |
| `list` | A bulleted list |
| `table` | A table in a keyboard-focusable scroll region. Rows flagged `header` render as column headers |
| `checklist` | One row per check: a checkbox, the challenge, a dotted leader, and the response in monospace. Ticked rows turn grey. The heading shows progress (for example "3 of 12") and a Reset button once anything is ticked |

- **Element IDs:** every block and every checklist check is rendered with its permanent ID as the HTML `id`. This is what makes scroll-to-target work.
- **Cross-references (mock):** a link is shown only if the target exists in the mock data. Otherwise the text is followed by "Not available in this prototype."
- **Cross-references (API):** the link points at `/open?…`. Clicking it calls the resolver and then navigates. The resolver is not called until the link is used. A missing target shows "Not available in this revision."
- **Checklist ticks** are kept in reader state, keyed by check ID. They survive switching topics but are lost on reload. Nothing is saved.
- **Checklist reset:** Reset unticks every check in that one checklist. There is deliberately no "check all": each item should be confirmed individually.

## Deep links

Links always use the permanent ID. Nothing resolves by number, title or page.

**Mock mode:** `/reader/FM-S100/2?nodeId=fm100-p03219` is resolved by `resolveAvailableTargetId` against the mock topics.

**API mode:** `/open?doc=FM-S100&node=fm100-p03219` (optionally `&rev=2`) calls the backend resolver, which returns the document, revision, chapter, section and topic. The app then redirects to the reader with those IDs in the query. An explicit revision is never silently replaced with a different one.

In both modes the reader then:

1. opens the topic and expands its chapter and section in the sidebar;
2. scrolls the target into view;
3. highlights it with a blue tint and outline for about 2.2 seconds, then fades it out.

A target that is not in the topic shows a status message instead.

## TypeScript types

API response types live in `src/types/api.ts` and mirror the provisional contract.

| Type | Describes |
|---|---|
| `DocumentMetadata` | The XML `meta` fields |
| `DocumentRevision`, `DocumentSummary`, `DocumentLibraryResponse` | Library endpoint |
| `Chapter`, `Section`, `Topic`, `RevisionNavigationResponse` | Navigation endpoint |
| `ContentBlock` | Union of text, list, table and checklist blocks, discriminated by `type` |
| `TopicContentResponse` | Topic endpoint |
| `ResolveNodeResponse` | Resolver endpoint |

`src/data/mockData.ts` adds `Mock…` variants with an optional `mock` flag. That flag is frontend-only and is not part of the API.

`tsconfig.json` enables `strict`, `noUnusedLocals`, `noUnusedParameters` and `noFallthroughCasesInSwitch`.

## Mock data

`mockData.ts` imports `contracts/provisional-sample.json` at build time:

| Function | Returns |
|---|---|
| `getDocumentLibrary()` | The documents in the sample |
| `getNavigationTree(docId, revision)` | The sample outline plus a mock "Examples" chapter |
| `getTopic(docId, revision, topicId)` | One of two topics |
| `resolveAvailableTargetId(docId, revision, targetId)` | The topic containing a target ID, if any |

The mock data contains FM-S100 Rev 2 only, with one real topic (`fm100-t0340`, "Autothrottle Crew Awareness") and one mock topic (`fm100-t1086`, "Transponder Reset Guidance") that demonstrates the table renderer. The mock chapter, section and topic carry a "MOCK" badge.

## Styling and responsive behaviour

All styles are in `src/styles.css`: plain CSS, no framework. Shared values are custom properties on `:root`:

| Property | Use |
|---|---|
| `--ink`, `--muted`, `--line` | Text, secondary text, dividers |
| `--surface`, `--soft-surface` | White page, light grey bars and sidebar |
| `--accent`, `--accent-soft` | Blue for active items, links, chips and highlights |
| `--warning`, `--caution` | Red and amber callout colours |
| `--mono` | Monospace font for numbers, IDs and dates |
| `--bar-height`, `--status-height` | Top bar and status bar heights; the sidebar height is calculated from them |

| Screen width | Behaviour |
|---|---|
| Narrow | The sidebar is hidden. "Open navigation" slides it in as a drawer over a dimmed backdrop |
| 900px and wider, or 760px and wider in landscape | The sidebar is shown as a sticky column |
| 1180px and wider | The "On this page" panel is shown as a third column. It scrolls on its own when the list is long |
| 700px and narrower | The status bar hides the revision text |

Touch and accessibility details:

- Buttons and rows are at least 44px tall.
- Visible focus outlines on buttons, links, inputs and focusable regions.
- Labelled regions for navigation, breadcrumbs, content, the "On this page" panel, tables and checklists.

**Not verified:** the layout has not been tested on a real iPad. It has been checked in desktop Chrome at iPad sizes. Tests run in jsdom, which does not apply CSS layout or media queries.

## Testing

Run from `frontend/`:

```sh
npm test                 # all tests, once
npx tsc --noEmit -p .    # type check
npm run build            # type check and production build
```

Result at the time of writing: **43 tests in 4 files, all passing.** All tests use Vitest, React Testing Library and jsdom.

| File | Covers |
|---|---|
| `src/App.test.tsx` | Library and reader in mock mode: outline, block order, lists, tables, checklists and checklist reset, "On this page" jump links, deep-link highlight, warnings, cross-references |
| `src/api/client.test.ts` | Endpoint URLs, response validation, error handling for 404s, malformed JSON, invalid shapes, network failures and non-JSON responses |
| `src/components/ApiIntegration.test.tsx` | API mode: library loading, empty and retry states, revision handling, lazy cross-reference resolution, `/open` links |
| `src/components/Preparation.test.tsx` | Data source default, revision selector, request states, not-found route, no fetches in mock mode |

Other unit tests sit next to their code in `src/auth/`, `src/offline/`, `src/utils/` and `src/components/` (138 tests in total, `npm test`).

Browser tests run the built app against a real backend in Chrome:

- `e2e/` (`npm run test:e2e`): reader, search, compare, notes, checklists, PDF controls, offline start and reading, with sign-in off.
- `e2e-auth/` (`npx playwright test --config playwright.auth.config.ts`): sign-in, access by account, deep links, session expiry, account switching, two-device and offline sync, annotation carry-forward and forms, with sign-in on and a stand-in Team A portal.

Physical iPad testing is a manual procedure: [IPAD_ACCEPTANCE_CHECKLIST.md](IPAD_ACCEPTANCE_CHECKLIST.md).

## Behaviour notes

- Manually selected topics are not stored in the reader URL, so reloading returns to the first topic. Only resolver-opened topics are in the query.
- "On this page" does not mark which block is currently on screen.
- Mock-mode revision parsing is looser than API mode.
- Whitespace in XML mixed text is passed through unchanged; the contract leaves normalisation open.
- A production build needs a web server that forwards `/api` to the backend, or `VITE_API_BASE_URL` pointing at the API.
