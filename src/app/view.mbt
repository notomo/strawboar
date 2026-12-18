///|
using @html {div, h1, h2, li, p, span, ul}

///|
let muted = "color:var(--ui-muted-foreground)"

///|
let number_style = "font-weight:600;font-variant-numeric:tabular-nums;color:var(--ui-foreground)"

///|
fn with_numbers(text : String) -> Array[Html] {
  number_words(text).mapi((i, entry) => {
    let (word, number) = entry
    let word = if i == 0 { word } else { " \{word}" }
    if number {
      span(style=["white-space:nowrap", number_style], word)
    } else {
      @html.text(word)
    }
  })
}

///|
fn[T] keyed(
  items : Array[T],
  key : (T) -> String,
  view : (T) -> Html,
) -> Map[String, Html] {
  Map::from_array(items.map(item => (key(item), view(item))))
}

///|
fn view(model : Model, store : Store) -> Html {
  @ui.theme(
    style=[
      "height:100dvh;display:flex;flex-direction:column;background:var(--ui-background);color:var(--ui-foreground)",
    ],
    [
      div(
        id="dashboard",
        style=["flex:1;min-height:0;overflow-y:auto;padding:0 1rem"],
        [
          sticky_view(model, store),
          div(
            style=[
              "box-sizing:border-box;max-width:40rem;margin:0 auto;padding:1rem 0 1.25rem",
            ],
            content_view(model, store),
          ),
        ],
      ),
      backdrop_view(model.panel_open, store),
      panel_view(model.panel, model.labels, store),
      confirm_view(model, store),
      search_view(model, store),
      undo_view(model.undo, store),
    ],
  )
}

///|
fn sticky_view(model : Model, store : Store) -> Html {
  div(
    style=[
      "box-sizing:border-box;max-width:40rem;margin:0 auto;position:sticky;top:0;z-index:12;display:flex;flex-direction:column;gap:0.75rem;padding:1.25rem 0 0.75rem;border-bottom:1px solid var(--ui-input);box-shadow:0 8px 12px -8px rgb(0 0 0 / 0.8);background:var(--ui-background)",
    ],
    [
      header_view(model, store),
      label_filter_view(model.labels, model.label_filter, store),
      match (model.load, model.today) {
        (Ready, Some(today)) => tabs_view(model, today, store)
        _ => @html.nothing
      },
      raised_backdrop_view(model.panel_open, store),
    ],
  )
}

///|
fn raised_backdrop_view(panel_open : Bool, store : Store) -> Html {
  if !panel_open {
    return @html.nothing
  }
  div(
    style=[
      "position:absolute;inset:0;background:rgb(0 0 0 / 0.4);cursor:pointer",
    ],
    on_click=() => store.update(Model::close_panel),
    "",
  )
}

///|
fn header_view(model : Model, store : Store) -> Html {
  div(
    style=[
      "display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:0.5rem",
    ],
    [
      h1(
        id="today",
        style=["margin:0;font-size:1.5rem;font-weight:600;white-space:nowrap"],
        model.today.map(long_date).unwrap_or(""),
      ),
      div(style=["display:flex;gap:0.25rem;margin-left:auto"], [
        @ui.button(
          size=Lg,
          disabled=model.today is None,
          on_click=() => store.update(model => model.open_new()),
          "+ Add",
        ),
        menu_view(store),
      ]),
    ],
  )
}

///|
fn filtered(
  model : Model,
  today : @schedule.Date,
) -> (@core.Dashboard, Array[@core.RecentDone]) {
  let chores = match model.label_filter {
    Some(id) => model.chores.filter(chore => chore.has_label(id))
    None => model.chores
  }
  let recent = match model.label_filter {
    Some(_) =>
      model.recent.filter(done => {
        chores.iter().any(chore => chore.id == done.chore_id)
      })
    None => model.recent
  }
  (@core.Dashboard::new(chores, today), recent)
}

///|
fn content_view(model : Model, store : Store) -> Html {
  match (model.load, model.today) {
    (Ready, Some(today)) => {
      let (dashboard, recent) = filtered(model, today)
      let state_of = (chore : @core.Chore) => row_state(model, chore.id)
      let labels_of = (chore : @core.Chore) => chore.labels_in(model.labels)
      div(style=["display:flex;flex-direction:column;gap:1.5rem"], [
        notice_view(model.notice),
        match model.tab {
          Soon =>
            chore_panel(Soon, dashboard.soon, chore => {
              chore_row(
                chore,
                labels_of(chore),
                today,
                state_of(chore),
                model.completing.contains(chore.id),
                store,
              )
            })
          Later =>
            chore_panel(Later, dashboard.later, chore => {
              later_row(
                chore,
                labels_of(chore),
                today,
                state_of(chore),
                model.completing.contains(chore.id),
                store,
              )
            })
          Done => recent_view(recent, model, today, store)
        },
      ])
    }
    (Failed, _) =>
      div(
        style=[
          "display:flex;flex-direction:column;gap:0.5rem;align-items:flex-start",
        ],
        [
          p(
            style=["margin:0"],
            "Failed to load chores. Reloading the page also signs in again if the session has expired.",
          ),
          @ui.button(
            variant=Outline,
            on_click=() => @web.reload(),
            "Reload page",
          ),
        ],
      )
    _ =>
      div(style=["display:flex;justify-content:center;padding:4rem 0"], [
        @ui.spinner(label="Loading", style=["width:2rem;height:2rem", muted]),
      ])
  }
}

