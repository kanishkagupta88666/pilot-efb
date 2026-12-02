/**
 * Regression: saved revisions are removed only on the authority of the server's library, never because the
 * device copy of the library, with statuses recomputed from the device clock, says a revision is superseded
 * (the rule stated at the top of offlinePackages.ts).
 *
 * Found on 2 December 2026, when FM-S100 Rev 3 took effect: an expired session (HTTP 401) made the app read
 * the library from the device, the device clock said Rev 3 was current, and the saved Rev 2 was deleted.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { DocumentLibraryResponse, DocumentRevision } from "../types/api";

const h = vi.hoisted(() => ({
  db: {} as Record<string, Map<string, unknown>>,
  deleted: [] as string[],
  api: new Map<string, unknown>(),
}));

vi.mock("../utils/localDb", () => {
  const store = (name: string) => ({
    getAll: () => ({ result: [...(h.db[name]?.values() ?? [])] }),
    delete: (key: string) => {
      h.db[name]?.delete(key);
      h.deleted.push(`${name}:${key}`);
    },
    index: () => ({ getAllKeys: () => ({ result: [] }) }),
  });
  return {
    OFFLINE_PACKAGE_STORE: "offline-packages",
    OFFLINE_PDF_STORE: "offline-pdfs",
    OFFLINE_RESPONSE_STORE: "offline-responses",
    localStorageAvailable: () => true,
    openLocalDb: async () => ({ transaction: () => ({ objectStore: store }), close: () => undefined }),
    requestResult: async (request: { result: unknown }) => request.result,
    transactionDone: async () => undefined,
  };
});
vi.mock("./offlineStore", () => ({
  LIBRARY_PATH: "/api/documents/",
  saveLibrary: vi.fn(async (library: unknown) => void h.api.set("/api/documents/", library)),
  savedApiResponse: vi.fn(async (path: string) => h.api.get(path)),
  savedPdf: vi.fn(async () => undefined),
  packageKey: (docId: string, revision: number) => `${docId}@${revision}`,
}));
vi.mock("../utils/auditLog", () => ({ recordAudit: vi.fn(async () => undefined) }));
vi.mock("../utils/offlineSearchStore", () => ({ saveIndex: vi.fn(async () => undefined) }));
vi.mock("../auth/runtime", () => ({ authHeaders: () => ({}), notifyUnauthorized: vi.fn() }));
vi.mock("../auth/savedReading", () => ({ savedResponse: vi.fn(async () => undefined), saveReadingResponse: vi.fn(async () => undefined) }));

const { syncOfflineLibrary } = await import("./offlinePackages");
const { getDocumentLibraryFromApi } = await import("../api/client");

type Status = DocumentRevision["status"];

function revision(number: number, effectiveDate: string, status: Status): DocumentRevision {
  return {
    revision: number,
    revisionDate: "2026-01-01",
    effectiveDate,
    status,
    metadata: {
      docId: "FM-S100", title: "Sample Flight Manual", docType: "FM", applicability: "SAMPLE-100", revision: number,
      revisionDate: "2026-01-01", effectiveDate, owner: "Sample", changeSummary: "", classification: "SYNTHETIC",
    },
  };
}

/** The library as the server states it; Rev 3 takes effect on 2026-12-01. */
function library(rev2: Status, rev3: Status): DocumentLibraryResponse {
  return {
    documents: [{
      id: "FM-S100", namespace: "urn:sample", docType: "FM",
      availableRevisions: [revision(2, "2026-10-01", rev2), revision(3, "2026-12-01", rev3)],
    }],
  };
}
const BEFORE = library("current", "upcoming"); // the server's answer before 1 December
const AFTER = library("superseded", "current"); // the server's answer from 1 December

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

function device(isoNow: string) {
  vi.useFakeTimers({ toFake: ["Date"] });
  vi.setSystemTime(new Date(isoNow));
}

/** The server answers the library with `answer`; anything else is not found. */
function server(answer: () => Response | Promise<Response>) {
  vi.stubGlobal("fetch", vi.fn(async (url: string) => (String(url).endsWith("/api/documents/") ? answer() : json({}, 404))));
}

const removed = () => h.deleted.filter((entry) => entry.startsWith("offline-packages:"));

