///|
pub const MAX_IMPORT_CHORES : Int32 = 200

///|
pub const MAX_IMPORT_LABELS : Int32 = 100

///|
pub(all) struct ChoreDefinition {
  title : String
  description : String
  repeat : Repeat
  next_due : Date?
  labels : Array[LabelName]
}

///|
pub impl ToJson for ChoreDefinition with fn to_json(self) {
  chore_json(
    title=self.title,
    description=self.description,
    repeat=self.repeat,
    next_due=self.next_due,
    labels=Json(self.labels),
  )
}

///|
pub impl @json.FromJson for ChoreDefinition with fn from_json(json, path) {
  guard json is { "title": String(title), "labels": labels, .. } else {
    raise @json.JsonDecodeError((path, "invalid chore definition"))
  }
  {
    title,
    description: read_description(json, path),
    repeat: read_repeat(json, path),
    next_due: read_next_due(json, path),
    labels: @json.from_json(labels, path=path.add_key("labels")),
  }
}

///|
pub extend ChoreDefinition with ToJson::{to_json}

///|
pub extend ChoreDefinition with @json.FromJson::{from_json}

///|
fn ChoreDefinition::validate(
  self : ChoreDefinition,
  label_names : Array[String],
) -> ChoreDefinition raise ValidationError {
  let title = validate_title(self.title)
  let description = validate_description(self.description)
  validate_repeat(self.repeat)
  let labels = validate_labels(self.labels.map(name => name.trim().to_owned()))
  labels.each(name => {
    guard label_names.contains(name) else {
      raise ValidationError("Unknown label: \{name}")
    }
  })
  { ..self, title, description, labels, }
}

///|
#derive(ToJson)
pub(all) struct Definitions {
  labels : Array[LabelInput]
  chores : Array[ChoreDefinition]
}

///|
pub extend Definitions with ToJson::{to_json}

///|
pub fn export_definitions(
  labels : Array[Label],
  chores : Array[Chore],
) -> Definitions {
  {
    labels: labels.map(label => { name: label.name, color: label.color, }),
    chores: chores.map(chore => {
      title: chore.title,
      description: chore.description,
      repeat: chore.repeat,
      next_due: Some(chore.next_due),
      labels: chore.labels_in(labels).map(label => label.name),
    }),
  }
}

///|
pub fn export_text(labels : Array[Label], chores : Array[Chore]) -> String {
  export_definitions(labels, chores).to_json().stringify(indent=2)
}

///|
pub fn parse_definitions(text : String) -> Definitions raise ValidationError {
  let json = @json.parse(text) catch {
    _ => raise ValidationError("Invalid JSON.")
  }
  guard json is { "labels": Array(labels), "chores": Array(chores), .. } else {
    raise ValidationError(
      "Definitions must be a JSON object with labels and chores arrays.",
    )
  }
  {
    labels: labels.mapi((i, item) => {
      let input : LabelInput = @json.from_json(item) catch {
        _ =>
          raise ValidationError(
            "Label #\{i + 1}: name and a color (\{color_names()}) are required.",
          )
      }
      input
    }),
    chores: chores.mapi((i, item) => {
      let definition : ChoreDefinition = @json.from_json(item) catch {
        _ =>
          raise ValidationError(
            "Chore #\{i + 1}: title, interval_days, monthly or once, and labels are required.",
          )
      }
      definition
    }),
  }
}

///|
fn color_names() -> String {
  label_colors.map(color => color.name()).join(", ")
}

///|
pub(all) struct ImportPlan {
  label_updates : Array[Label]
  label_creates : Array[LabelInput]
  chores : Array[ChoreDefinition]
}

