///|
fn date(s : String) -> @schedule.Date {
  @schedule.Date::parse(s) catch {
    _ => abort("invalid date: \{s}")
  }
}

///|
fn chore(
  id~ : Int32 = 1,
  title~ : String = "chore",
  interval_days~ : Int32 = 10,
  repeat? : @schedule.Repeat,
  next_due~ : String = "2026-09-24",
  last_done? : String,
  description~ : String = "",
  labels~ : Array[Int32] = [],
) -> @core.Chore {
  {
    id,
    title,
    description,
    repeat: repeat.unwrap_or(AfterDone(interval_days)),
    next_due: date(next_due),
    last_done: last_done.map(date),
    labels,
  }
}

///|
fn urgency_label(chore : @core.Chore, today : String) -> String {
  match chore.urgency(date(today)) {
    Soon => "soon"
    Later => "later"
  }
}

///|
test "a chore is soon in the last 20% of its interval" {
  let c = chore(interval_days=10, next_due="2026-09-24")
  inspect(urgency_label(c, "2026-09-24"), content="soon")
  inspect(urgency_label(c, "2026-09-22"), content="soon")
  inspect(urgency_label(c, "2026-09-21"), content="later")
}

///|
test "an overdue chore is soon" {
  let c = chore(interval_days=10, next_due="2026-09-24")
  inspect(urgency_label(c, "2026-09-30"), content="soon")
}

///|
test "a daily chore is soon only on its due day" {
  let daily = chore(interval_days=1, next_due="2026-09-25")
  inspect(urgency_label(daily, "2026-09-24"), content="later")
  inspect(urgency_label(daily, "2026-09-25"), content="soon")
}

///|
test "complete" {
  let c = chore(interval_days=7, next_due="2026-09-20").complete(
    date("2026-09-24"),
  )
  inspect(c.next_due, content="2026-10-01")
  assert_eq(c.last_done.map(d => d.to_string()), Some("2026-09-24"))
}

///|
test "a chore can be done ahead of time, except a monthly one, which would skip a month" {
  let today = date("2026-09-24")
  assert_true(
    chore(interval_days=7, next_due="2026-10-20").can_complete(today),
    msg="an interval chore starts its interval again from today",
  )
  assert_true(
    chore(repeat=Once(lead_days=3), next_due="2026-10-20").can_complete(today),
    msg="a chore due once is just over",
  )
  let monthly : @schedule.Repeat = Monthly({ months: 1, day: 20, lead_days: 7, })
  assert_false(chore(repeat=monthly, next_due="2026-10-20").can_complete(today))
  assert_true(chore(repeat=monthly, next_due="2026-09-30").can_complete(today))
}

///|
fn edit_input(interval_days : Int32) -> @core.ChoreInput {
  edit_repeat(AfterDone(interval_days))
}

///|
fn edit_repeat(repeat : @schedule.Repeat) -> @core.ChoreInput {
  { title: "edited", description: "", repeat, next_due: None, labels: [1], }
}

///|
test "edit recalculates the due date from the last completion, so that a new interval applies right away" {
  let c = chore(interval_days=7, next_due="2026-09-27", last_done="2026-09-20").edit(
    edit_input(30),
  )
  inspect(c.next_due, content="2026-10-20")
  assert_true(c.repeat == AfterDone(30))
  inspect(c.title, content="edited")
  assert_eq(c.labels, [1])
  let c = chore(description="old").edit({ ..edit_input(7), description: "new", })
  inspect(c.description, content="new")
}

///|
test "edit keeps the due date of a chore never done" {
  let c = chore(interval_days=7, next_due="2026-09-27").edit(edit_input(30))
  inspect(c.next_due, content="2026-09-27")
}