beforeEach(() => {
  h.db = {
    "offline-packages": new Map([
      ["FM-S100@2", { key: "FM-S100@2", docId: "FM-S100", revision: 2 }],
      ["FM-S100@3", { key: "FM-S100@3", docId: "FM-S100", revision: 3 }],
    ]),
    annotations: new Map([["note-1", { id: "note-1", docId: "FM-S100", revision: 2, text: "keep me" }]]),
  };
  h.deleted = [];
  h.api.clear();
  h.api.set("/api/documents/", BEFORE); // the library the device saved earlier
});

afterEach(() => {
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

describe("which library may remove saved revisions", () => {
  it("flags a library read from the device copy, and not one read from the server", async () => {
    server(() => json(AFTER));
    const fromServer = await getDocumentLibraryFromApi();
    expect(fromServer.ok && fromServer.fromDevice).toBeFalsy();
    server(() => json({ error: { code: "AUTHENTICATION_REQUIRED" } }, 401));
    const fromDevice = await getDocumentLibraryFromApi();
    expect(fromDevice.ok && fromDevice.fromDevice).toBe(true);
  });

  it("keeps Rev 2 when the session expired (401) and the device clock is past the effective date", async () => {
    device("2026-12-02T12:00:00Z");
    server(() => json({ error: { code: "AUTHENTICATION_REQUIRED" } }, 401));
    await syncOfflineLibrary({ force: true });
    expect(removed()).toEqual([]);
  });

  it("keeps Rev 2 when the network is unavailable and the device clock is ahead of the server", async () => {
    device("2026-12-02T12:00:00Z");
    server(() => Promise.reject(new TypeError("Failed to fetch")));
    await syncOfflineLibrary({ force: true });
    expect(removed()).toEqual([]);
  });

  it("keeps Rev 2 when the server is down (502) and the device clock is ahead", async () => {
    device("2026-12-02T12:00:00Z");
    server(() => new Response("Bad gateway", { status: 502 }));
    await syncOfflineLibrary({ force: true });
    expect(removed()).toEqual([]);
  });

  it("keeps everything when the device clock is behind the server and the session is refused", async () => {
    device("2026-11-01T12:00:00Z");
    server(() => json({ error: { code: "AUTHENTICATION_REQUIRED" } }, 401));
    await syncOfflineLibrary({ force: true });
    expect(removed()).toEqual([]);
  });

  it("removes the superseded Rev 2 when the authenticated server library says so, whatever the device clock", async () => {
    for (const now of ["2026-12-02T12:00:00Z", "2026-11-01T12:00:00Z"]) {
      h.db["offline-packages"] = new Map([
        ["FM-S100@2", { key: "FM-S100@2", docId: "FM-S100", revision: 2 }],
        ["FM-S100@3", { key: "FM-S100@3", docId: "FM-S100", revision: 3 }],
      ]);
      h.deleted = [];
      device(now);
      server(() => json(AFTER));
      await syncOfflineLibrary({ force: true });
      expect(removed()).toEqual(["offline-packages:FM-S100@2"]);
      vi.useRealTimers();
    }
  });

  it("follows the effective-date transition: nothing removed before, offline or refused on the day, removed on the server's word", async () => {
    device("2026-11-29T12:00:00Z");
    server(() => json(BEFORE));
    await syncOfflineLibrary({ force: true });
    expect(removed()).toEqual([]);

    device("2026-12-02T12:00:00Z");
    server(() => json({}, 401));
    await syncOfflineLibrary({ force: true });
    expect(removed()).toEqual([]);

    server(() => json(AFTER));
    await syncOfflineLibrary({ force: true });
    expect(removed()).toEqual(["offline-packages:FM-S100@2"]);
  });

  it("never touches the pilot's annotations, removing a revision or not", async () => {
    device("2026-12-02T12:00:00Z");
    server(() => json({}, 401));
    await syncOfflineLibrary({ force: true });
    server(() => json(AFTER));
    await syncOfflineLibrary({ force: true });
    expect(h.deleted.filter((entry) => entry.startsWith("annotations:"))).toEqual([]);
    expect(h.db.annotations.get("note-1")).toBeDefined();
  });
});
