///|
fn Model::new() -> Model {
  {
    load: Loading,
    today: None,
    labels: [],
    chores: [],
    recent: [],
    panel: None,
    panel_open: false,
    label_filter: None,
    tab: Soon,
    undo: None,
    completing: [],
    confirm: None,
    search: None,
    notice: "",
  }
}

///|
fn Model::loaded(self : Model, list : @core.ChoreList) -> Model {
  {
    ..self,
    load: Ready,
    today: Some(list.today),
    labels: list.labels,
    chores: list.chores,
    recent: list.recent,
  }.keep_valid_filter()
}

///|
fn Model::start_completing(self : Model, id : Int32) -> Model? {
  if self.completing.contains(id) {
    None
  } else {
    Some({ ..self, notice: "", completing: [..self.completing, id], })
  }
}

///|
fn Model::completed(
  self : Model,
  id : Int32,
  completed : @core.Completed,
) -> Model {
  let chore = completed.chore
  let once = chore.repeat.is_once()
  let model = if once { self.archived(id) } else { self }
  {
    ..model,
    completing: self.completing.filter(c => c != id),
    chores: if once {
      model.chores
    } else {
      upsert(self.chores, chore)
    },
    undo: Some({ completion_id: completed.completion_id, title: chore.title, }),
    recent: match chore.last_done {
      Some(done_on) =>
        [
          {
            completion_id: completed.completion_id,
            chore_id: chore.id,
            title: chore.title,
            done_on,
            once,
          },
          ..self.recent,
        ]
      None => self.recent
    },
  }
}

///|
fn Model::completion_failed(self : Model, id : Int32) -> Model {
  {
    ..self,
    completing: self.completing.filter(c => c != id),
    notice: "Failed to mark as done.",
  }
}

///|
fn Model::start_undo(self : Model, completion_id : Int32) -> Model {
  {
    ..self,
    notice: "",
    undo: self.undo.filter(undo => undo.completion_id != completion_id),
    recent: self.recent.filter(r => r.completion_id != completion_id),
  }
}

///|
fn Model::close_panel(self : Model) -> Model {
  { ..self, panel_open: false, }
}

///|
fn Model::undone(self : Model, chore : @core.Chore) -> Model {
  { ..self, chores: upsert(self.chores, chore), }
}

///|
fn Model::dismiss_undo(self : Model, completion_id : Int32) -> Model {
  match self.undo {
    Some(undo) if undo.completion_id == completion_id => { ..self, undo: None, }
    _ => self
  }
}

///|
fn Model::open_new(self : Model) -> Model {
  let editor : Editor = {
    id: None,
    title: "",
    description: "",
    repeat: AfterDone,
    interval: "7",
    months: "1",
    day: "",
    lead_days: "7",
    next_due: self.today.map(d => d.to_string()).unwrap_or(""),
    labels: self.label_filter.map(id => [id]).unwrap_or([]),
    error: "",
  }
  { ..self, panel: Some(ChoreEditor(editor)), panel_open: true, }
}

///|
fn Model::open_chore(self : Model, id : Int32) -> Model {
  guard self.chores.iter().find_first(c => c.id == id) is Some(chore) else {
    return self
  }
  let editor : Editor = {
    id: Some(id),
    title: chore.title,
    description: chore.description,
    repeat: match chore.repeat {
      AfterDone(_) => AfterDone
      Monthly(_) => Monthly
      Once(..) => Once
    },
    interval: match chore.repeat {
      AfterDone(_) | Monthly(_) => chore.repeat.approx_days().to_string()
      Once(..) => "7"
    },
    months: match chore.repeat {
      Monthly({ months, .. }) => months.to_string()
      AfterDone(_) | Once(..) => "1"
    },
    day: match chore.repeat {
      Monthly({ day, .. }) => day.to_string()
      AfterDone(_) | Once(..) => chore.next_due.ymd().2.to_string()
    },
    lead_days: match chore.repeat {
      Monthly({ lead_days, .. }) | Once(lead_days~) => lead_days.to_string()
      AfterDone(_) => "7"
    },
    next_due: chore.next_due.to_string(),
    labels: chore.labels,
    error: "",
  }
  { ..self, panel: Some(ChoreEditor(editor)), panel_open: true, }
}

///|
fn Editor::toggle_label(self : Editor, id : Int32) -> Editor {
  {
    ..self,
    labels: if self.labels.contains(id) {
      self.labels.filter(l => l != id)
    } else {
      [..self.labels, id]
    },
  }
}