///|
test "chore input json" {
  let input = edit_input(7)
  inspect(
    input.to_json().stringify(),
    content=(
      #|{"title":"edited","interval_days":7,"labels":[1]}
    ),
  )
  let with_description = { ..input, description: "steps\nmore", }
  let decoded : @core.ChoreInput = @json.from_json(with_description.to_json())
  inspect(decoded.description, content="steps\nmore")
  let decoded : @core.ChoreInput = @json.from_json(input.to_json())
  assert_true(decoded.next_due is None)
  let with_due = { ..input, next_due: Some(date("2026-09-24")), }
  let decoded : @core.ChoreInput = @json.from_json(with_due.to_json())
  assert_eq(decoded.next_due.map(d => d.to_string()), Some("2026-09-24"))
  let decoded : @core.ChoreInput = @json.from_json(
    @json.parse(
      (
        #|{"title":"a","interval_days":7,"next_due":null,"labels":[]}
      ),
    ),
  )
  assert_true(decoded.next_due is None)
}

///|
test "dashboard groups and sorts chores" {
  let chores = [
    chore(
      id=1,
      title="weekly overdue 2d",
      interval_days=7,
      next_due="2026-09-22",
    ),
    chore(
      id=2,
      title="monthly overdue 2d",
      interval_days=30,
      next_due="2026-09-22",
    ),
    chore(id=3, title="daily today", interval_days=1, next_due="2026-09-24"),
    chore(id=4, title="soon", interval_days=10, next_due="2026-09-25"),
    chore(id=5, title="later b", interval_days=30, next_due="2026-10-10"),
    chore(id=6, title="later a", interval_days=30, next_due="2026-10-01"),
  ]
  let dashboard = @core.Dashboard::new(chores, date("2026-09-24"))
  let titles = (chores : Array[@core.Chore]) => chores.map(c => c.title)
  assert_eq(
    titles(dashboard.soon),
    ["weekly overdue 2d", "monthly overdue 2d", "daily today", "soon"],
    msg="by elapsed fraction: 9/7 > 32/30 > 1/1 > 9/10",
  )
  assert_eq(titles(dashboard.later), ["later a", "later b"])
}

///|
test "search finds chores by a part of the title in the order of the dashboard" {
  let chores = [
    chore(id=1, title="Water plants", interval_days=30, next_due="2026-10-10"),
    chore(id=2, title="Clean bath", interval_days=7, next_due="2026-09-24"),
    chore(
      id=3,
      title="Wash the BATH mat",
      interval_days=7,
      next_due="2026-09-22",
    ),
  ]
  let dashboard = @core.Dashboard::new(chores, date("2026-09-24"))
  let ids = (query : String) => dashboard.search(query).map(c => c.id)
  assert_eq(ids("bath"), [3, 2], msg="soon first, ignoring the case")
  assert_eq(ids(" a"), [3, 2, 1], msg="surrounding spaces are ignored")
  assert_eq(ids("  "), [], msg="nothing is listed before typing")
  assert_eq(ids("garage"), [])
}

///|
test "chore json round trip" {
  let c = chore(last_done="2026-09-14", description="1. Fill\n2. Wash")
  let json = c.to_json()
  inspect(
    json.stringify(),
    content=(
      #|{"id":1,"title":"chore","description":"1. Fill\n2. Wash","interval_days":10,"next_due":"2026-09-24","last_done":"2026-09-14","labels":[]}
    ),
  )
  let decoded : @core.Chore = @json.from_json(json)
  assert_true(decoded == c)
  let never_done = chore()
  let decoded : @core.Chore = @json.from_json(never_done.to_json())
  assert_eq(decoded.description, "")
  assert_true(decoded == never_done)
}

///|
fn label(
  id : Int32,
  name : String,
  color~ : @core.LabelColor = Blue,
) -> @core.Label {
  { id, name, color, }
}

///|
fn validation_message(input : @core.ChoreInput) -> String {
  try
    input.validate([label(1, "bath"), label(2, "weekly")], chores=[
      chore(id=5, title="Wash car"),
    ])
  catch {
    ValidationError(message) => message
  } noraise {
    valid =>
      "ok: \{valid.title} \{valid.labels.map(id => id.to_string()).join(",")}"
  }
}

