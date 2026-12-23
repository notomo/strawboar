///|
pub fn search_option_id(id : String, index : Int32) -> String {
  "\{id}-option-\{index}"
}

///|
pub fn search_icon() -> @html.Html {
  @html.span(
    class="ui-search-icon",
    attrs=@html.Attrs::build().aria_hidden("true"),
    "",
  )
}

///|
fn listbox_id(id : String) -> String {
  "\{id}-listbox"
}

///|
fn search_keydown(
  event : @dom.Event,
  count~ : Int32,
  active~ : Int32,
  on_move~ : (Int32) -> Unit,
  on_select~ : (Int32) -> Unit,
) -> Unit {
  match (event.key(), event.is_composing()) {
    (_, true) => ()
    ("ArrowDown", false) => {
      event.prevent_default()
      on_move(1)
    }
    ("ArrowUp", false) => {
      event.prevent_default()
      on_move(-1)
    }
    ("Enter", false) => {
      event.prevent_default()
      if active < count {
        on_select(active)
      }
    }
    _ => ()
  }
}

///|
fn remember_press_on_backdrop(id : String, event : @dom.Event) -> Unit {
  if dialog_by_id(id) is Some(dialog) {
    dialog.set_attribute(
      "data-pressed-on-backdrop",
      event.target().same(dialog).to_string(),
    )
  }
}

///|
fn close_on_backdrop_click(id : String, event : @dom.Event) -> Unit {
  if dialog_by_id(id) is Some(dialog) &&
    event.target().same(dialog) &&
    dialog.attribute("data-pressed-on-backdrop") == Some("true") {
    dialog.close_dialog()
  }
}

///|
pub fn search_dialog(
  id~ : String,
  label~ : String,
  placeholder~ : String,
  query~ : String,
  options~ : Array[(String, @html.Html)],
  active~ : Int32,
  empty~ : String,
  on_input~ : (String) -> Unit,
  on_move~ : (Int32) -> Unit,
  on_select~ : (Int32) -> Unit,
  on_close~ : () -> Unit,
) -> @html.Html {
  let count = options.length()
  let input_attrs = @html.Attrs::build()
    .role("combobox")
    .aria_label(label)
    .aria_autocomplete("list")
    .aria_controls(listbox_id(id))
    .aria_expanded((count > 0).to_string())
    .autocomplete("off")
    .autofocus(true)
    .on_keydown(event => {
      search_keydown(event, count~, active~, on_move~, on_select~)
    })
  @html.dialog(
    class="ui-search",
    id~,
    closedby="closerequest",
    on_close~,
    attrs=@html.Attrs::build()
      .aria_label(label)
      .on_pointerdown(event => remember_press_on_backdrop(id, event))
      .on_click_event(event => close_on_backdrop_click(id, event)),
    [
      @html.input(
        class="ui-search-input",
        value=query,
        placeholder~,
        on_input~,
        attrs=if active < count {
          input_attrs.aria_activedescendant(search_option_id(id, active))
        } else {
          input_attrs
        },
      ),
      @html.div(
        class="ui-search-listbox",
        id=listbox_id(id),
        hidden=count == 0,
        attrs=@html.Attrs::build().role("listbox").aria_label(label),
        Map::from_array(
          options.mapi((i, option) => {
            let (key, content) = option
            (
              key,
              @html.div(
                class="ui-search-option",
                id=search_option_id(id, i),
                on_click=() => on_select(i),
                attrs=@html.Attrs::build()
                  .role("option")
                  .aria_selected((i == active).to_string()),
                content,
              ),
            )
          }),
        ),
      ),
      if count == 0 && query.trim() != "" {
        @html.p(class="ui-search-empty", empty)
      } else {
        @html.nothing
      },
    ],
  )
}

///|
pub fn scroll_into_view(id : String, block~ : String) -> Unit {
  if @dom.element_by_id(id) is Some(node) {
    node.scroll_into_view(block)
  }
}

///|
pub fn on_shortcut(key : String, f : () -> Unit) -> Unit {
  @dom.on_document_keydown(event => {
    let typing = event.target().is_editable()
    if event.key() == key &&
      !event.has_modifier() &&
      !typing &&
      !@dom.has_modal_dialog() {
      event.prevent_default()
      f()
    }
  })
}
