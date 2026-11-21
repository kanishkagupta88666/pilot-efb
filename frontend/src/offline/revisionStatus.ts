/**
 * Revision status worked out on the device, for when the library comes from
 * the saved copy and the server cannot be asked.
 *
 * Same rule and clock as the server (backend/documents/revision_status.py,
 * TIME_ZONE = "UTC"): a revision whose effective date is after today (UTC) is
 * upcoming; of the rest, the one with the latest effective date (then the
 * highest number) is current, and the others are superseded. So a saved
 * revision that reaches its effective date while the iPad is offline becomes
 * current, and the one it replaces is marked superseded.
 */
import type { DocumentLibraryResponse, DocumentRevision, RevisionStatus } from "../types/api";

export function todayUtc(now: Date = new Date()): string {
  return now.toISOString().slice(0, 10);
}

export function deriveStatuses(
  revisions: Pick<DocumentRevision, "revision" | "effectiveDate">[],
  today: string,
): Map<number, RevisionStatus> {
  const effective = revisions.filter((entry) => entry.effectiveDate <= today);
  const current = effective.reduce<(typeof revisions)[number] | undefined>(
    (best, entry) =>
      !best ||
      entry.effectiveDate > best.effectiveDate ||
      (entry.effectiveDate === best.effectiveDate && entry.revision > best.revision)
        ? entry
        : best,
    undefined,
  );
  return new Map(
    revisions.map((entry) => [
      entry.revision,
      entry.effectiveDate > today ? "upcoming" : entry === current ? "current" : "superseded",
    ]),
  );
}

/** The saved library with every status recomputed for today. */
export function withStatusesFor(
  library: DocumentLibraryResponse,
  today: string = todayUtc(),
): DocumentLibraryResponse {
  return {
    ...library,
    documents: library.documents.map((document) => {
      const statuses = deriveStatuses(document.availableRevisions, today);
      return {
        ...document,
        availableRevisions: document.availableRevisions.map((entry) => ({
          ...entry,
          status: statuses.get(entry.revision) ?? entry.status,
        })),
      };
    }),
  };
}

/** The revisions a pilot keeps on the iPad: the one in force and the upcoming ones. */
export function revisionsToKeep(library: DocumentLibraryResponse): { docId: string; revision: DocumentRevision }[] {
  return library.documents.flatMap((document) =>
    document.availableRevisions
      .filter((entry) => entry.status === "current" || entry.status === "upcoming")
      .map((revision) => ({ docId: document.id, revision })),
  );
}
