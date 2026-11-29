///|
let panel_width = "24rem"

///|
let ios_safari_dispatches_taps_with_it = "cursor:pointer"

///|
fn field_view(id : String, label : String, input : Html) -> Html {
  @ui.field([@ui.field_label(for_=id, label), input])
}

///|
fn backdrop_view(panel_open : Bool, store : Store) -> Html {
  if !panel_open {
    return @html.nothing
  }
  div(
    id="editor-backdrop",
    style=[
      "position:fixed;inset:0;z-index:10;background:rgb(0 0 0 / 0.4)", ios_safari_dispatches_taps_with_it,
    ],
    on_click=() => store.update(Model::close_panel),
    "",
  )
}

///|
fn panel_view(
  panel : Panel?,
  labels : Array[@core.Label],
  store : Store,
) -> Html {
  @ui.sheet(
    id=EDITOR_ID,
    closedby="closerequest",
    on_close=() => store.update(Model::close_panel),
    attrs=@html.Attrs::build().aria_labelledby("panel-title"),
    style=[
      "position:fixed;z-index:20;width:min(\{panel_width},100vw);max-width:100vw;box-shadow:-8px 0 24px rgb(0 0 0 / 0.4)",
    ],
    match panel {
      None => []
      Some(ChoreEditor(editor)) => editor_content(editor, labels, store)
      Some(Transfer(transfer)) => transfer_content(transfer, store)
      Some(Labels(form)) => labels_content(form, labels, store)
    },
  )
}

///|
fn number_field(
  id : String,
  label : String,
  min~ : Int32,
  max~ : Int32,
  value : String,
  on_input : (String) -> Unit,
) -> Html {
  field_view(
    id,
    label,
    @ui.input(
      id~,
      input_type=Number,
      inputmode="numeric",
      min~,
      max~,
      value~,
      on_input~,
    ),
  )
}
