import { test as base, expect, type TestInfo } from "@playwright/test";
import { openPage } from "./page";

const test = base.extend({
  request: async ({ playwright, baseURL }, use) => {
    const sameOriginLikeABrowserAsTheWorkerRejectsOtherChanges = { origin: baseURL! };
    const request = await playwright.request.newContext({
      baseURL,
      extraHTTPHeaders: sameOriginLikeABrowserAsTheWorkerRejectsOtherChanges,
    });
    await use(request);
    await request.dispose();
  },
});

test.beforeEach(async ({ request }) => {
  const response = await request.get("/api/chores");
  const { chores, labels } = (await response.json()) as {
    chores: { id: number }[];
    labels: { id: number }[];
  };
  for (const chore of chores) {
    expect((await request.delete(`/api/chores/${chore.id}`)).ok()).toBeTruthy();
  }
  for (const label of labels) {
    expect((await request.delete(`/api/labels/${label.id}`)).ok()).toBeTruthy();
  }
});

function uniqueTitle(testInfo: TestInfo, name: string): string {
  return `${name} ${testInfo.project.name} ${Date.now()}`;
}

function todayInTokyoLikeTheWorker(): string {
  return new Date(Date.now() + 9 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

test("adds a chore that is due today", async ({ page }, testInfo) => {
  const title = uniqueTitle(testInfo, "Clean bath");
  const strawboar = await openPage({ page });

  await strawboar.getAddButton().click();
  await strawboar.save();
  await expect(strawboar.getEditorError()).toHaveText("Title is required.");
  await strawboar.close();

  await strawboar.addChore(title, "7");

  await expect(strawboar.getSoonRow(title)).toContainText("weekly");
  await expect(strawboar.getSoonRow(title)).toContainText("never");

  await expect(strawboar.getSoonTab()).toHaveAttribute("aria-selected", "true");
  await expect(strawboar.getSoonTab()).toHaveText("Soon 1");
});

test("marks a chore as done and undoes it", async ({ page }, testInfo) => {
  const title = uniqueTitle(testInfo, "Vacuum");
  const strawboar = await openPage({ page });
  await strawboar.addChore(title, "3");

  await strawboar.complete(title);

  await expect(strawboar.getUndoToast()).toContainText(`Done: ${title}`);
  await expect(strawboar.getSoonRow(title)).toHaveCount(0);
  await expect(strawboar.getLaterTab()).toHaveText("Later 1");
  await expect(strawboar.getLaterRow(title)).toBeHidden();
  await strawboar.openLater();
  await expect(strawboar.getLaterRow(title)).toBeVisible();
  await expect(strawboar.getRecentTab(), "completions left by other tests are counted too").toHaveText(/^Done \d+$/);
  await expect(strawboar.getRecentRow(title)).toBeHidden();
  await strawboar.openRecent();
  await expect(strawboar.getRecentRow(title)).toBeVisible();
  await expect(strawboar.getRecentCaption()).toHaveText(`${shortDate(-6)} – ${shortDate(0)}`);

  await strawboar.undoFromToast();

  await expect(strawboar.getUndoToast()).toBeHidden();
  await expect(strawboar.getRecentRow(title)).toHaveCount(0);
  await strawboar.openSoon();
  await expect(strawboar.getSoonRow(title)).toBeVisible();
});

test("opens and closes the panel", async ({ page }, testInfo) => {
  const first = uniqueTitle(testInfo, "Clean bath");
  const second = uniqueTitle(testInfo, "Change toothbrush");
  const strawboar = await openPage({ page });
  await strawboar.addChore(first, "7");
  await strawboar.addChore(second, "30");
  const current = strawboar.getCurrentRow();
  await expect(current).toHaveCount(0);

  await test.step("the chore open in the panel is highlighted", async () => {
    await strawboar.openChore(first);
    await expect(strawboar.getTitleInput()).toHaveValue(first);
    await expect(current).toHaveCount(1);
    await expect(current).toContainText(first);
  });

  await strawboar.close();
  await expect(strawboar.getEditor()).toBeHidden();
  await expect(current).toHaveCount(0);

  await strawboar.openChore(second);
  await expect(strawboar.getTitleInput()).toHaveValue(second);
  await strawboar.tapOutsideEditor({ hasTouch: !!testInfo.project.use.hasTouch });
  await expect(strawboar.getEditor()).toBeHidden();
  await expect(strawboar.getEditorBackdrop()).toHaveCount(0);
  await test.step("On iPad, closing the panel gives the focus back to the list, which must not be outlined", async () => {
    await strawboar.getSoonPanel().focus();
    await expect(strawboar.getSoonPanel()).toBeFocused();
    await expect(strawboar.getSoonPanel()).toHaveCSS("outline-style", "none");
  });

  await test.step("nothing is left over the dashboard", async () => {
    await strawboar.openChore(first);
    await expect(strawboar.getTitleInput()).toHaveValue(first);
  });
});

test("switches the panel and closes it by tapping the header", async ({ page }, testInfo) => {
  const first = uniqueTitle(testInfo, "Wipe windows");
  const second = uniqueTitle(testInfo, "Descale kettle");
  const strawboar = await openPage({ page });
  test.skip(strawboar.isNarrow(), "the panel covers the whole screen, so neither the chores nor the header are visible beside it");
  await strawboar.addChore(first, "7");
  await strawboar.addChore(second, "30");

  await strawboar.openChore(first);
  await expect(strawboar.getTitleInput()).toHaveValue(first);
  await strawboar.openChore(second);
  await expect(strawboar.getEditor()).toBeVisible();
  await expect(strawboar.getTitleInput()).toHaveValue(second);
  await expect(strawboar.getCurrentRow()).toContainText(second);

  await strawboar.tapOutsideEditor({ hasTouch: !!testInfo.project.use.hasTouch, onHeader: true });
  await expect(strawboar.getEditor()).toBeHidden();
});

test("filters chores by label", async ({ page }, testInfo) => {
  const bath = uniqueTitle(testInfo, "Clean bath");
  const fan = uniqueTitle(testInfo, "Clean kitchen fan");
  const strawboar = await openPage({ page });
  await expect(strawboar.getLabelFilter()).toHaveCount(0);
  await strawboar.openLabels();
  await strawboar.addLabel("weekly");
  await strawboar.addLabel("bath");
  await strawboar.addLabel("kitchen");
  await strawboar.close();
  await strawboar.addChore(bath, "7", ["bath", "weekly"]);
  await strawboar.addChore(fan, "90", ["kitchen"]);

  await expect(strawboar.getRowLabels(bath)).toHaveText(["bath", "weekly"]);

  await expect(strawboar.getLabelFilterButtons()).toHaveText(["bath", "kitchen", "weekly"]);
  await strawboar.toggleLabelFilter("kitchen");
  await expect(strawboar.getLabelFilterButton("kitchen")).toHaveAttribute("aria-pressed", "true");
  await expect(strawboar.getSoonRow(fan)).toBeVisible();
  await expect(strawboar.getSoonRow(bath)).toHaveCount(0);

  await test.step("clicking the active label clears the filter", async () => {
    await strawboar.toggleLabelFilter("kitchen");
    await expect(strawboar.getLabelFilterButton("kitchen")).toHaveAttribute("aria-pressed", "false");
    await expect(strawboar.getSoonRow(bath)).toBeVisible();
  });

  await test.step("labels are kept after reload and can be edited", async () => {
    await strawboar.reload();
    await strawboar.openChore(fan);
    await expect(strawboar.getLabelToggle("kitchen")).toHaveAttribute("aria-pressed", "true");
    await expect(strawboar.getLabelToggle("bath")).toHaveAttribute("aria-pressed", "false");
    await strawboar.getLabelToggle("kitchen").click();
    await strawboar.save();
    await expect(strawboar.getEditor()).toBeHidden();
    await expect(strawboar.getRowLabels(fan)).toHaveCount(0);
  });

  await test.step("completions are filtered too", async () => {
    await strawboar.complete(bath);
    await strawboar.openRecent();
    await strawboar.toggleLabelFilter("weekly");
    await expect(strawboar.getRecentRow(bath)).toHaveCount(1);
    await strawboar.toggleLabelFilter("kitchen");
    await expect(strawboar.getRecentRow(bath)).toHaveCount(0);
  });
});

test("manages labels with colors", async ({ page }, testInfo) => {
  const title = uniqueTitle(testInfo, "Clean bath");
  const strawboar = await openPage({ page });
  await strawboar.openLabels();
  await strawboar.addLabel("bath", "blue");
  await expect(strawboar.getLabelList()).toHaveText("bath");

  await strawboar.getLabelNameInput().fill(" bath ");
  await strawboar.getAddLabelButton().click();
  await expect(strawboar.getLabelFormError()).toHaveText("A label named bath already exists.");
  await strawboar.close();

  await strawboar.addChore(title, "7", ["bath"]);
  const badge = strawboar.getRowLabels(title);
  await expect(badge).toHaveText(["bath"]);
  await expect(badge).toHaveCSS("color", "rgb(96, 165, 250)");

  await test.step("renaming and recoloring applies to every chore with the label", async () => {
    await strawboar.openLabels();
    await strawboar.selectLabel("bath");
    await expect(strawboar.getLabelNameInput()).toHaveValue("bath");
    await expect(strawboar.getLabelColorButton("blue")).toHaveAttribute("aria-pressed", "true");
  });
  await test.step("clicking the label being edited goes back to a new label", async () => {
    await strawboar.selectLabel("bath");
    await expect(strawboar.getLabelListButton("bath")).toHaveAttribute("aria-current", "false");
    await expect(strawboar.getLabelNameInput()).toHaveValue("");
    await expect(strawboar.getAddLabelButton()).toBeVisible();
    await strawboar.selectLabel("bath");
    await strawboar.getLabelNameInput().fill("bathroom");
    await strawboar.getLabelColorButton("pink").click();
    await strawboar.save();
    await expect(strawboar.getLabelList()).toHaveText("bathroom");
    await expect(badge).toHaveText(["bathroom"]);
    await expect(badge).toHaveCSS("color", "rgb(244, 114, 182)");
  });

  await test.step("deleting removes it from the chores", async () => {
    await strawboar.selectLabel("bathroom");
    await strawboar.deleteLabel();
    await expect(strawboar.getLabelList()).toHaveCount(0);
    await expect(badge).toHaveCount(0);
  });

  await strawboar.reload();
  await expect(strawboar.getSoonRow(title)).toBeVisible();
  await expect(badge).toHaveCount(0);
  await expect(strawboar.getLabelFilter()).toHaveCount(0);
});

test("undoes the latest completion from the panel", async ({ page, request }, testInfo) => {
  const title = uniqueTitle(testInfo, "Water plants");
  const created = await request.post("/api/chores", {
    data: { title, interval_days: 4, next_due: todayInTokyoLikeTheWorker(), labels: [] },
  });
  const { id } = (await created.json()) as { id: number };
  const completionIds: number[] = [];
  for (let i = 0; i < 2; i++) {
    const response = await request.post(`/api/chores/${id}/complete`);
    completionIds.push(((await response.json()) as { completion_id: number }).completion_id);
  }
  expect(
    (await request.delete(`/api/completions/${completionIds[0]}`)).status(),
    "only the latest completion can be undone",
  ).toBe(400);

  const strawboar = await openPage({ page });
  await strawboar.openRecent();
  await expect(strawboar.getRecentRow(title)).toHaveCount(2);
  await strawboar.openRecentChore(title);
  await strawboar.askUndoLastDone();
  await expect(strawboar.getConfirmDialog()).toContainText(`done on ${shortDate(0)}`);
  await strawboar.getConfirmCancelButton().click();
  await expect(strawboar.getRecentRow(title)).toHaveCount(2);

  await strawboar.undoLastDone();
  await expect(strawboar.getRecentRow(title)).toHaveCount(1);

  await test.step("the previous completion is the latest now, so it can be undone too", async () => {
    await strawboar.undoLastDone();
    await expect(strawboar.getRecentRow(title)).toHaveCount(0);
    await strawboar.askUndoLastDone();
    await expect(strawboar.getConfirmDialog()).toContainText("Nothing to undo");
    await strawboar.getConfirmButton("OK").click();
    await expect(strawboar.getConfirmDialog()).toBeHidden();
    await expect(strawboar.getEditor()).toBeVisible();
    await strawboar.close();
    await strawboar.openSoon();
    await expect(strawboar.getSoonRow(title)).toBeVisible();
  });

  await strawboar.reload();
  await expect(strawboar.getSoonRow(title)).toContainText("never");
  await strawboar.openRecent();
  await expect(strawboar.getRecentRow(title)).toHaveCount(0);
});

test("exports and imports definitions", async ({ page }, testInfo) => {
  const existing = uniqueTitle(testInfo, "Clean bath");
  const added = uniqueTitle(testInfo, "Descale kettle");
  const strawboar = await openPage({ page });
  await strawboar.openLabels();
  await strawboar.addLabel("bath", "blue");
  await strawboar.close();
  await strawboar.addChore(existing, "7", ["bath"]);

  await strawboar.openTransfer();
  const exported = JSON.parse(await strawboar.getDefinitionsInput().inputValue());
  expect(exported).toEqual({
    labels: [{ name: "bath", color: "blue" }],
    chores: [{ title: existing, interval_days: 7, labels: ["bath"], next_due: todayInTokyoLikeTheWorker() }],
  });

  await strawboar.importDefinitions(JSON.stringify({ labels: [], chores: [{}] }));
  await expect(strawboar.getTransferError()).toHaveText(
    "Chore #1: title, interval_days, monthly or once, and labels are required.",
  );

  await test.step("matched by name and title: existing ones are updated and others are added", async () => {
    const definitions = {
      labels: [
        { name: "bath", color: "red" },
        { name: "daily", color: "green" },
        { name: "kitchen", color: "teal" },
      ],
      chores: [
        { ...exported.chores[0], interval_days: 1, labels: ["daily", "bath"] },
        { title: added, interval_days: 30, labels: ["kitchen"] },
      ],
    };
    await strawboar.importDefinitions(JSON.stringify(definitions));
    await expect(strawboar.getConfirmDialog()).toBeVisible();
    await expect(strawboar.getImportChanges("Added labels")).toHaveText(["daily", "kitchen"]);
    await expect(strawboar.getImportChanges("Updated labels")).toHaveText(["bath"]);
    await expect(strawboar.getImportChanges("Added chores")).toHaveText([added]);
    await expect(strawboar.getImportChanges("Updated chores")).toHaveText([existing]);
    await strawboar.getConfirmCancelButton().click();
    await expect(strawboar.getConfirmDialog()).toBeHidden();
    await expect(strawboar.getEditor(), "cancelling keeps the panel to edit the definitions").toBeVisible();
    await expect(strawboar.getRowLabels(existing)).toHaveText(["bath"]);

    await strawboar.getImportButton().click();
    await strawboar.getConfirmButton("Import").click();
    await expect(strawboar.getEditor()).toBeHidden();
    await expect(strawboar.getRowLabels(existing)).toHaveText(["bath", "daily"]);
    await expect(strawboar.getRowLabels(existing).first()).toHaveCSS("color", "rgb(248, 113, 113)");
    await expect(strawboar.getRowLabels(added)).toHaveText(["kitchen"]);
    await expect(strawboar.getSoonRows()).toHaveCount(2);
  });
});

test("opens import/export at the top of a long list", async ({ page, request }, testInfo) => {
  const labelIds: number[] = [];
  for (const name of ["a", "b"]) {
    const response = await request.post("/api/labels", { data: { name, color: "blue" } });
    labelIds.push(((await response.json()) as { id: number }).id);
  }
  for (let i = 0; i < 15; i++) {
    const response = await request.post("/api/chores", {
      data: { title: uniqueTitle(testInfo, `Chore ${i}`), interval_days: 7, next_due: todayInTokyoLikeTheWorker(), labels: labelIds },
    });
    expect(response.ok()).toBeTruthy();
  }
  const strawboar = await openPage({ page });

  await strawboar.openTransfer();

  await expect(strawboar.getImportButton()).toBeInViewport();
  expect(await strawboar.getDefinitionsScroll()).toEqual({ panel: 0, textarea: 0 });
});

test("keeps the tabs at the top while scrolling", async ({ page, request }, testInfo) => {
  for (let i = 0; i < 20; i++) {
    const response = await request.post("/api/chores", {
      data: { title: uniqueTitle(testInfo, `Chore ${i}`), interval_days: 7, next_due: todayInTokyoLikeTheWorker(), labels: [] },
    });
    expect(response.ok()).toBeTruthy();
  }
  const strawboar = await openPage({ page });
  await expect(strawboar.getSoonRows()).toHaveCount(20);

  await strawboar.scrollToBottom();
  await expect(strawboar.getSoonRows().first()).not.toBeInViewport();
  await expect(strawboar.getSearchButton(), "the header stays at the top").toBeInViewport();
  await test.step("the other tabs can be reached however long Soon is", async () => {
    await strawboar.openLater();
  });
  await test.step("only the selected tab is in the tab order; the arrow keys reach the others", async () => {
    await expect(strawboar.getSoonTab()).toHaveAttribute("tabindex", "-1");
    await strawboar.getLaterTab().press("ArrowLeft");
    await expect(strawboar.getSoonTab()).toBeFocused();
    await expect(strawboar.getSoonTab()).toHaveAttribute("aria-selected", "true");
  });
});

test("searches a chore with the slash key or the button and opens it", async ({ page, request }, testInfo) => {
  const kettle = uniqueTitle(testInfo, "Descale kettle");
  const coffee = uniqueTitle(testInfo, "Descale coffee maker");
  const chores = [
    ...Array.from({ length: 20 }, (_, i) => ({ title: uniqueTitle(testInfo, `Chore ${i}`), next_due: isoDate(10) })),
    { title: kettle, next_due: isoDate(20) },
    { title: coffee, next_due: isoDate(0) },
  ];
  for (const { title, next_due } of chores) {
    const response = await request.post("/api/chores", { data: { title, interval_days: 30, next_due, labels: [] } });
    expect(response.ok()).toBeTruthy();
  }
  const strawboar = await openPage({ page });
  await expect(strawboar.getSoonRows()).toHaveCount(1);

  await strawboar.openSearch();
  await strawboar.getSearchInput().fill("DESCALE");
  await expect(strawboar.getSearchOptions(), "a part of the title in any case, Soon first").toHaveCount(2);
  await expect(strawboar.getSelectedSearchOption()).toContainText(coffee);
  await strawboar.getSearchInput().press("ArrowDown");
  await expect(strawboar.getSelectedSearchOption()).toContainText(kettle);
  await strawboar.getSearchInput().press("Enter");

  await expect(strawboar.getSearchDialog()).toBeHidden();
  await expect(strawboar.getLaterTab()).toHaveAttribute("aria-selected", "true");
  await expect(strawboar.getTitleInput()).toHaveValue(kettle);
  await expect(strawboar.getCurrentRow()).toContainText(kettle);
  await expect(strawboar.getCurrentRow(), "the last of a long list is scrolled to").toBeInViewport();

  await test.step("typing a slash in a field is not taken as the shortcut", async () => {
    await strawboar.getTitleInput().press("/");
    await expect(strawboar.getTitleInput(), "WebKit puts the caret at the start on focus").toHaveValue(/\//);
    await expect(strawboar.getSearchDialog()).toBeHidden();
    await strawboar.close();
  });

  await test.step("Escape closes the search, and nothing found is told", async () => {
    await strawboar.openSearch();
    await strawboar.getSearchInput().fill("garage");
    await expect(strawboar.getSearchDialog()).toContainText("No chores found.");
    await strawboar.getSearchInput().press("Enter");
    await expect(strawboar.getSearchDialog()).toBeVisible();
    await strawboar.getSearchInput().press("Escape");
    await expect(strawboar.getSearchDialog()).toBeHidden();
    await expect(strawboar.getEditor()).toBeHidden();
  });

  await test.step("a tap outside closes the search, but not a selection of the text dragged out of the field", async () => {
    await strawboar.getSearchButton().click();
    await strawboar.getSearchInput().fill("coffee");
    await strawboar.dragFromSearchInputToOutside();
    await expect(strawboar.getSearchDialog()).toBeVisible();
    await strawboar.getSearchInput().click();
    await expect(strawboar.getSearchDialog(), "a tap inside keeps it open").toBeVisible();
    await strawboar.tapOutsideModal({ hasTouch: !!testInfo.project.use.hasTouch });
    await expect(strawboar.getSearchDialog()).toBeHidden();
    await expect(strawboar.getEditor()).toBeHidden();
  });

  await test.step("the search button opens it empty again without a keyboard, and a click on a result opens it too", async () => {
    await strawboar.getSearchButton().click();
    await expect(strawboar.getSearchInput()).toBeFocused();
    await expect(strawboar.getSearchInput()).toHaveValue("");
    await strawboar.getSearchInput().fill("coffee");
    await strawboar.getSearchOptions().first().click();
    await expect(strawboar.getSoonTab()).toHaveAttribute("aria-selected", "true");
    await expect(strawboar.getTitleInput()).toHaveValue(coffee);
  });
});

test("serves the web app manifest", async ({ request }) => {
  const response = await request.get("/manifest.webmanifest");
  expect(response.ok()).toBeTruthy();
  expect(await response.json()).toMatchObject({ name: "strawboar", display: "standalone" });
  expect((await request.get("/icon-192.png")).ok()).toBeTruthy();
});

test("logs out through Cloudflare Access", async ({ page }) => {
  const strawboar = await openPage({ page });
  await test.step("Access serves this path in production; locally it is answered here", async () => {
    await page.route("**/cdn-cgi/access/logout", (route) => route.fulfill({ body: "logged out" }));
  });

  await test.step("the button of an open menu closes it instead of opening it again", async () => {
    await strawboar.getMenuButton().click();
    await expect(strawboar.getMenu()).toBeVisible();
    await strawboar.getMenuButton().click();
    await expect(strawboar.getMenu()).toBeHidden();
  });

  await strawboar.getMenuButton().click();
  await strawboar.getMenuItem("Log out").click();
  await strawboar.getConfirmCancelButton().click();
  await expect(strawboar.getConfirmDialog()).toBeHidden();
  await expect(strawboar.getSearchButton(), "loaded").toBeEnabled();

  await strawboar.getMenuButton().click();
  await strawboar.getMenuItem("Log out").click();
  await strawboar.getConfirmButton("Log out").click();

  await expect(page).toHaveURL(/\/cdn-cgi\/access\/logout$/);
});

test("reloads the page when loading fails", async ({ page }) => {
  const strawboar = await openPage({ page, failFirstLoad: true });
  await expect(strawboar.getText("Failed to load chores.")).toBeVisible();

  await strawboar.reloadPageAfterFailure();

  await expect(strawboar.getSearchButton(), "loaded").toBeEnabled();
});

test("rejects changes from another site", async ({ playwright, baseURL }) => {
  const request = await playwright.request.newContext({ baseURL, extraHTTPHeaders: { origin: "https://example.com" } });
  expect((await request.post("/api/chores/import", { data: "{}" })).status()).toBe(403);
  expect((await request.get("/api/chores")).ok()).toBeTruthy();
  await request.dispose();
});

function shortDate(offsetDays: number): string {
  const date = new Date(new Date(`${todayInTokyoLikeTheWorker()}T00:00:00Z`).getTime() + offsetDays * 86_400_000);
  const [, month, day] = date.toISOString().slice(0, 10).split("-");
  return `${month}/${day}`;
}

function isoDate(offsetDays: number): string {
  return new Date(new Date(`${todayInTokyoLikeTheWorker()}T00:00:00Z`).getTime() + offsetDays * 86_400_000).toISOString().slice(0, 10);
}

function nextMonthShortDate(iso: string): string {
  const [year, month, day] = iso.split("-").map(Number);
  const nextMonth = (month % 12) + 1;
  const nextYear = month === 12 ? year + 1 : year;
  const lastDay = new Date(Date.UTC(nextYear, nextMonth, 0)).getUTCDate();
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${pad(nextMonth)}/${pad(Math.min(day, lastDay))}`;
}

test("keeps a monthly chore on its day", async ({ page, request }, testInfo) => {
  const title = uniqueTitle(testInfo, "Pay rent");
  const firstDue = isoDate(10);
  const strawboar = await openPage({ page });

  await strawboar.addMonthlyChore(title, { firstDue, leadDays: "14" });
  await expect(strawboar.getSoonRow(title)).toContainText("monthly ");
  await expect(strawboar.getSoonRow(title)).toContainText("never");

  await test.step("done early, it is due on the same day of the next month", async () => {
    await strawboar.complete(title);
    await strawboar.openLater();
    await expect(strawboar.getLaterRow(title)).toContainText(nextMonthShortDate(firstDue));
    await strawboar.undoFromToast();
    await strawboar.openSoon();
    await expect(strawboar.getSoonRow(title)).toBeVisible();
  });

  await strawboar.openChore(title);
  await expect(strawboar.getRepeatTab("Monthly")).toHaveAttribute("aria-selected", "true");
  await expect(strawboar.getDayInput()).toHaveValue(String(Number(firstDue.slice(8))));
  await strawboar.getLeadDaysInput().fill("0");
  await strawboar.save();
  await expect(strawboar.getEditor()).toBeHidden();
  await strawboar.openLater();
  await expect(strawboar.getLaterRow(title)).toContainText(shortDate(10));

  await test.step("it cannot be done from Later, as that would skip a month", async () => {
    await expect(strawboar.getDoneButton(title)).toHaveCount(0);
    const { chores } = (await (await request.get("/api/chores")).json()) as { chores: { id: number; title: string }[] };
    const chore = chores.find((chore) => chore.title === title)!;
    expect((await request.post(`/api/chores/${chore.id}/complete`)).status()).toBe(400);
  });
});

test("does a chore ahead of time from Later", async ({ page }, testInfo) => {
  const title = uniqueTitle(testInfo, "Buy a gift");
  const strawboar = await openPage({ page });
  await strawboar.addOnceChore(title, { due: isoDate(10), leadDays: "3" });
  await strawboar.openLater();

  await strawboar.complete(title);

  await expect(strawboar.getUndoToast()).toContainText(`Done: ${title}`);
  await expect(strawboar.getLaterRow(title)).toHaveCount(0);
  await strawboar.reload();
  await strawboar.openRecent();
  await expect(strawboar.getRecentRow(title)).toBeVisible();
});

test("finishes a chore due once and brings it back", async ({ page }, testInfo) => {
  const title = uniqueTitle(testInfo, "Renew passport");
  const strawboar = await openPage({ page });

  await strawboar.addOnceChore(title, { due: isoDate(10), leadDays: "3" });
  await expect(strawboar.getSoonRow(title)).toHaveCount(0);
  await strawboar.openLater();
  await expect(strawboar.getLaterRow(title)).toContainText(shortDate(10));

  await test.step("its due date can be edited, as it does not follow completions", async () => {
    await strawboar.openChore(title);
    await expect(strawboar.getRepeatTab("Once")).toHaveAttribute("aria-selected", "true");
    await expect(strawboar.getDueInput()).toHaveValue(isoDate(10));
    await strawboar.getDueInput().fill(isoDate(2));
    await strawboar.save();
    await expect(strawboar.getEditor()).toBeHidden();
    await strawboar.openSoon();
    await expect(strawboar.getSoonRow(title)).toContainText("once");
    await expect(strawboar.getSoonRow(title)).toContainText(`due ${shortDate(2)}`);
  });

  await test.step("done, it is over instead of being due again", async () => {
    await strawboar.complete(title);
    await expect(strawboar.getUndoToast()).toContainText(`Done: ${title}`);
    await expect(strawboar.getSoonRow(title)).toHaveCount(0);
    await strawboar.reload();
    await expect(strawboar.getSearchButton(), "loaded").toBeEnabled();
    await expect(strawboar.getSoonRow(title)).toHaveCount(0);
    await strawboar.openLater();
    await expect(strawboar.getLaterRow(title)).toHaveCount(0);
    await strawboar.openRecent();
    await expect(strawboar.getRecentRow(title)).toBeVisible();
  });

  await strawboar.askUndoRecent(title);
  await expect(strawboar.getConfirmDialog()).toContainText(`done on ${shortDate(0)}`);
  await strawboar.getConfirmButton("Undo").click();
  await expect(strawboar.getRecentRow(title)).toHaveCount(0);
  await strawboar.openSoon();
  await expect(strawboar.getSoonRow(title)).toBeVisible();

  await strawboar.reload();
  await expect(strawboar.getSoonRow(title)).toContainText(`due ${shortDate(2)}`);
});

test("edits and archives a chore", async ({ page }, testInfo) => {
  const title = uniqueTitle(testInfo, "Wash sheets");
  const renamed = uniqueTitle(testInfo, "Wash all sheets");
  const description = "1. Strip the bed\n2. Wash them\n3. Dry them";
  const strawboar = await openPage({ page });
  await strawboar.addChore(title, "30");

  await strawboar.complete(title);
  await strawboar.openLater();
  await expect(strawboar.getLaterRow(title)).toContainText(shortDate(30));

  await test.step("the due date follows the last completion, so a new interval applies right away", async () => {
    await strawboar.openChore(title);
    await expect(strawboar.getFirstDueInput()).toHaveCount(0);
    await expect(strawboar.getDueInput()).toHaveCount(0);
    await strawboar.getTitleInput().fill(renamed);
    await strawboar.getIntervalInput().fill("20");
    await expect(strawboar.getDescriptionInput()).toHaveValue("");
    await strawboar.getDescriptionInput().fill(description);
    await strawboar.save();
    await expect(strawboar.getEditor()).toBeHidden();
    await expect(strawboar.getLaterRow(renamed)).toContainText(shortDate(20));
  });

  await strawboar.reload();
  await strawboar.openRecentChore(renamed);
  await expect(strawboar.getDescriptionInput()).toHaveValue(description);
  await test.step("undo so that the completion does not stay in the recent list", async () => {
    await strawboar.undoLastDone();
    await strawboar.close();
    await strawboar.openSoon();
    await expect(strawboar.getSoonRow(renamed)).toBeVisible();
  });

  await strawboar.openChore(renamed);
  await strawboar.cancelArchive();
  await expect(strawboar.getEditor()).toBeVisible();
  await strawboar.dismissArchive({ hasTouch: !!testInfo.project.use.hasTouch });
  await expect(strawboar.getEditor()).toBeVisible();
  await expect(strawboar.getSoonRow(renamed)).toBeVisible();

  await strawboar.archive();
  await expect(strawboar.getEditor()).toBeHidden();
  await expect(strawboar.getSoonRow(renamed)).toHaveCount(0);

  await strawboar.reload();
  await expect(strawboar.getSearchButton(), "loaded").toBeEnabled();
  await expect(strawboar.getText(renamed)).toHaveCount(0);
});

test("fits in the first view without scrolling", async ({ page, request }, testInfo) => {
  const chores = [
    ["Change toothbrush", 30, -5],
    ["Water plants", 4, 0],
    ["Clean kitchen fan", 90, 9],
    ["Replace water filter", 60, 18],
    ["Clean the fridge", 30, 25],
    ["Wash the car", 30, 40],
  ] as const;
  const base = new Date(`${todayInTokyoLikeTheWorker()}T00:00:00Z`).getTime();
  for (const [name, interval, offset] of chores) {
    const next_due = new Date(base + offset * 86_400_000).toISOString().slice(0, 10);
    const response = await request.post("/api/chores", {
      data: { title: uniqueTitle(testInfo, name), interval_days: interval, next_due, labels: [] },
    });
    expect(response.ok()).toBeTruthy();
  }

  const strawboar = await openPage({ page });
  await expect(strawboar.getSoonRows().first()).toBeVisible();

  expect(await strawboar.getOverflow()).toEqual({ x: 0, y: 0 });
});