///|
fn Model::submit_chore(self : Model) -> (Model, (Int32?, @core.ChoreInput)?) {
  guard self.editor() is Some(editor) else { return (self, None) }
  try editor.input(self.labels, self.chores) catch {
    ValidationError(error) => (self.edit(editor => { ..editor, error, }), None)
  } noraise {
    input =>
      (self.edit(editor => { ..editor, error: "", }), Some((editor.id, input)))
  }
}

///|
fn Model::saved(self : Model, id : Int32?, chore : @core.Chore) -> Model {
  { ..self, chores: upsert(self.chores, chore), notice: "", }
  .keep_valid_filter()
  .close_editor_of(id)
}

///|
fn Model::archived(self : Model, id : Int32) -> Model {
  { ..self, chores: self.chores.filter(c => c.id != id), }
  .keep_valid_filter()
  .close_editor_of(Some(id))
}

///|
fn Model::new_label(self : Model) -> Model {
  self.edit_label(_ => new_label_form(self.labels))
}

///|
fn Model::open_labels(self : Model) -> Model {
  {
    ..self,
    panel: Some(Labels(new_label_form(self.labels))),
    panel_open: true,
  }
}

///|
fn Model::select_label(self : Model, id : Int32) -> Model {
  match self.labels.iter().find_first(l => l.id == id) {
    Some(label) =>
      self.edit_label(_ => {
        id: Some(id),
        name: label.name,
        color: label.color,
        error: "",
      })
    None => self
  }
}

///|
fn Model::submit_label(self : Model) -> (Model, (Int32?, @core.LabelInput)?) {
  guard self.panel is Some(Labels(form)) else { return (self, None) }
  let input : @core.LabelInput = { name: form.name, color: form.color, }
  try input.validate(self.labels, editing_id?=form.id) catch {
    ValidationError(error) =>
      (self.edit_label(form => { ..form, error, }), None)
  } noraise {
    input =>
      (self.edit_label(form => { ..form, error: "", }), Some((form.id, input)))
  }
}

///|
fn Model::label_saved(self : Model, id : Int32?, label : @core.Label) -> Model {
  let labels = @core.upsert_label(self.labels, label)
  { ..self, labels, }.edit_label_of(id, _ => new_label_form(labels))
}

///|
fn Model::label_deleted(self : Model, id : Int32) -> Model {
  let labels = self.labels.filter(l => l.id != id)
  {
    ..self,
    labels,
    chores: self.chores.map(chore => {
      ..chore,
      labels: chore.labels.filter(l => l != id),
    }),
  }
  .edit_label_of(Some(id), _ => new_label_form(labels))
  .keep_valid_filter()
}

///|
fn Model::open_transfer(self : Model) -> Model {
  {
    ..self,
    panel: Some(
      Transfer({ text: @core.export_text(self.labels, self.chores), error: "", }),
    ),
    panel_open: true,
  }
}

///|
fn Model::submit_import(self : Model) -> (Model, Confirm?) {
  guard self.panel is Some(Transfer(transfer)) && self.today is Some(_) else {
    return (self, None)
  }
  try
    @core.ImportPlan::new(self.labels, @core.parse_definitions(transfer.text))
  catch {
    ValidationError(error) =>
      (self.edit_transfer(transfer => { ..transfer, error, }), None)
  } noraise {
    plan =>
      (
        self.edit_transfer(transfer => { ..transfer, error: "", }),
        Some(
          ConfirmImport(transfer.text, plan.preview(self.labels, self.chores)),
        ),
      )
  }
}

///|
fn Model::open_search(self : Model) -> Model {
  match (self.load, self.today) {
    (Ready, Some(_)) => { ..self, search: Some({ query: "", active: 0, }), }
    _ => self
  }
}

///|
fn Model::close_search(self : Model) -> Model {
  { ..self, search: None, }
}

///|
fn Model::input_search(self : Model, query : String) -> Model {
  match self.search {
    Some(_) => { ..self, search: Some({ query, active: 0, }), }
    None => self
  }
}

///|
fn Model::move_search(self : Model, delta : Int32) -> Model {
  let count = self.search_results().length()
  match self.search {
    Some(search) if count > 0 =>
      {
        ..self,
        search: Some({
          ..search,
          active: (search.active + delta + count) % count,
        }),
      }
    _ => self
  }
}

///|
fn Model::select_search(self : Model, index : Int32) -> (Model, Int32?) {
  guard self.search_results().get(index) is Some(chore) &&
    self.today is Some(today) else {
    return (self, None)
  }
  let label_filter = match self.label_filter {
    Some(id) if !chore.has_label(id) => None
    filter => filter
  }
  let tab : Tab = match chore.urgency(today) {
    Soon => Soon
    Later => Later
  }
  (
    { ..self, search: None, label_filter, tab, }.open_chore(chore.id),
    Some(chore.id),
  )
}