///|
pub fn ImportPlan::new(
  existing : Array[Label],
  definitions : Definitions,
) -> ImportPlan raise ValidationError {
  guard definitions.chores.length() <= MAX_IMPORT_CHORES else {
    raise ValidationError(
      "At most \{MAX_IMPORT_CHORES} chores can be imported at once.",
    )
  }
  guard definitions.labels.length() <= MAX_IMPORT_LABELS else {
    raise ValidationError(
      "At most \{MAX_IMPORT_LABELS} labels can be imported at once.",
    )
  }
  let labels = definitions.labels.mapi((i, input) => {
    input.validate([]) catch {
      ValidationError(message) =>
        raise ValidationError("Label #\{i + 1}: \{message}")
    }
  })
  labels.eachi((i, input) => {
    if labels[:i].iter().any(other => other.name == input.name) {
      raise ValidationError("Duplicate label: \{input.name}")
    }
  })
  let label_names = [
    ..existing.map(label => label.name),
    ..labels.map(label => label.name),
  ]
  let chores = definitions.chores.mapi((i, definition) => {
    definition.validate(label_names) catch {
      ValidationError(message) =>
        raise ValidationError("Chore #\{i + 1}: \{message}")
    }
  })
  chores.eachi((i, definition) => {
    if chores[:i].iter().any(other => other.title == definition.title) {
      raise ValidationError("Duplicate title: \{definition.title}")
    }
  })
  let label_updates = []
  let label_creates = []
  labels.each(input => {
    match existing.iter().find_first(label => label.name == input.name) {
      Some(label) => label_updates.push({ ..label, color: input.color, })
      None => label_creates.push(input)
    }
  })
  { label_updates, label_creates, chores, }
}

///|
pub(all) struct ChoreChanges {
  updates : Array[Chore]
  creates : Array[(ChoreInput, Date)]
}

///|
pub fn ImportPlan::chore_changes(
  self : ImportPlan,
  existing : Array[Chore],
  labels : Array[Label],
  today : Date,
) -> ChoreChanges raise ValidationError {
  let updates = []
  let creates = []
  self.chores.each(definition => {
    let input : ChoreInput = {
      title: definition.title,
      description: definition.description,
      repeat: definition.repeat,
      next_due: definition.next_due,
      labels: definition.labels.map(name => {
        match labels.iter().find_first(label => label.name == name) {
          Some(label) => label.id
          None => raise ValidationError("Unknown label: \{name}")
        }
      }),
    }
    match existing.iter().find_first(chore => chore.title == input.title) {
      Some(chore) => updates.push(chore.edit(input))
      None => creates.push((input, input.first_due(today)))
    }
  })
  { updates, creates, }
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) struct ImportResult {
  created : Int32
  updated : Int32
}

///|
pub extend ImportResult with Eq::{equal, not_equal}

///|
pub extend ImportResult with ToJson::{to_json}

///|
pub extend ImportResult with @json.FromJson::{from_json}

///|
#derive(Eq)
pub(all) struct ImportPreview {
  added_labels : Array[String]
  updated_labels : Array[String]
  added_chores : Array[String]
  updated_chores : Array[String]
}

///|
pub extend ImportPreview with Eq::{equal, not_equal}

///|
pub fn ImportPreview::is_empty(self : ImportPreview) -> Bool {
  self.added_labels.is_empty() &&
  self.updated_labels.is_empty() &&
  self.added_chores.is_empty() &&
  self.updated_chores.is_empty()
}

///|
pub fn ImportPlan::preview(
  self : ImportPlan,
  labels : Array[Label],
  chores : Array[Chore],
) -> ImportPreview {
  let updated_labels = self.label_updates
    .filter(update => !labels.contains(update))
    .map(label => label.name)
  let added_chores = []
  let updated_chores = []
  self.chores.each(definition => {
    match chores.iter().find_first(chore => chore.title == definition.title) {
      None => added_chores.push(definition.title)
      Some(chore) =>
        if definition.changes(chore, labels) {
          updated_chores.push(chore.title)
        }
    }
  })
  {
    added_labels: self.label_creates.map(input => input.name),
    updated_labels,
    added_chores,
    updated_chores,
  }
}

///|
fn ChoreDefinition::changes(
  self : ChoreDefinition,
  chore : Chore,
  labels : Array[Label],
) -> Bool {
  let label_ids = self.labels.filter_map(name => {
    labels.iter().find_first(label => label.name == name).map(label => label.id)
  })
  guard label_ids.length() == self.labels.length() else { return true }
  let edited = chore.edit({
    title: self.title,
    description: self.description,
    repeat: self.repeat,
    next_due: self.next_due,
    labels: label_ids,
  })
  let sorted = (chore : Chore) => {
    ..chore,
    labels: chore.labels.copy()..sort(),
  }
  sorted(edited) != sorted(chore)
}
