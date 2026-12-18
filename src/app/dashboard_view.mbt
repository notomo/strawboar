///|
fn list_style() -> String {
  "list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:0.5rem"
}

///|
fn tab_id(tab : Tab) -> String {
  match tab {
    Soon => "soon"
    Later => "later"
    Done => "recent"
  }
}

///|
fn tabs_view(model : Model, today : @schedule.Date, store : Store) -> Html {
  let (dashboard, recent) = filtered(model, today)
  @ui.tabs_list(
    aria_label="Chores",
    style=[
      "width:100%;gap:0.375rem;background:transparent;--ui-tab-active-bg:var(--ui-accent);--ui-tab-active-border:var(--ui-primary);--ui-tab-active-shadow:0 0 0 1px var(--ui-primary)",
    ],
    [
      (Soon, "Soon", dashboard.soon.length()),
      (Later, "Later", dashboard.later.length()),
      (Done, "Done", recent.length()),
    ].map(entry => {
      let (tab, name, count) = entry
      let id = tab_id(tab)
      let selected = model.tab == tab
      @ui.tab(
        id="\{id}-tab",
        selected~,
        controls=id,
        on_select=() => store.update(model => { ..model, tab, }),
        style=[
          "padding-block:0.375rem;padding-inline:1rem;justify-content:space-between",
          if selected {
            "font-weight:600"
          } else {
            "--ui-tab-border:var(--ui-input);--ui-tab-bg:var(--ui-outline-background)"
          },
        ],
        [
          @html.text("\{name} "),
          @ui.badge(
            variant=Secondary,
            style=[
              "font-size:0.875rem;font-weight:600;font-variant-numeric:tabular-nums;background:var(--ui-input)",
            ],
            "\{count}",
          ),
        ],
      )
    }),
  )
}

///|
fn tab_panel(tab : Tab, caption : String?, content : Html) -> Html {
  let id = tab_id(tab)
  @ui.tab_panel(
    id~,
    labelledby="\{id}-tab",
    selected=true,
    style=["display:flex;flex-direction:column;gap:0.5rem;outline:none"],
    [
      match caption {
        Some(caption) =>
          p(
            id="\{id}-caption",
            style=["margin:0 0.5rem;font-size:0.875rem", muted],
            with_numbers(caption),
          )
        None => @html.nothing
      },
      content,
    ],
  )
}

///|
fn chore_panel(
  tab : Tab,
  chores : Array[@core.Chore],
  row : (@core.Chore) -> Html,
) -> Html {
  tab_panel(
    tab,
    None,
    ul(style=[list_style()], keyed(chores, chore => "chore-\{chore.id}", row)),
  )
}

///|
fn recent_caption(today : @schedule.Date) -> String {
  let from = today.add_days(1 - @core.RECENT_DAYS)
  "\{short_date(from)} – \{short_date(today)}"
}

///|
fn card_style() -> String {
  "display:flex;align-items:center;gap:0.5rem;padding:0.375rem;border:1px solid var(--ui-border);border-radius:var(--ui-radius);background:var(--ui-card)"
}

///|
fn row_state(model : Model, chore_id : Int32) -> RowState {
  match (model.panel_open, model.selected_id()) {
    (false, _) => PanelClosed
    (true, Some(id)) if id == chore_id => OpenInPanel
    (true, _) => PanelOpenForAnother
  }
}

///|
fn chore_row_id(id : Int32) -> String {
  "chore-row-\{id}"
}

///|
fn card(state : RowState, id? : String, content : Array[Html]) -> Html {
  if state is OpenInPanel {
    li(
      id?,
      attrs=@html.Attrs::build().aria_current("true"),
      style=[
        card_style(),
        "position:relative;z-index:11;pointer-events:none;border-color:var(--ui-primary);box-shadow:0 0 0 1px var(--ui-primary);background:var(--ui-accent)",
      ],
      content,
    )
  } else {
    li(id?, style=[card_style()], content)
  }
}

///|
fn edit_area(
  chore_id : Int32,
  state : RowState,
  store : Store,
  content : Array[Html],
) -> Html {
  @ui.button(
    variant=Ghost,
    on_click=() => store.update(model => model.open_chore(chore_id)),
    style=[
      "flex:1;min-width:0;height:auto;justify-content:space-between;gap:0.75rem;padding:0.625rem 0.75rem;text-align:left;white-space:normal;font-weight:inherit",
      match state {
        PanelOpenForAnother => "position:relative;z-index:11"
        PanelClosed | OpenInPanel => ""
      },
    ],
    [
      div(
        style=[
          "display:flex;flex-direction:column;gap:0.5rem;min-width:0;flex:1",
        ],
        content,
      ),
      span(
        attrs=@html.Attrs::build().aria_hidden("true"),
        style=["font-size:1.25rem;line-height:1", muted],
        "›",
      ),
    ],
  )
}

