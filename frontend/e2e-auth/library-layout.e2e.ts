import { expect, test, type Page } from "@playwright/test";
import { signIn } from "./helpers";

// iPad portrait (768–1024), iPad landscape (1180, 1194) and desktop (1366).
const WIDTHS = [768, 810, 820, 834, 1024, 1180, 1194, 1366];
const ACCOUNTS = ["P-100", "P-200", "M-001", "A-001"];
const MIN_TITLE_WIDTH = 180; // px: a readable line of several words

async function measureRows(page: Page) {
  return page.locator(".document-table__row").evaluateAll((rows) =>
    rows.map((row) => {
      const cells = [...row.children] as HTMLElement[];
      const list = row.closest(".document-list") as HTMLElement;
      const box = list.getBoundingClientRect();
      const inside = (el: Element | null) => {
        if (!el) return false;
        const r = el.getBoundingClientRect();
        return r.width > 0 && r.left >= box.left - 1 && r.right <= box.right + 1;
      };
      const title = row.querySelector("h2") as HTMLElement;
      return {
        id: row.querySelector(".document-id")?.textContent?.trim() ?? "",
        titleWidth: title.getBoundingClientRect().width,
        titleLines: Math.round(title.getBoundingClientRect().height / parseFloat(getComputedStyle(title).lineHeight)),
        revision: inside(cells[2]),
        effectiveDate: inside(cells[4].querySelector("time")),
        status: inside(cells[5].querySelector(".status-chip")),
        open: inside(row.querySelector(".document-table__open a")),
        listOverflow: list.scrollWidth - list.clientWidth,
      };
    }),
  );
}

for (const account of ACCOUNTS) {
  test(`library rows stay readable at iPad and desktop widths (${account})`, async ({ page }) => {
    await page.setViewportSize({ width: 1366, height: 1024 });
    await signIn(page, account);
    for (const width of WIDTHS) {
      await page.setViewportSize({ width, height: width < 1100 ? 1180 : 820 });
      await expect(page.locator(".document-table__row").first()).toBeVisible();
      const rows = await measureRows(page);
      expect(rows.length).toBeGreaterThan(0);
      for (const row of rows) {
        const where = `${account} at ${width}px, ${row.id}`;
        expect(row.titleWidth, `${where}: title width`).toBeGreaterThanOrEqual(MIN_TITLE_WIDTH);
        expect(row.titleLines, `${where}: title lines`).toBeLessThanOrEqual(4);
        expect(row.revision && row.effectiveDate && row.status && row.open, `${where}: revision, effective date, status and Open visible`).toBe(true);
        expect(row.listOverflow, `${where}: no sideways scrolling`).toBeLessThanOrEqual(1);
      }
    }
  });
}

test("at iPad portrait width the revision selector, scheduled revisions and Open still work", async ({ page }) => {
  await page.setViewportSize({ width: 820, height: 1180 });
  await signIn(page, "A-001");
  const row = page.locator(".document-table__row", { has: page.locator(".document-id", { hasText: /^FM-S100$/ }) });
  const select = row.getByRole("combobox", { name: "Revision" });
  await expect(select).toBeVisible();
  // A scheduled (upcoming) revision can be chosen, and its status and date follow.
  const upcoming = await select.locator("option").evaluateAll((options) =>
    (options as HTMLOptionElement[]).map((o) => o.value).at(-1)!,
  );
  await select.selectOption(upcoming);
  await expect(row.locator(".status-chip")).toHaveText(/Upcoming/);
  await expect(row.locator("time").nth(1)).toBeVisible();
  // PDF-only bulletins keep their long title readable.
  const bulletin = page.locator(".document-table__row", { has: page.locator(".document-id", { hasText: /^BUL-26-01$/ }) });
  await expect(bulletin.locator("h2")).toContainText("Sample Flight Crew Bulletin 26-01");
  // Open goes to the reader for the chosen revision.
  await row.getByRole("link", { name: /^Open / }).click();
  await expect(page).toHaveURL(new RegExp(`/reader/FM-S100/${upcoming}$`));
});
