# AGENTS.md

This file provides guidance to coding agents when working with code in this repository.

## Project Overview

A personal life-TODO dashboard. A single Cloudflare Worker serves an SPA and a JSON API, both written in MoonBit (JS target) with no UI framework, backed by Cloudflare D1 and protected by Cloudflare Access. It is built and run with the `cf` CLI and `@cloudflare/vite-plugin` (configured in `cloudflare.config.ts`), not Wrangler.

**This is a public repository.** Never commit secrets, account IDs, personal data or Access settings (team domain, AUD).

## Development Commands

```bash
node --run dev            # Vite with the Worker and a local D1 (5173)
node --run db:seed:local  # Replace the local D1 data with test data (db/seed.sql, dates relative to today)
node --run db:seed:check  # Apply the seed to a fresh local D1 to check it still works (in check_all and CI)
node --run build          # cf build (vite build, which runs moon build for the Worker)
node --run check          # Type check (MoonBit, TypeScript) and format check
node --run format         # Format MoonBit code
node --run test           # MoonBit tests (js target)
node --run prove          # Prove the contracts of src/core/schedule with moon prove (requires z3: `sudo apt install z3`)
node --run test:e2e       # Playwright (desktop, mobile, tablet/WebKit) in parallel, each against its own vite preview (8788-8790) with a fresh local D1 (requires .dev.vars, and `npx playwright install-deps webkit` for WebKit)
node --run icons          # Render the icons of src/app/public from src/app/icon/icon.svg
```

For local development and E2E, copy `.dev.vars.example` to `.dev.vars`: `DEV_AUTH_BYPASS_EMAIL` skips Cloudflare Access for localhost requests, and the others are Worker secrets that are not used locally. `db/d1.ts` runs `cf d1 <command> <database ID> [options]`, as cf takes the database only by ID (`databaseId` of `cloudflare.config.ts`); its local commands use the state of the Vite dev server unless `--persist-to` is given.

## Quality Checks

**IMPORTANT**: Before completing any task, run `node --run check_all` to ensure all checks pass.

## Package Structure

```
src/
├── core/            # Shared domain logic and API types (pure, used by app and server)
│   └── schedule/    # Date and Repeat, with contracts proved by `moon prove`
├── app/             # Frontend: views of lib/html and lib/ui, the store and its actions
├── server/          # Worker fetch handler and API routes (exports `fetch`)
├── lib/             # Generic packages with no knowledge of this app
│   ├── web/         # JS FFI for Web standard APIs (Fetch API, WebCrypto, base64, time) and running async tasks
│   ├── dom/         # JS FFI for the DOM (nodes, events, dialogs, popovers)
│   ├── html/        # Virtual DOM: elements, keyed updates and `App` (the model, rendered on each change)
│   ├── ui/          # Dark-themed UI components on lib/html with ui.css (buttons, tabs, sheet, dialog, menu, toast)
│   └── cloudflare/  # Cloudflare specific: Worker env bindings, D1, Cloudflare Access JWT verification
└── rules/           # Tests of the rules below that can be checked from the files (dependencies, FFI, ...)
db/                  # D1 migrations, the seed for the local D1 and `d1.ts` (runs `cf d1` for the DB binding)
e2e/                 # Playwright tests
```

## Package Rules

- `src/lib/` holds no app specific policy (e.g. cache headers are set by `server`).
- Files other than MoonBit live in the directory of the package they belong to: `src/app` has `public/` (icons generated from `icon/`: `icon.svg` has a full-bleed background so that it also works as a maskable icon, and the favicon, shown as is, gets rounded corners), and `src/server/worker.js` is the Worker entry. The top-level code of the MoonBit server generates a random hash seed, which Workers disallow in global scope, so the `moonbit` plugin of `vite.config.ts` wraps the package into a function that `worker.js` runs on the first request. The exception is `index.html`, which loads the app as `/main.js`: it is in the Vite root, the repository root, as `@cloudflare/vite-plugin` reads `cloudflare.config.ts` and writes the build output there.
- Add a new file under `db/migrations/` for schema changes; never edit applied migrations.

## Important Notes