///|
fn notice_view(notice : String) -> Html {
  if notice == "" {
    @html.nothing
  } else {
    p(id="notice", style=["margin:0;color:var(--ui-destructive)"], notice)
  }
}

///|
fn label_filter_view(
  labels : Array[@core.Label],
  label_filter : Int32?,
  store : Store,
) -> Html {
  if labels.is_empty() {
    return @html.nothing
  }
  div(
    id="label-filter",
    attrs=@html.Attrs::build().role("group").aria_label("Filter by label"),
    style=[
      "display:flex;gap:0.75rem;overflow-x:auto;min-width:0", room_for_the_selected_ring_style,
    ],
    keyed(labels, label => "label-\{label.id}", label => {
      let pressed = label_filter == Some(label.id)
      @ui.button(
        size=Sm,
        variant=Outline,
        on_click=() => {
          store.update(model => {
            ..model,
            label_filter: if pressed {
              None
            } else {
              Some(label.id)
            },
          })
        },
        attrs=@html.Attrs::build().aria_pressed(pressed.to_string()),
        style=[
          "flex-shrink:0;font-weight:400",
          label_chip_style(label.color),
          if pressed {
            selected_ring_style(label.color)
          } else {
            ""
          },
        ],
        label.name,
      )
    }),
  )
}

///|
let wider_than_the_icon_to_be_easy_to_tap = "width:3rem"

///|
fn menu_view(store : Store) -> Html {
  @ui.menu(
    id="app-menu",
    label="Menu",
    size=IconLg,
    trigger_style=[wider_than_the_icon_to_be_easy_to_tap, "font-size:1.25rem"],
    "⋮",
    [
      @ui.menu_item(
        on_select=() => store.update(model => model.open_transfer()),
        "Import / Export",
      ),
      @ui.menu_item(
        on_select=() => store.update(model => model.open_labels()),
        "Labels",
      ),
      @ui.menu_separator(),
      @ui.menu_item(on_select=() => store.ask_confirm(ConfirmLogout), "Log out"),
    ],
  )
}

///|
fn chore_menu_view(store : Store) -> Html {
  @ui.menu(
    id="chore-menu",
    label="Chore actions",
    trigger_style=["font-size:1.25rem"],
    "⋮",
    [
      @ui.menu_item(
        on_select=() => store.ask_confirm(ConfirmUndo),
        "Undo last done",
      ),
      @ui.menu_item(
        on_select=() => store.ask_confirm(ConfirmArchive),
        "Archive",
      ),
    ],
  )
}

///|
enum RowState {
  PanelClosed
  OpenInPanel
  PanelOpenForAnother
}

///|
fn undo_view(undo : Undo?, store : Store) -> Html {
  match undo {
    None => @html.nothing
    Some(undo) =>
      div(
        style=[
          "position:fixed;z-index:100;left:50%;bottom:1rem;transform:translateX(-50%);width:min(24rem,calc(100% - 2rem))",
        ],
        @ui.toast(
          id="undo-toast",
          title="Done: \{undo.title}",
          action=@ui.button(
            size=Sm,
            on_click=() => store.undo_completion(undo.completion_id),
            "Undo",
          ),
          style=[
            "background:var(--ui-secondary);border-color:var(--ui-ring);box-shadow:0 8px 24px rgb(0 0 0 / 0.6)",
          ],
        ),
      )
  }
}

