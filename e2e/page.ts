import { expect, type Page } from "@playwright/test";

export async function openPage({ page, failFirstLoad = false }: { page: Page; failFirstLoad?: boolean }) {
  if (failFirstLoad) {
    await page.route("**/api/chores", (route) => route.abort(), { times: 1 });
  }
  await page.addInitScript(() => {
    document.addEventListener("DOMContentLoaded", () => {
      const transitionsThatEveryActionWouldWaitFor = document.createElement("style");
      const style = transitionsThatEveryActionWouldWaitFor;
      style.textContent =
        "*, *::before, *::after, ::backdrop { transition-duration: 0s !important; transition-delay: 0s !important; animation-duration: 0s !important; }";
      document.head.append(style);
    });
  });
  await page.goto("/");

  const editor = page.locator("#chore-editor");
  const labelFilter = page.locator("#label-filter");
  const recent = page.locator("#recent");
  const undoToast = page.locator("#undo-toast");
  const confirmDialog = page.getByRole("alertdialog");
  const searchDialog = page.getByRole("dialog", { name: "Search chores" });

  const strawboarPage = {
    reload: async () => {
      await page.reload();
    },
    reloadPageAfterFailure: async () => {
      await page.getByRole("button", { name: "Reload page" }).click();
    },

    getText: (text: string) => page.getByText(text),

    getSoonTab: () => page.locator("#soon-tab"),
    getSoonPanel: () => page.locator("#soon"),
    getSoonRows: () => page.locator("#soon li"),
    getSoonRow: (title: string) => page.locator("#soon li", { hasText: title }),
    getLaterTab: () => page.locator("#later-tab"),
    getLaterRow: (title: string) => page.locator("#later li", { hasText: title }),
    getCurrentRow: () => page.locator('li[aria-current="true"]'),
    getDoneButton: (title: string) => page.getByRole("button", { name: `Done: ${title}` }),

    getRecent: () => recent,
    getRecentTab: () => page.locator("#recent-tab"),
    getRecentCaption: () => page.locator("#recent-caption"),
    getRecentRow: (title: string) => recent.locator("li", { hasText: title }),

    getUndoToast: () => undoToast,
    getUndoToastButton: () => undoToast.getByRole("button", { name: "Undo" }),

    getLabelFilter: () => labelFilter,
    getLabelFilterButtons: () => labelFilter.getByRole("button"),
    getLabelFilterButton: (name: string) => labelFilter.getByRole("button", { name }),
    getRowLabels: (title: string) =>
      page.locator("#soon li, #later li", { hasText: title }).locator(".ui-badge"),

    getAddButton: () => page.getByRole("button", { name: "+ Add" }),
    getEditor: () => editor,
    getEditorBackdrop: () => page.locator("#editor-backdrop"),
    getTitleInput: () => editor.getByLabel("Title"),
    getDescriptionInput: () => editor.getByLabel("Description"),
    getIntervalInput: () => editor.getByLabel("Every (days)"),
    getRepeatTab: (name: string) =>
      editor.getByRole("tablist", { name: "Repeat" }).getByRole("tab", { name, exact: true }),
    getMonthsInput: () => editor.getByLabel("Every (months)"),
    getDayInput: () => editor.getByLabel("Day of month"),
    getLeadDaysInput: () => editor.getByLabel("Soon from (days before)"),
    getLabelToggle: (name: string) =>
      editor.getByRole("group", { name: "Labels" }).getByRole("button", { name, exact: true }),
    getFirstDueInput: () => editor.getByLabel("First due"),
    getDueInput: () => editor.getByLabel("Due", { exact: true }),
    getEditorError: () => editor.locator("#chore-editor-error"),
    getSaveButton: () => editor.getByRole("button", { name: "Save" }),
    getCloseButton: () => editor.getByRole("button", { name: "Close" }),
    getChoreMenuButton: () => editor.getByRole("button", { name: "Chore actions" }),

    getConfirmDialog: () => confirmDialog,
    getConfirmButton: (name: string) => confirmDialog.getByRole("button", { name, exact: true }),
    getConfirmCancelButton: () => confirmDialog.getByRole("button", { name: "Cancel" }),

    getSearchDialog: () => searchDialog,
    getSearchInput: () => searchDialog.getByRole("combobox"),
    getSearchOptions: () => searchDialog.getByRole("option"),
    getSelectedSearchOption: () => searchDialog.getByRole("option", { selected: true }),

    openSearch: async () => {
      await page.keyboard.press("/");
      await expect(searchDialog).toBeVisible();
      await expect(strawboarPage.getSearchInput()).toBeFocused();
    },

    tapOutsideModal: async ({ hasTouch }: { hasTouch: boolean }) => {
      if (hasTouch) {
        await page.touchscreen.tap(8, 8);
      } else {
        await page.mouse.click(8, 8);
      }
    },

    dragFromSearchInputToOutside: async () => {
      const box = (await strawboarPage.getSearchInput().boundingBox())!;
      await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
      await page.mouse.down();
      await page.mouse.move(8, 8);
      await page.mouse.up();
    },

    getSearchButton: () => page.getByRole("button", { name: "Search" }),

    getMenuButton: () => page.getByRole("button", { name: "Menu" }),
    getMenu: () => page.getByRole("menu"),
    getMenuItem: (name: string) => page.getByRole("menuitem", { name }),
    getLabelList: () => editor.locator("#label-list"),
    getLabelListButton: (name: string) => editor.getByRole("button", { name: `Edit label: ${name}` }),
    getLabelNameInput: () => editor.getByLabel("Name"),
    getLabelColorButton: (color: string) =>
      editor.getByRole("group", { name: "Color" }).getByRole("button", { name: color, exact: true }),
    getAddLabelButton: () => editor.getByRole("button", { name: "Add label" }),
    getDeleteLabelButton: () => editor.getByRole("button", { name: "Delete" }),
    getLabelFormError: () => editor.locator("#label-form-error"),

    getDefinitionsInput: () => editor.getByLabel("Definitions"),
    getImportButton: () => editor.getByRole("button", { name: "Import", exact: true }),
    getTransferError: () => editor.locator("#transfer-error"),

    openTransfer: async () => {
      await strawboarPage.getMenuButton().click();
      await strawboarPage.getMenuItem("Import / Export").click();
    },

    importDefinitions: async (text: string) => {
      await strawboarPage.getDefinitionsInput().fill(text);
      await strawboarPage.getImportButton().click();
    },

    getImportChanges: (heading: string) =>
      confirmDialog.getByRole("group", { name: heading }).getByRole("listitem"),

    addChore: async (title: string, interval: string, labels: string[] = []) => {
      await strawboarPage.getAddButton().click();
      await strawboarPage.getTitleInput().fill(title);
      await strawboarPage.getIntervalInput().fill(interval);
      for (const label of labels) {
        await strawboarPage.getLabelToggle(label).click();
      }
      await strawboarPage.getSaveButton().click();
      await expect(editor).toBeHidden();
    },

    addMonthlyChore: async (title: string, { firstDue, leadDays }: { firstDue: string; leadDays: string }) => {
      await strawboarPage.getAddButton().click();
      await strawboarPage.getTitleInput().fill(title);
      await strawboarPage.getRepeatTab("Monthly").click();
      await strawboarPage.getMonthsInput().fill("1");
      await expect(strawboarPage.getDayInput(), "a new chore is due on the day of its first due date").toHaveCount(0);
      await strawboarPage.getLeadDaysInput().fill(leadDays);
      await strawboarPage.getFirstDueInput().fill(firstDue);
      await strawboarPage.getSaveButton().click();
      await expect(editor).toBeHidden();
    },

    addOnceChore: async (title: string, { due, leadDays }: { due: string; leadDays: string }) => {
      await strawboarPage.getAddButton().click();
      await strawboarPage.getTitleInput().fill(title);
      await strawboarPage.getRepeatTab("Once").click();
      await strawboarPage.getLeadDaysInput().fill(leadDays);
      await strawboarPage.getDueInput().fill(due);
      await strawboarPage.getSaveButton().click();
      await expect(editor).toBeHidden();
    },

    openLabels: async () => {
      await strawboarPage.getMenuButton().click();
      await strawboarPage.getMenuItem("Labels").click();
      await expect(strawboarPage.getLabelNameInput()).toBeVisible();
    },

    addLabel: async (name: string, color?: string) => {
      await strawboarPage.getLabelNameInput().fill(name);
      if (color) {
        await strawboarPage.getLabelColorButton(color).click();
      }
      await strawboarPage.getAddLabelButton().click();
      await expect(strawboarPage.getLabelListButton(name)).toBeVisible();
    },

    selectLabel: async (name: string) => {
      const button = strawboarPage.getLabelListButton(name);
      const current = await button.getAttribute("aria-current");
      await button.click();
      await expect(
        button,
        "the form has switched, so that typing right after it is not overwritten by the re-render",
      ).toHaveAttribute("aria-current", current === "true" ? "false" : "true");
    },

    deleteLabel: async () => {
      await strawboarPage.getDeleteLabelButton().click();
      await strawboarPage.getConfirmButton("Delete").click();
    },

    openChore: async (title: string) => {
      await page.locator("#soon li, #later li", { hasText: title }).getByText(title).click();
    },

    openSoon: async () => {
      await strawboarPage.getSoonTab().click();
      await expect(strawboarPage.getSoonTab()).toHaveAttribute("aria-selected", "true");
    },

    openLater: async () => {
      await strawboarPage.getLaterTab().click();
      await expect(strawboarPage.getLaterTab()).toHaveAttribute("aria-selected", "true");
    },

    openRecent: async () => {
      await strawboarPage.getRecentTab().click();
      await expect(strawboarPage.getRecentTab()).toHaveAttribute("aria-selected", "true");
    },

    complete: async (title: string) => {
      await strawboarPage.getDoneButton(title).click();
    },

    undoFromToast: async () => {
      await strawboarPage.getUndoToastButton().click();
    },

    openRecentChore: async (title: string) => {
      await strawboarPage.openRecent();
      await strawboarPage.getRecentRow(title).first().getByText(title).click();
    },

    askUndoLastDone: async () => {
      await strawboarPage.openChoreMenuItem("Undo last done");
      await expect(confirmDialog).toBeVisible();
    },

    undoLastDone: async () => {
      await strawboarPage.askUndoLastDone();
      await strawboarPage.getConfirmButton("Undo").click();
      await expect(confirmDialog).toBeHidden();
    },

    askUndoRecent: async (title: string) => {
      await strawboarPage.getRecentRow(title).getByRole("button", { name: `Actions: ${title}` }).click();
      await strawboarPage.getMenuItem("Undo").click();
      await expect(confirmDialog).toBeVisible();
    },

    toggleLabelFilter: async (name: string) => {
      await strawboarPage.getLabelFilterButton(name).click();
    },

    save: async () => {
      await strawboarPage.getSaveButton().click();
    },

    close: async () => {
      await strawboarPage.getCloseButton().click();
    },

    openChoreMenuItem: async (name: string) => {
      await strawboarPage.getChoreMenuButton().click();
      await strawboarPage.getMenuItem(name).click();
    },

    archive: async () => {
      await strawboarPage.openChoreMenuItem("Archive");
      await strawboarPage.getConfirmButton("Archive").click();
    },

    cancelArchive: async () => {
      await strawboarPage.openChoreMenuItem("Archive");
      await expect(confirmDialog).toBeVisible();
      await strawboarPage.getConfirmCancelButton().click();
      await expect(confirmDialog).toBeHidden();
    },

    dismissArchive: async ({ hasTouch }: { hasTouch: boolean }) => {
      await strawboarPage.openChoreMenuItem("Archive");
      await expect(confirmDialog).toBeVisible();
      const box = (await confirmDialog.boundingBox())!;
      await page.mouse.click(box.x + 6, box.y + box.height / 2);
      await expect(confirmDialog, "a tap on its padding keeps it open").toBeVisible();
      await strawboarPage.tapOutsideModal({ hasTouch });
      await expect(confirmDialog).toBeHidden();
    },

    tapOutsideEditor: async ({ hasTouch, onHeader = false }: { hasTouch: boolean; onHeader?: boolean }) => {
      const leftEdgeOutsideThePanelOnEveryViewport = 8;
      const y = onHeader ? 8 : 300;
      if (hasTouch) {
        await page.touchscreen.tap(leftEdgeOutsideThePanelOnEveryViewport, y);
      } else {
        await page.mouse.click(leftEdgeOutsideThePanelOnEveryViewport, y);
      }
    },

    isNarrow: () => page.viewportSize()!.width < 640,

    getDefinitionsScroll: () =>
      strawboarPage.getDefinitionsInput().evaluate((textarea) => ({
        panel: textarea.closest("dialog")!.scrollTop,
        textarea: textarea.scrollTop,
      })),

    scrollToBottom: async () => {
      await page.locator("#dashboard").evaluate((element) => element.scrollTo(0, element.scrollHeight));
    },

    getOverflow: () =>
      page.evaluate(() =>
        [document.scrollingElement!, document.getElementById("dashboard")!]
          .map((element) => ({
            x: element.scrollWidth - element.clientWidth,
            y: element.scrollHeight - element.clientHeight,
          }))
          .reduce((a, b) => ({ x: Math.max(a.x, b.x), y: Math.max(a.y, b.y) })),
      ),
  };

  return strawboarPage;
}