///|
fn title_text(title : String, labels : Array[@core.Label]) -> Html {
  span(style=["display:flex;align-items:center;gap:0.5rem;min-width:0"], [
    span(
      style=[
        "font-size:1rem;font-weight:500;overflow:hidden;text-overflow:ellipsis;white-space:nowrap",
      ],
      title,
    ),
    labels_view(labels),
  ])
}

///|
fn chore_row(
  chore : @core.Chore,
  labels : Array[@core.Label],
  today : @schedule.Date,
  state : RowState,
  completing : Bool,
  store : Store,
) -> Html {
  card(state, id=chore_row_id(chore.id), [
    edit_area(chore.id, state, store, [
      title_text(chore.title, labels),
      div(
        style=[
          "display:flex;flex-wrap:wrap;align-items:center;column-gap:0.5rem;row-gap:0.25rem;font-size:0.875rem",
        ],
        [
          span(
            style=[
              "padding:0.0625rem 0.5rem;border-radius:0.375rem;background:var(--ui-input);font-weight:500;color:var(--ui-foreground)",
            ],
            with_numbers(interval_text(chore.repeat)),
          ),
          span(
            style=[muted],
            with_numbers(
              match chore.repeat {
                Once(..) => "due \{short_date(chore.next_due)}"
                AfterDone(_) | Monthly(_) =>
                  last_done_text(chore.last_done, today)
              },
            ),
          ),
        ],
      ),
    ]),
    done_button(chore, completing, store),
  ])
}

///|
fn done_button(chore : @core.Chore, completing : Bool, store : Store) -> Html {
  @ui.button(
    variant=Outline,
    disabled=completing,
    on_click=() => store.complete(chore.id),
    attrs=@html.Attrs::build().aria_label("Done: \{chore.title}"),
    style=["flex-shrink:0;margin-right:0.25rem"],
    "✓ Done",
  )
}

///|
fn later_row(
  chore : @core.Chore,
  labels : Array[@core.Label],
  today : @schedule.Date,
  state : RowState,
  completing : Bool,
  store : Store,
) -> Html {
  card(state, id=chore_row_id(chore.id), [
    edit_area(chore.id, state, store, [
      date_line(chore.title, labels, chore.next_due),
    ]),
    if chore.can_complete(today) {
      done_button(chore, completing, store)
    } else {
      @html.nothing
    },
  ])
}

///|
fn date_line(
  title : String,
  labels : Array[@core.Label],
  date : @schedule.Date,
) -> Html {
  div(
    style=[
      "display:flex;align-items:baseline;justify-content:space-between;gap:0.75rem",
    ],
    [title_text(title, labels), date_text(date)],
  )
}

///|
fn dated_row(
  chore_id : Int32,
  title : String,
  labels : Array[@core.Label],
  date : @schedule.Date,
  state : RowState,
  store : Store,
) -> Html {
  card(state, [
    edit_area(chore_id, state, store, [date_line(title, labels, date)]),
  ])
}

///|
fn date_text(date : @schedule.Date) -> Html {
  span(
    style=["font-size:0.9375rem;flex-shrink:0", number_style],
    short_date(date),
  )
}

///|
fn recent_view(
  recent : Array[@core.RecentDone],
  model : Model,
  today : @schedule.Date,
  store : Store,
) -> Html {
  tab_panel(
    Done,
    Some(recent_caption(today)),
    ul(
      style=[list_style()],
      keyed(
        @core.recent_monthly_first(recent, model.chores),
        done => "completion-\{done.completion_id}",
        done => {
          match model.chores.iter().find_first(c => c.id == done.chore_id) {
            Some(chore) =>
              dated_row(
                chore.id,
                done.title,
                chore.labels_in(model.labels),
                done.done_on,
                row_state(model, chore.id),
                store,
              )
            None =>
              li(style=[card_style()], [
                div(
                  style=[
                    "flex:1;min-width:0;display:flex;align-items:baseline;justify-content:space-between;gap:0.75rem;padding:0.625rem 0.75rem",
                  ],
                  [title_text(done.title, []), date_text(done.done_on)],
                ),
                if done.once {
                  @ui.menu(
                    id="completion-menu-\{done.completion_id}",
                    label="Actions: \{done.title}",
                    trigger_style=["font-size:1.25rem"],
                    "⋮",
                    [
                      @ui.menu_item(
                        on_select=() => {
                          store.ask_confirm(ConfirmUndoDone(done.completion_id))
                        },
                        "Undo",
                      ),
                    ],
                  )
                } else {
                  @html.nothing
                },
              ])
          }
        },
      ),
    ),
  )
}