- **Authentication**: every `/api/*` request must pass `authenticate` in `src/server`. The local bypass only applies to localhost, and only builds in the `development` and `e2e` modes have it, as `.dev.vars` is never deployed. `ALLOWED_EMAILS` (comma separated) is checked besides the Access policy, in case the policy lets in more people. A request that changes data must be same-origin (`Sec-Fetch-Site`, or `Origin` without it), as a form of another site can send a simple request without a preflight. The Access keys are refetched once when a key is not found, as it may have been rotated. API responses are never cached, as they depend on the user's data. Preview URLs are off, as a URL per version would easily be left outside of Access, and the manifest is fetched with cookies, as Access protects every path (both checked in `src/rules`).
- **Dates**: chores use local dates (`YYYY-MM-DD`), not timestamps. "Today" is decided by the Worker and returned from `GET /api/chores`.
- **Chores due once**: `Once` of `Repeat` in `src/core`. Completing one archives it, so that its title can be reused, and undoing the completion unarchives it. As an archived chore cannot be opened, its row in Done has a ⋮ menu to undo.
- **Completions**: kept for `COMPLETION_RETENTION_DAYS` (90) days in `src/core`; the daily cron of `cloudflare.config.ts` (`scheduled` in `src/server`) deletes older ones, except those of chores due once, which are kept for now. They are only read for the recent list and undo, as the schedule of a chore is in `chores`. To run the cron locally, `POST /cdn-cgi/local/explorer/api/local/scheduled?worker=strawboar` with `{"cron":"0 19 * * *"}` (4:00 in Asia/Tokyo, as cron is in UTC) while `node --run dev` runs.
- **Concurrency**: the Worker writes with `db.batch`, a single transaction, and makes each statement depend on what it read, raising `Conflict` when nothing matched. Completing needs the chore as read (same `next_due`, not archived), so that a second press does not complete it twice, and undoing needs the completion to still be the latest, checked again in the batch as the chore may be completed after the read. The statements of a batch see the same data, as none of them changes what the others check. Undoing the completion of a chore due once unarchives it, unless its title was taken by another chore since. An import saves the labels first, as the chores refer to their ids.
- **Domain rules** (scheduling, undo, labels, import) live in `src/core` with their unit tests; the app and the server use them instead of having their own.
- **Proofs**: `src/core/schedule` is the only package with `proof_enabled`, as the proof support of moon (experimental) does not handle `Array` or `String` processing; keep the rest of `src/core` out of it. Contracts are in the `where` blocks of the `.mbt` files and the predicates in `repeat.mbtp`. A function called from a contracted one needs its own contract or `#proof_pure`; `add_months_unproved` is a trusted boundary (`proof_axiomatized` with a trivial contract), as the date arithmetic is not proved. Integers are treated as unbounded, so overflow is not checked, and `valid_repeat` is what `validate_repeat` of `src/core` checks before a repeat is saved. The Why3 bundled with moon recognizes z3 4.8.7 to 4.12 (4.8.12 in Ubuntu 24.04, also used in CI).
- **App state**: not the Elm architecture (no messages or `update`). How the model changes on each event is a pure `Model` method in `src/app/state.mbt`, tested in `state_wbtest.mbt`. The actions of `src/app/store.mbt` run those methods and the async requests of `src/app/api.mbt` on the `@html.App`, and the views run the actions on their events. `lib/html` renders on the next animation frame; a child without a key is identified by its position as written (`nothing` keeps its slot), so give list items a key (`keyed` in the views): matched by position, an element would be reused for another item and the transitions of its buttons would fade from the old one, and a key includes the kind of the id (`chore-1`), as one list element shows other kinds of items. It renders on an animation frame rather than in a microtask, as rendering in the middle of an event could remove the element whose default action is still to come (e.g. a submit button). Nodes stay where they are unless their order changes (removed ones go first), so that open dialogs, popovers and focus are kept, and `set_value_keeping_caret` sets only a changed value, keeping the caret and the IME composition. A change that depends on a response checks that the model still matches it (e.g. `saved(id, ...)` closes the panel only if it still shows that chore).
- **UI**: use the components of `src/lib/ui` (dark theme) and inline `style` for layout. A component missing there is added to `src/lib/ui` with native elements (`<dialog>`, popover) rather than built in the app. One chore per row; clickable areas must look clickable. Editing happens in a non-modal panel (`@ui.sheet`) overlaid on the right, not a modal. Less frequent actions go to a ⋮ menu instead of buttons. Actions that are hard to undo (archiving a chore, undoing a completion, deleting a label, importing) ask for confirmation in a `@ui.alert_dialog` first, which a click outside of it cancels; an import lists what it adds and updates (`ImportPreview` of `src/core`), leaving out what would stay the same. The dashboard must fit in the first view without scrolling on both desktop and mobile (checked in E2E). Inline `style` given to a component of `src/lib/ui` comes after its class and overrides it. Labels have a fixed palette that stays readable on the dark theme, without gray, which would look like the neutral UI.
- **Search**: `/` (outside of fields and modal dialogs, `@ui.on_shortcut`) or the search button of the header, for devices without a keyboard, opens a modal search of the chore titles (`@ui.search_dialog`, `Dashboard::search` of `src/core`). Choosing a result switches to its tab, clears a label filter that hides it, scrolls to its row and opens it in the panel. IME composition does not choose a result with Enter.
- **Modal dialogs**: a tap on the `::backdrop` closes `@ui.alert_dialog` and `@ui.search_dialog` through `closed_by_backdrop` instead of `closedby="any"`, which some browsers do not support as with the panel. The target of such a tap is the dialog itself, as for a tap on its padding, so the position is checked too, and the press must also start there, so that dragging a text selection out of a field keeps it open.
- **Panel and backdrop**: a tap outside of the panel closes it through a backdrop instead of the native `closedby` light dismiss, which some browsers (e.g. on tablets) do not support; the backdrop has `cursor:pointer` so that iOS Safari dispatches taps on it. While the panel is open, the sticky header and the chore rows are raised above it with their own backdrop on a positioned element (`raised_backdrop_view`), so that tapping another row switches the panel, and the row open in the panel ignores taps so that tapping it closes the panel. A menu is a popover: a click on an item hides it after the item handles it, and its button remembers on pointerdown whether it was open, as the popover is already closed by the click.
- **E2E**:
  - E2E covers what needs the browser, the Worker and D1 together: the main user flows (each through the UI and kept after reload), layout and scrolling, differences between devices, how panels and dialogs open and close, and what the Worker serves.
  - Rules that live in `src/core` (dates, urgency, ordering, validation, import matching) are covered by its unit tests. E2E checks one representative case of each, e.g. one error message per form.
  - One test per user goal. Extend an existing test with a related check instead of adding a near-duplicate one.
  - Each Playwright project has its own Worker (`vite preview` of an `e2e` mode build) and local D1, so that the projects run in parallel while the tests of a project share the database and run one by one. The web servers start one by one: the first one builds the assets and copies a migrated local D1 for all.

## Accepted Trade-offs

Known limitations kept on purpose for a personal app; do not report them as issues unless the situation changes.

- **Today across midnight**: "today" is only refreshed by reloading, so a page left open (e.g. a PWA resumed from the background) keeps the previous day. A reload on `@sub.on_visibility_change` would fix it if needed.
- **Deploy**: `deploy.yaml` applies migrations before deploying, so the old Worker briefly runs on the new schema; this is fine as long as migrations are additive. Dependabot patch and minor updates (cf, `@cloudflare/vite-plugin` and vite included) are auto-merged and deployed once CI passes.

## Coding Style

**Prefer iterator methods over for loops**: Use `map`, `fold`, `filter`, `Array::makei` etc. for collection processing. Use `for` loops only for complex control flow (`continue`/`break`) or while-style loops.

**Prefer match over if-else chains**: Use `match` expressions for pattern matching — enables exhaustiveness checking, clearer intent, and better destructuring support.

**No comments**: put a reason in a name, a type, a test (its name, `msg`, an E2E `test.step` or `expect` message, or the `reason` of a rule) or this file instead, and when something is changed for a reason found nowhere else, write it in the commit message. `src/rules` fails on any comment; applied migrations and generated files are exempt.