///|
test "validate" {
  let input : @core.ChoreInput = {
    title: "  Clean the bath  ",
    description: "",
    repeat: AfterDone(7),
    next_due: Some(date("2026-09-24")),
    labels: [],
  }
  inspect(validation_message(input), content="ok: Clean the bath ")
  inspect(
    validation_message({ ..input, title: "   ", }),
    content="Title is required.",
  )
  inspect(
    validation_message({ ..input, title: "a".repeat(101), }),
    content="Title must be at most 100 characters.",
  )
  let valid = input.validate([], chores=[]) catch { _ => abort("invalid") }
  inspect(valid.description, content="")
  let valid = { ..input, description: "  1. Fill\n2. Wash\n\n", }.validate([], chores=[]) catch {
    _ => abort("invalid")
  }
  inspect(
    valid.description,
    content=(
      #|1. Fill
      #|2. Wash
    ),
  )
  inspect(
    validation_message({ ..input, description: "a".repeat(2001), }),
    content="Description must be at most 2000 characters.",
  )
  inspect(
    validation_message({ ..input, repeat: AfterDone(0), }),
    content="Interval must be between 1 and 3650 days.",
  )
  inspect(
    validation_message({ ..input, labels: [2, 1, 2], }),
    content="ok: Clean the bath 2,1",
  )
  inspect(
    validation_message({ ..input, labels: [3], }),
    content="Unknown label.",
  )
  inspect(
    validation_message({ ..input, labels: Array::makei(11, i => i), }),
    content="A chore can have at most 10 labels.",
  )
  let edited = { ..input, title: "Wash car", }.validate(
    [],
    chores=[chore(id=5, title="Wash car")],
    editing_id=5,
  ) catch {
    _ => abort("invalid")
  }
  inspect(edited.title, content="Wash car")
}

///|
test "titles are unique, as the import matches chores by title" {
  let input : @core.ChoreInput = {
    title: " Wash car",
    description: "",
    repeat: AfterDone(7),
    next_due: Some(date("2026-09-24")),
    labels: [],
  }
  inspect(
    validation_message(input),
    content="A chore titled Wash car already exists.",
  )
}

///|
test "labels_in" {
  let labels = [label(1, "bath"), label(2, "kitchen"), label(3, "weekly")]
  let c = chore(labels=[3, 1])
  assert_eq(c.labels_in(labels).map(l => l.name), ["bath", "weekly"])
  assert_true(c.has_label(3))
  assert_false(c.has_label(2))
}

///|
fn label_message(input : @core.LabelInput, editing_id? : Int32) -> String {
  try
    input.validate([label(1, "bath"), label(2, "weekly")], editing_id?)
  catch {
    ValidationError(message) => message
  } noraise {
    valid => "ok: \{valid.name}"
  }
}

///|
test "validate label" {
  let input : @core.LabelInput = { name: " kitchen ", color: Blue, }
  inspect(label_message(input), content="ok: kitchen")
  inspect(label_message({ ..input, name: " ", }), content="Name is required.")
  inspect(
    label_message({ ..input, name: "a".repeat(31), }),
    content="Name must be at most 30 characters.",
  )
  inspect(
    label_message({ ..input, name: "bath", }),
    content="A label named bath already exists.",
  )
}

///|
test "a label can be renamed to its own name" {
  let input : @core.LabelInput = { name: "bath", color: Blue, }
  inspect(label_message(input, editing_id=1), content="ok: bath")
}

///|
test "label json" {
  let l = label(1, "bath", color=Teal)
  inspect(
    l.to_json().stringify(),
    content=(
      #|{"id":1,"name":"bath","color":"teal"}
    ),
  )
  let decoded : @core.Label = @json.from_json(l.to_json())
  assert_true(decoded == l)
  let json = @json.parse(
    (
      #|{"id":1,"name":"bath","color":"black"}
    ),
  )
  let invalid = try {
    let _ : @core.Label = @json.from_json(json)
    false
  } catch {
    _ => true
  }
  assert_true(invalid)
}

///|
test "upsert_label" {
  let labels = [label(1, "bath"), label(2, "weekly")]
  let labels = @core.upsert_label(labels, label(3, "kitchen"))
  assert_eq(labels.map(l => l.name), ["bath", "kitchen", "weekly"])
  let labels = @core.upsert_label(labels, label(1, "zoo"))
  assert_eq(labels.map(l => l.name), ["kitchen", "weekly", "zoo"])
}

