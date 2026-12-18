///|
#derive(Eq)
pub(all) struct Chore {
  id : Int32
  title : String
  description : String
  repeat : Repeat
  next_due : Date
  last_done : Date?
  labels : Array[LabelId]
}

///|
pub extend Chore with Eq::{equal, not_equal}

///|
#derive(Eq)
pub(all) enum Urgency {
  Soon
  Later
}

///|
pub extend Urgency with Eq::{equal, not_equal}

///|
pub fn Chore::days_left(self : Chore, today : Date) -> Int32 {
  today.days_until(self.next_due)
}

///|
pub fn Chore::urgency(self : Chore, today : Date) -> Urgency {
  match self.repeat.is_soon(self.days_left(today)) {
    true => Soon
    false => Later
  }
}

///|
pub fn Chore::can_complete(self : Chore, today : Date) -> Bool {
  match (self.urgency(today), self.repeat) {
    (Soon, _) => true
    (Later, Monthly(_)) => false
    (Later, AfterDone(_) | Once(..)) => true
  }
}

///|
fn Chore::compare_due(self : Chore, other : Chore) -> Int32 {
  match self.next_due.compare(other.next_due) {
    0 => self.title.compare(other.title)
    order => order
  }
}

///|
fn Chore::compare_progress(self : Chore, other : Chore, today : Date) -> Int32 {
  if self.repeat.is_once() && other.repeat.is_once() {
    return self.compare_due(other)
  }
  let (self_days, other_days) = (
    self.repeat.approx_days(),
    other.repeat.approx_days(),
  )
  let a = (self_days - self.days_left(today)) * other_days
  let b = (other_days - other.days_left(today)) * self_days
  match b.compare(a) {
    0 => self.title.compare(other.title)
    order => order
  }
}

///|
pub fn Chore::complete(self : Chore, today : Date) -> Chore {
  {
    ..self,
    last_done: Some(today),
    next_due: self.repeat.next_due_after_done(self.next_due, today),
  }
}

///|
pub fn Chore::edit(self : Chore, input : ChoreInput) -> Chore {
  {
    ..self,
    title: input.title,
    description: input.description,
    repeat: input.repeat,
    labels: input.labels,
    next_due: match (input.repeat, self.last_done) {
      (AfterDone(days), Some(last_done)) => last_done.add_days(days)
      (AfterDone(_), None) => self.next_due
      (Monthly({ months, day, .. }), _) => {
        let next_due = input.repeat.align(self.next_due)
        match self.repeat {
          AfterDone(_) if next_due < self.next_due =>
            next_due.add_months(months, day~)
          _ => next_due
        }
      }
      (Once(..), _) => input.next_due.unwrap_or(self.next_due)
    },
  }
}

///|
pub fn Chore::has_label(self : Chore, id : Int32) -> Bool {
  self.labels.contains(id)
}

///|
pub fn Chore::labels_in(self : Chore, labels : Array[Label]) -> Array[Label] {
  labels.filter(label => self.has_label(label.id))
}

///|
pub(all) struct Dashboard {
  soon : Array[Chore]
  later : Array[Chore]
}

///|
fn Chore::compare_kind(self : Chore, other : Chore) -> Int32 {
  let rank = (chore : Chore) => {
    match chore.repeat {
      Once(..) => 0
      Monthly(_) => 1
      AfterDone(_) => 2
    }
  }
  rank(self).compare(rank(other))
}

///|
pub fn Dashboard::new(chores : Array[Chore], today : Date) -> Dashboard {
  let then_by = (a : Chore, b : Chore, compare : (Chore, Chore) -> Int32) => {
    match a.compare_kind(b) {
      0 => compare(a, b)
      order => order
    }
  }
  let by_progress = (a : Chore, b : Chore) => {
    then_by(a, b, (a, b) => a.compare_progress(b, today))
  }
  let pick = (urgency : Urgency) => {
    chores.filter(chore => chore.urgency(today) == urgency)
  }
  let soon = pick(Soon)
  soon.sort_by(by_progress)
  let later = pick(Later)
  later.sort_by((a, b) => then_by(a, b, (a, b) => a.compare_due(b)))
  { soon, later, }
}

///|
pub impl ToJson for Chore with fn to_json(self) {
  let (repeat_key, repeat_value) = repeat_json_field(self.repeat)
  let json : Map[String, Json] = {
    "id": Json(self.id),
    "title": Json(self.title),
    "description": Json(self.description),
  }
  json[repeat_key] = repeat_value
  json["next_due"] = self.next_due.to_json()
  json["last_done"] = match self.last_done {
    Some(date) => date.to_json()
    None => Json::null()
  }
  json["labels"] = Json(self.labels)
  Json::object(json)
}

///|
pub impl @json.FromJson for Chore with fn from_json(json, path) {
  guard json
    is {
      "id": Number(id, ..),
      "title": String(title),
      "next_due": next_due,
      "last_done": last_done,
      "labels": labels,
      ..
    } else {
    raise @json.JsonDecodeError((path, "invalid chore"))
  }
  {
    id: id.to_int(),
    title,
    description: read_description(json, path),
    repeat: read_repeat(json, path),
    next_due: @json.from_json(next_due, path=path.add_key("next_due")),
    last_done: match last_done {
      Null => None
      date => Some(@json.from_json(date, path=path.add_key("last_done")))
    },
    labels: @json.from_json(labels, path=path.add_key("labels")),
  }
}

///|
pub extend Chore with ToJson::{to_json}

///|
pub extend Chore with @json.FromJson::{from_json}

///|
pub fn Dashboard::search(self : Dashboard, query : String) -> Array[Chore] {
  let query = query.trim().to_lower()
  if query.is_empty() {
    return []
  }
  [..self.soon, ..self.later].filter(chore => {
    chore.title.to_lower().contains(query)
  })
}
