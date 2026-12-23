///|
pub fn sheet(
  id~ : String,
  closedby~ : String,
  on_close? : () -> Unit,
  attrs? : @html.Attrs,
  style~ : Array[String] = [],
  children : Array[@html.Html],
) -> @html.Html {
  @html.dialog(
    class="ui-sheet",
    id~,
    closedby~,
    on_close?,
    attrs=attrs_or_new(attrs),
    style~,
    [
      ..children,
      @html.form(
        class="ui-sheet-close",
        method_="dialog",
        button(
          variant=Ghost,
          size=IconSm,
          type_="submit",
          attrs=@html.Attrs::build().aria_label("Close").formnovalidate(true),
          @html.span(attrs=@html.Attrs::build().aria_hidden("true"), "✕"),
        ),
      ),
    ],
  )
}

///|
fn remember_press_on_backdrop(id : String, event : @dom.Event) -> Unit {
  if dialog_by_id(id) is Some(dialog) {
    dialog.set_attribute(
      "data-pressed-on-backdrop",
      event.is_on_backdrop_of(dialog).to_string(),
    )
  }
}

///|
fn close_on_backdrop_click(id : String, event : @dom.Event) -> Unit {
  if dialog_by_id(id) is Some(dialog) &&
    event.is_on_backdrop_of(dialog) &&
    dialog.attribute("data-pressed-on-backdrop") == Some("true") {
    dialog.close_dialog()
  }
}

///|
fn closed_by_backdrop(id : String, attrs : @html.Attrs) -> @html.Attrs {
  attrs
  .on_pointerdown(event => remember_press_on_backdrop(id, event))
  .on_click_event(event => close_on_backdrop_click(id, event))
}

///|
pub fn[C : @html.IsChildren] alert_dialog(
  id~ : String,
  attrs? : @html.Attrs,
  style~ : Array[String] = [],
  children : C,
) -> @html.Html {
  @html.dialog(
    class="ui-dialog",
    id~,
    closedby="closerequest",
    attrs=closed_by_backdrop(id, attrs_or_new(attrs).role("alertdialog")),
    style~,
    children,
  )
}

///|
pub fn dialog_header(children : Array[@html.Html]) -> @html.Html {
  @html.div(class="ui-dialog-header", children)
}

///|
pub fn dialog_title(
  id~ : String,
  attrs? : @html.Attrs,
  style~ : Array[String] = [],
  text : String,
) -> @html.Html {
  @html.h2(class="ui-dialog-title", id~, attrs?, style~, text)
}

///|
pub fn dialog_description(id? : String, text : String) -> @html.Html {
  @html.p(class="ui-dialog-description", id?, text)
}

///|
pub fn dialog_footer(children : Array[@html.Html]) -> @html.Html {
  @html.div(class="ui-dialog-footer", children)
}

///|
pub fn dialog_cancel(text : String) -> @html.Html {
  button(
    variant=Outline,
    type_="submit",
    attrs=@html.Attrs::build().formnovalidate(true).autofocus(true),
    text,
  )
}

///|
fn dialog_by_id(id : String) -> @dom.Node? {
  @dom.element_by_id(id)
}

///|
pub fn show_dialog(id : String, modal~ : Bool) -> Unit {
  if dialog_by_id(id) is Some(dialog) {
    dialog.show_dialog(modal)
  }
}

///|
pub fn close_dialog(id : String) -> Unit {
  if dialog_by_id(id) is Some(dialog) {
    dialog.close_dialog()
  }
}

///|
pub fn sync_dialog(id : String, open~ : Bool, modal~ : Bool) -> Unit {
  match (dialog_by_id(id), open) {
    (Some(dialog), true) if !dialog.is_open() => dialog.show_dialog(modal)
    (Some(dialog), false) if dialog.is_open() => dialog.close_dialog()
    _ => ()
  }
}