///|
test "only the latest completion of a chore can be undone, as undoing restores the schedule before it" {
  let done = (completion_id : Int32, chore_id : Int32) => {
    let r : @core.RecentDone = {
      completion_id,
      chore_id,
      title: "chore",
      done_on: date("2026-09-24"),
      once: false,
    }
    r
  }
  let recent = [done(3, 1), done(2, 2), done(1, 1)]
  assert_eq(recent.map(r => r.can_undo(recent)), [true, true, false])
}

///|
test "completion_retention_start" {
  assert_true(
    @core.COMPLETION_RETENTION_DAYS >= @core.RECENT_DAYS,
    msg="Completions shown in `recent` can be undone, so they must be kept",
  )
  inspect(
    @core.completion_retention_start(date("2026-11-13")),
    content="2026-08-16",
  )
}

///|
test "completions of monthly chores come first, like the dashboard sections" {
  let done = (completion_id : Int32, chore_id : Int32) => {
    let r : @core.RecentDone = {
      completion_id,
      chore_id,
      title: "chore",
      done_on: date("2026-09-24"),
      once: false,
    }
    r
  }
  let chores = [chore(id=1), chore(id=2, repeat=monthly())]
  let recent = [done(4, 1), done(3, 2), done(2, 3), done(1, 2)]
  assert_eq(
    @core.recent_monthly_first(recent, chores).map(r => r.completion_id),
    [3, 1, 4, 2],
  )
}

///|
test "parse_days" {
  assert_eq(@core.parse_days(" 14 "), Some(14))
  assert_eq(@core.parse_days(""), None)
  assert_eq(@core.parse_days("-1"), None)
  assert_eq(@core.parse_days("1.5"), None)
  assert_eq(@core.parse_days("999999"), None)
}

///|
fn monthly(
  months~ : Int32 = 1,
  day~ : Int32 = 28,
  lead_days~ : Int32 = 7,
) -> @schedule.Repeat {
  Monthly({ months, day, lead_days, })
}

///|
test "monthly urgency follows the lead days" {
  let c = chore(repeat=monthly(lead_days=21), next_due="2026-10-28")
  inspect(urgency_label(c, "2026-10-06"), content="later")
  inspect(urgency_label(c, "2026-10-07"), content="soon")
  inspect(urgency_label(c, "2026-10-28"), content="soon")
  let no_lead = chore(repeat=monthly(lead_days=0), next_due="2026-10-28")
  inspect(urgency_label(no_lead, "2026-10-27"), content="later")
}

///|
test "a monthly chore done late moves to the next due date, so that none is skipped" {
  let c = chore(repeat=monthly(day=31), next_due="2026-10-31")
  let late = c.complete(date("2026-11-03"))
  inspect(late.next_due, content="2026-11-30")
  assert_eq(late.last_done.map(d => d.to_string()), Some("2026-11-03"))
}

///|
test "a monthly chore keeps its day after a shorter month" {
  let c = chore(repeat=monthly(day=31), next_due="2026-11-30")
  inspect(c.complete(date("2026-11-30")).next_due, content="2026-12-31")
}

///|
test "a monthly chore done early moves to the next due date" {
  let c = chore(repeat=monthly(months=3, day=1), next_due="2026-12-01")
  inspect(c.complete(date("2026-11-20")).next_due, content="2027-03-01")
}

///|
test "edit moves a monthly chore to its day in the month it is due" {
  let c = chore(
    repeat=monthly(day=28),
    next_due="2026-10-28",
    last_done="2026-09-27",
  )
  let edited = c.edit(edit_repeat(monthly(day=25, lead_days=10)))
  inspect(edited.next_due, content="2026-10-25")
  assert_true(edited.repeat == monthly(day=25, lead_days=10))
}

///|
test "a chore due after it was done can become monthly" {
  let c = chore(interval_days=14, next_due="2026-10-12", last_done="2026-09-28")
  inspect(c.edit(edit_repeat(monthly(day=31))).next_due, content="2026-10-31")
}

///|
test "a monthly chore can become due after it was done again" {
  let c = chore(
    repeat=monthly(day=25, lead_days=10),
    next_due="2026-10-25",
    last_done="2026-09-27",
  )
  inspect(c.edit(edit_input(7)).next_due, content="2026-10-04")
}