///|
fn confirm_view(model : Model, store : Store) -> Html {
  let (title, description, action) = match (model.confirm, model.panel) {
    (Some(ConfirmLogout), _) =>
      (
        "Log out?",
        "You need to sign in again to use the dashboard.",
        Some(("Log out", () => @web.navigate("/cdn-cgi/access/logout"))),
      )
    (Some(ConfirmDeleteLabel), Some(Labels({ id: Some(_), name, .. }))) =>
      (
        "Delete label?",
        "\"\{name}\" is removed from every chore.",
        Some(("Delete", () => store.delete_label())),
      )
    (Some(ConfirmArchive), Some(ChoreEditor({ id: Some(_), title, .. }))) =>
      (
        "Archive chore?",
        "\"\{title}\" is hidden from the dashboard.",
        Some(("Archive", () => store.archive())),
      )
    (Some(ConfirmUndo), Some(ChoreEditor({ id: Some(_), title, .. }))) =>
      match model.latest_done() {
        Some(done) =>
          (
            "Undo last done?",
            "\"\{title}\" done on \{short_date(done.done_on)} is undone.",
            Some(("Undo", () => store.undo_completion(done.completion_id))),
          )
        None =>
          (
            "Nothing to undo",
            "\"\{title}\" was not done in the last 7 days.",
            None,
          )
      }
    (Some(ConfirmUndoDone(completion_id)), _) =>
      match
        model.recent.iter().find_first(r => r.completion_id == completion_id) {
        Some(done) =>
          (
            "Undo done?",
            "\"\{done.title}\" done on \{short_date(done.done_on)} is back on the dashboard.",
            Some(("Undo", () => store.undo_completion(completion_id))),
          )
        None => ("", "", None)
      }
    (Some(ConfirmImport(_, preview)), _) if preview.is_empty() =>
      ("Nothing to import", "The labels and chores are the same as now.", None)
    (Some(ConfirmImport(text, _)), _) =>
      (
        "Import?",
        "The following changes are saved.",
        Some(("Import", () => store.import_definitions(text))),
      )
    _ => ("", "", None)
  }
  let details = match model.confirm {
    Some(ConfirmImport(_, preview)) => import_changes_view(preview)
    _ => @html.nothing
  }
  @ui.alert_dialog(
    id=CONFIRM_ID,
    closedby="any",
    attrs=@html.Attrs::build()
      .aria_labelledby("confirm-title")
      .aria_describedby("confirm-description"),
    style=["position:fixed;z-index:30"],
    @html.form(method_="dialog", [
      @ui.dialog_header([
        @ui.dialog_title(id="confirm-title", title),
        @ui.dialog_description(id="confirm-description", description),
      ]),
      details,
      @ui.dialog_footer(
        match action {
          Some((text, action)) =>
            [
              @ui.dialog_cancel("Cancel"),
              @ui.button(
                type_="submit",
                variant=Destructive,
                on_click=action,
                text,
              ),
            ]
          None => [@ui.dialog_cancel("OK")]
        },
      ),
    ]),
  )
}

///|
fn import_changes_view(preview : @core.ImportPreview) -> Html {
  let sections = [
    ("Added labels", preview.added_labels),
    ("Updated labels", preview.updated_labels),
    ("Added chores", preview.added_chores),
    ("Updated chores", preview.updated_chores),
  ].filter(section => !section.1.is_empty())
  div(
    id="import-changes",
    style=[
      "display:flex;flex-direction:column;gap:0.75rem;max-height:50vh;overflow-y:auto;font-size:0.875rem",
    ],
    sections.map(section => {
      let (heading, names) = section
      div(attrs=@html.Attrs::build().role("group").aria_label(heading), [
        p(
          style=["margin:0 0 0.25rem;font-size:0.875rem;font-weight:500", muted],
          "\{heading} (\{names.length()})",
        ),
        ul(
          style=["margin:0;padding-left:1.25rem;overflow-wrap:anywhere"],
          names.map(name => li(name)),
        ),
      ])
    }),
  )
}

///|
fn search_view(model : Model, store : Store) -> Html {
  let today = model.today
  @ui.search_dialog(
    id=SEARCH_ID,
    label="Search chores",
    placeholder="Search chores",
    query=model.search.map(search => search.query).unwrap_or(""),
    options=model
      .search_results()
      .map(chore => {
        (
          "chore-\{chore.id}",
          div(
            style=[
              "flex:1;min-width:0;display:flex;align-items:baseline;justify-content:space-between;gap:0.75rem",
            ],
            [
              title_text(chore.title, chore.labels_in(model.labels)),
              span(style=["flex-shrink:0;font-size:0.8125rem", muted], [
                @html.text(
                  match today.map(today => chore.urgency(today)) {
                    Some(Soon) => "Soon · "
                    _ => "Later · "
                  },
                ),
                span(style=[number_style], short_date(chore.next_due)),
              ]),
            ],
          ),
        )
      }),
    active=model.search.map(search => search.active).unwrap_or(0),
    empty="No chores found.",
    on_input=store.input(Model::input_search),
    on_move=delta => store.update(model => model.move_search(delta)),
    on_select=index => store.select_search(index),
    on_close=() => store.update(Model::close_search),
  )
}
