# Physical iPad acceptance checklist

**Status:** **Not performed.** All automated browser tests so far ran in desktop Chromium through Playwright, with a 1366×1024 viewport. That is not iPad Safari: WebKit, touch, iOS storage rules and Home Screen PWAs all differ.

## Test record

| Field | Value |
|---|---|
| iPad model and iPadOS version | |
| Safari version | |
| Build commit | |
| Tester and date | |

## 1. Network and secure-context requirements

Service workers, which make offline mode work, only run in a **secure context**. On an iPad:

- `http://<laptop-ip>:5173` **is not secure**. The app loads, but the service worker does not register, so offline mode cannot be tested.
- Use one of these options:
  1. HTTPS with a certificate the iPad trusts. Examples: `mkcert`, with its root CA installed and trusted under iPadOS Settings → General → About → Certificate Trust Settings; or a TLS reverse proxy.
  2. An HTTPS tunnel. Check this with Team A, and send no real data.
- Serve the **production build** (`npm run build` then `vite preview --host`), not the dev server.
- Proxy `/api` to the Team B backend on 8001. The iPad must reach the laptop on the same Wi-Fi, so check that the firewall allows the port.
- Team A's API is called by Team B's server, not by the iPad. The iPad never needs Team A's address or token.

## 2. Checklist

Mark each item Pass, Fail or N/A, with notes.

### Browser and layout

- [ ] Loads in Safari with no console errors (use Web Inspector on a Mac).
- [ ] Portrait layout is usable: library, reader and panels.
- [ ] Landscape layout is usable.
- [ ] Rotating keeps the reading position.
- [ ] Split View and Slide Over do not break the layout.
- [ ] Tap targets are at least 44 pt; no hover-only controls.

### Navigation and reading

- [ ] Contents tree navigation by touch.
- [ ] Collapsible contents and notes panels; the state persists.
- [ ] XML topics render all block types (note, caution, warning, table, list, checklist, MEL item).
- [ ] Cross-reference taps open the target.
- [ ] Deep link opened from another app (Notes or Mail) lands on the node.
- [ ] Checklist ticks and reset work by touch.

### PDF

- [ ] PDF renders.
- [ ] Smooth scrolling across hundreds of pages.
- [ ] Pinch zoom and the zoom buttons work.
- [ ] Page jump works.
- [ ] Find in PDF highlights hits.
- [ ] "Back to topic" returns to the XML topic.
- [ ] Memory use is stable on the largest manual (FM-S100, about 1,075 pages); no tab reload.

### Annotations

- [ ] Text selection by long-press creates a highlight or note. Check that the iOS selection menu does not conflict.
- [ ] The on-screen keyboard does not hide the note box.
- [ ] Bookmark works.
- [ ] Notes persist after closing Safari.

### PWA

- [ ] Share → Add to Home Screen works; icon and name are correct.
- [ ] Launches full-screen from the Home Screen.
- [ ] Service worker is registered (check in Web Inspector).
- [ ] Sign-in persists inside the Home Screen app. Its storage is separate from Safari's, so sign in there too.

### Offline

- [ ] "N revisions saved" completes; record the storage used.
- [ ] Airplane mode, then a cold launch from the Home Screen: the app opens.
- [ ] Saved XML topic opens offline.
- [ ] Saved PDF opens offline.
- [ ] Offline search returns results.
- [ ] Note written offline syncs after reconnect.
- [ ] Emergency reading after session expiry: saved manuals readable, nothing new opens.

### Accounts and data isolation

- [ ] Sign out P-100, sign in P-200: no FM-S100 copies remain, and no P-100 notes are visible.
- [ ] A-001 on the same device sees superseded revisions.

### Team A features

- [ ] A revision alert appears in the library.
- [ ] Pressing **Download** on a user-download package installs it and saves it offline.

### Storage limits

- [ ] Save all manuals; note any quota prompts or failures.
- [ ] Safari **eviction**: script-writable storage for sites not used for 7 days may be cleared under iOS tracking prevention. Home Screen apps are generally exempt. Record and explain this in the limitations. Re-test after 1–2 days if time allows.
- [ ] Low-storage behaviour, if a device is available.

## 3. Sign-off

| Result | Count |
|---|---|
| Pass | |
| Fail | |
| N/A | |
| Blocking defects | |

Physical iPad validation is complete only when this sheet is filled in on a real device.