///|
test "a chore that becomes monthly is not due earlier, so that it is not soon right after it was done" {
  let c = chore(interval_days=14, next_due="2026-10-12", last_done="2026-09-28")
  inspect(c.edit(edit_repeat(monthly(day=1))).next_due, content="2026-11-01")
  inspect(
    c.edit(edit_repeat(monthly(months=2, day=1))).next_due,
    content="2026-12-01",
  )
}

///|
test "first_due" {
  let input : @core.ChoreInput = {
    title: "Rent",
    description: "",
    repeat: monthly(day=31),
    next_due: Some(date("2026-11-10")),
    labels: [],
  }
  inspect(input.first_due(date("2026-10-11")), content="2026-11-30")
  inspect(
    { ..input, next_due: None, }.first_due(date("2026-10-11")),
    content="2026-10-31",
  )
  inspect(
    { ..input, repeat: AfterDone(7), }.first_due(date("2026-10-11")),
    content="2026-11-10",
  )
}

///|
test "monthly json" {
  let c = chore(repeat=monthly(months=2, day=5, lead_days=3))
  let json = c.to_json()
  inspect(
    json.stringify(),
    content=(
      #|{"id":1,"title":"chore","description":"","monthly":{"months":2,"day":5,"lead_days":3},"next_due":"2026-09-24","last_done":null,"labels":[]}
    ),
  )
  let decoded : @core.Chore = @json.from_json(json)
  assert_true(decoded == c)
}

///|
test "validate monthly" {
  let input : @core.ChoreInput = {
    title: "Rent",
    description: "",
    repeat: monthly(),
    next_due: Some(date("2026-10-28")),
    labels: [],
  }
  inspect(validation_message(input), content="ok: Rent ")
  inspect(
    validation_message({ ..input, repeat: monthly(months=0), }),
    content="Months must be between 1 and 120.",
  )
  inspect(
    validation_message({ ..input, repeat: monthly(day=32), }),
    content="Day must be between 1 and 31.",
  )
  inspect(
    validation_message({ ..input, repeat: monthly(lead_days=28), }),
    content="Lead days must be between 0 and 27.",
  )
  inspect(
    validation_message({ ..input, repeat: monthly(months=2, lead_days=55), }),
    content="ok: Rent ",
  )
}

///|
test "a monthly chore is not soon right after it is done" {
  let input : @core.ChoreInput = {
    title: "Rent",
    description: "",
    repeat: monthly(),
    next_due: Some(date("2027-01-31")),
    labels: [],
  }
  let due_in_the_shortest_month_next = "2027-01-31"
  let valid = Array::makei(32, lead_days => monthly(day=31, lead_days~)).filter(repeat => {
      validation_message({ ..input, repeat, }) == "ok: Rent "
    },
  )
  assert_true(valid.length() > 0)
  let soon = valid.filter(repeat => {
    let done = chore(repeat~, next_due=due_in_the_shortest_month_next).complete(
      date(due_in_the_shortest_month_next),
    )
    urgency_label(done, due_in_the_shortest_month_next) == "soon"
  })
  assert_true(soon.is_empty(), msg="lead days that are always soon are valid")
}

///|
test "dashboard sorts monthly chores by the approximate interval" {
  let chores = [
    chore(id=1, title="weekly", interval_days=7, next_due="2026-10-12"),
    chore(
      id=2,
      title="rent",
      repeat=monthly(lead_days=21),
      next_due="2026-10-13",
    ),
  ]
  let dashboard = @core.Dashboard::new(chores, date("2026-10-11"))
  assert_eq(
    dashboard.soon.map(c => c.title),
    ["rent", "weekly"],
    msg="by elapsed fraction: 28/30 > 6/7",
  )
}

///|
test "dashboard puts monthly chores first in each section" {
  let rent = (id : Int32, title : String, next_due : String) => {
    chore(id~, title~, repeat=monthly(lead_days=3), next_due~)
  }
  let chores = [
    chore(id=1, title="weekly due", interval_days=7, next_due="2026-10-09"),
    rent(2, "rent due", "2026-10-11"),
    chore(id=3, title="weekly soon", interval_days=7, next_due="2026-10-12"),
    rent(4, "rent soon", "2026-10-13"),
    chore(id=5, title="weekly later", interval_days=7, next_due="2026-10-15"),
    rent(6, "rent later", "2026-11-01"),
  ]
  let dashboard = @core.Dashboard::new(chores, date("2026-10-11"))
  let titles = (chores : Array[@core.Chore]) => chores.map(c => c.title)
  assert_eq(titles(dashboard.soon), [
    "rent due", "rent soon", "weekly due", "weekly soon",
  ])
  assert_eq(titles(dashboard.later), ["rent later", "weekly later"])
}

