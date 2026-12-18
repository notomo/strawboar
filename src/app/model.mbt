///|
#derive(Eq)
enum Load {
  Loading
  Ready
  Failed
}

///|
#derive(Eq)
enum RepeatKind {
  AfterDone
  Monthly
  Once
}

///|
#derive(Eq)
struct Editor {
  id : Int32?
  title : String
  description : String
  repeat : RepeatKind
  interval : String
  months : String
  day : String
  lead_days : String
  next_due : String
  labels : Array[@core.LabelId]
  error : String
}

///|
#derive(Eq)
struct Transfer {
  text : String
  error : String
}

///|
#derive(Eq)
struct LabelForm {
  id : Int32?
  name : String
  color : @core.LabelColor
  error : String
}

///|
#derive(Eq)
enum Panel {
  ChoreEditor(Editor)
  Transfer(Transfer)
  Labels(LabelForm)
}

///|
#derive(Eq)
enum Tab {
  Soon
  Later
  Done
}

///|
#derive(Eq)
enum Confirm {
  ConfirmArchive
  ConfirmUndo
  ConfirmUndoDone(Int32)
  ConfirmDeleteLabel
  ConfirmLogout
  ConfirmImport(String, @core.ImportPreview)
}

///|
#derive(Eq)
struct Undo {
  completion_id : Int32
  title : String
}

///|
#derive(Eq)
struct Search {
  query : String
  active : Int32
}

///|
#derive(Eq)
struct Model {
  load : Load
  today : @schedule.Date?
  labels : Array[@core.Label]
  chores : Array[@core.Chore]
  recent : Array[@core.RecentDone]
  panel : Panel?
  panel_open : Bool
  label_filter : Int32?
  tab : Tab
  undo : Undo?
  completing : Array[Int32]
  confirm : Confirm?
  search : Search?
  notice : String
}

///|
fn upsert(
  chores : Array[@core.Chore],
  chore : @core.Chore,
) -> Array[@core.Chore] {
  if chores.iter().any(c => c.id == chore.id) {
    chores.map(c => if c.id == chore.id { chore } else { c })
  } else {
    [..chores, chore]
  }
}

///|
fn Editor::input(
  self : Editor,
  labels : Array[@core.Label],
  chores : Array[@core.Chore],
) -> @core.ChoreInput raise @core.ValidationError {
  let next_due = match (self.id, self.repeat) {
    (Some(_), AfterDone | Monthly) => None
    (None, _) | (_, Once) =>
      Some(
        @schedule.Date::parse(self.next_due) catch {
          _ => raise ValidationError("Next due must be a date.")
        },
      )
  }
  let number = fn(
    input : String,
    message : String,
  ) raise @core.ValidationError {
    guard @core.parse_days(input) is Some(n) else {
      raise @core.ValidationError(message)
    }
    n
  }
  let repeat : @schedule.Repeat = match self.repeat {
    AfterDone =>
      AfterDone(number(self.interval, "Interval must be a number of days."))
    Monthly =>
      Monthly({
        months: number(self.months, "Months must be a number."),
        day: match next_due {
          Some(date) => date.ymd().2
          None => number(self.day, "Day must be a number.")
        },
        lead_days: number(self.lead_days, "Lead days must be a number."),
      })
    Once =>
      Once(lead_days=number(self.lead_days, "Lead days must be a number."))
  }
  let input : @core.ChoreInput = {
    title: self.title,
    description: self.description,
    repeat,
    next_due,
    labels: self.labels,
  }
  input.validate(labels, chores~, editing_id?=self.id)
}

///|
fn new_label_form(labels : Array[@core.Label]) -> LabelForm {
  let color = @core.label_colors
    .iter()
    .find_first(color => !labels.iter().any(label => label.color == color))
    .unwrap_or(@core.label_colors[0])
  { id: None, name: "", color, error: "", }
}

///|
fn Model::editor(self : Model) -> Editor? {
  match self.panel {
    Some(ChoreEditor(editor)) => Some(editor)
    _ => None
  }
}

///|
fn Model::edit(self : Model, f : (Editor) -> Editor) -> Model {
  match self.panel {
    Some(ChoreEditor(editor)) =>
      { ..self, panel: Some(ChoreEditor(f(editor))), }
    _ => self
  }
}

///|
fn Model::close_editor_of(self : Model, id : Int32?) -> Model {
  match (self.panel_open, self.editor()) {
    (true, Some(editor)) if editor.id == id => { ..self, panel_open: false, }
    _ => self
  }
}

///|
fn Model::editor_error(self : Model, id : Int32?, error : String) -> Model {
  match (self.panel_open, self.editor()) {
    (true, Some(editor)) if editor.id == id =>
      self.edit(editor => { ..editor, error, })
    _ => { ..self, notice: error, }
  }
}

///|
fn Model::edit_transfer(self : Model, f : (Transfer) -> Transfer) -> Model {
  match self.panel {
    Some(Transfer(transfer)) => { ..self, panel: Some(Transfer(f(transfer))), }
    _ => self
  }
}

///|
fn Model::edit_label(self : Model, f : (LabelForm) -> LabelForm) -> Model {
  match self.panel {
    Some(Labels(form)) => { ..self, panel: Some(Labels(f(form))), }
    _ => self
  }
}

///|
fn Model::edit_label_of(
  self : Model,
  id : Int32?,
  f : (LabelForm) -> LabelForm,
) -> Model {
  self.edit_label(form => if form.id == id { f(form) } else { form })
}

///|
fn Model::label_error(self : Model, id : Int32?, error : String) -> Model {
  match (self.panel_open, self.panel) {
    (true, Some(Labels(form))) if form.id == id =>
      self.edit_label(form => { ..form, error, })
    _ => { ..self, notice: error, }
  }
}

///|
fn Model::keep_valid_filter(self : Model) -> Model {
  match self.label_filter {
    Some(id) if !self.labels.iter().any(l => l.id == id) =>
      { ..self, label_filter: None, }
    _ => self
  }
}

///|
fn Model::latest_done(self : Model) -> @core.RecentDone? {
  match self.editor() {
    Some({ id: Some(id), .. }) =>
      self.recent.iter().find_first(done => done.chore_id == id)
    _ => None
  }
}

///|
fn Model::selected_id(self : Model) -> Int32? {
  match (self.panel_open, self.editor()) {
    (true, Some({ id, .. })) => id
    _ => None
  }
}

///|
fn Model::search_results(self : Model) -> Array[@core.Chore] {
  match (self.search, self.today) {
    (Some(search), Some(today)) =>
      @core.Dashboard::new(self.chores, today).search(search.query)
    _ => []
  }
}