///|
test "a chore due once is soon from its lead days and keeps its due date" {
  let c = chore(repeat=Once(lead_days=3), next_due="2026-10-10")
  inspect(urgency_label(c, "2026-10-06"), content="later")
  inspect(urgency_label(c, "2026-10-07"), content="soon")
  inspect(urgency_label(c, "2026-10-12"), content="soon")
  let done = c.complete(date("2026-10-08"))
  inspect(done.next_due, content="2026-10-10")
  assert_eq(done.last_done.map(d => d.to_string()), Some("2026-10-08"))
  assert_true(done.repeat.is_once())
  assert_false(chore().repeat.is_once())
}

///|
test "edit moves a chore due once to the given due date" {
  let once = edit_repeat(Once(lead_days=3))
  let c = chore(repeat=Once(lead_days=0), next_due="2026-10-10")
  inspect(c.edit(once).next_due, content="2026-10-10")
  let moved = c.edit({ ..once, next_due: Some(date("2026-11-05")), })
  inspect(moved.next_due, content="2026-11-05")
  assert_true(moved.repeat == Once(lead_days=3))
}

///|
test "a recurring chore can become due once, and the other way around" {
  let once = edit_repeat(Once(lead_days=3))
  let c = chore(interval_days=7, next_due="2026-09-27", last_done="2026-09-20")
  inspect(c.edit(once).next_due, content="2026-09-27")
  let c = chore(repeat=Once(lead_days=0), next_due="2026-10-10")
  inspect(c.edit(edit_input(7)).next_due, content="2026-10-10")
}

///|
test "once json" {
  let c = chore(repeat=Once(lead_days=3), next_due="2026-10-10")
  inspect(
    c.to_json().stringify(),
    content=(
      #|{"id":1,"title":"chore","description":"","once":{"lead_days":3},"next_due":"2026-10-10","last_done":null,"labels":[]}
    ),
  )
  let decoded : @core.Chore = @json.from_json(c.to_json())
  assert_true(decoded == c)
}

///|
test "validate once" {
  let error = (lead_days : Int32) => {
    try
      edit_repeat(Once(lead_days~)).validate([label(1, "bath")], chores=[])
    catch {
      ValidationError(message) => message
    } noraise {
      _ => "ok"
    }
  }
  inspect(error(0), content="ok")
  inspect(error(@core.MAX_INTERVAL_DAYS), content="ok")
  inspect(error(-1), content="Lead days must be between 0 and 3650.")
  inspect(error(3651), content="Lead days must be between 0 and 3650.")
}

///|
test "dashboard puts chores due once first, by due date" {
  let once = (id : Int32, title : String, next_due : String) => {
    chore(id~, title~, repeat=Once(lead_days=3), next_due~)
  }
  let chores = [
    chore(id=1, title="weekly due", interval_days=7, next_due="2026-10-09"),
    chore(
      id=2,
      title="rent due",
      repeat=monthly(lead_days=3),
      next_due="2026-10-11",
    ),
    once(3, "once soon", "2026-10-13"),
    once(4, "once overdue", "2026-10-01"),
    once(5, "once later 2", "2026-12-01"),
    once(6, "once later 1", "2026-11-01"),
  ]
  let dashboard = @core.Dashboard::new(chores, date("2026-10-11"))
  let titles = (chores : Array[@core.Chore]) => chores.map(c => c.title)
  assert_eq(titles(dashboard.soon), [
    "once overdue", "once soon", "rent due", "weekly due",
  ])
  assert_eq(titles(dashboard.later), ["once later 1", "once later 2"])
}

///|
test "a chore due once is a day apart" {
  inspect(@schedule.Repeat::Once(lead_days=3).approx_days(), content="1")
}
