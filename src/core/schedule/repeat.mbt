///|
#derive(Eq, ToJson, FromJson)
pub(all) struct Monthly {
  months : Int32
  day : Int32
  lead_days : Int32
}

///|
pub extend Monthly with Eq::{equal, not_equal}

///|
pub extend Monthly with ToJson::{to_json}

///|
pub extend Monthly with @json.FromJson::{from_json}

///|
#derive(Eq)
pub(all) enum Repeat {
  AfterDone(Int32)
  Monthly(Monthly)
  Once(lead_days~ : Int32)
}

///|
pub extend Repeat with Eq::{equal, not_equal}

///|
#proof_pure
fn Repeat::once_lead_days(self : Repeat) -> Int32 {
  match self {
    Once(lead_days~) => lead_days
    _ => 0
  }
}

///|
pub fn Repeat::approx_days(
  self : Repeat,
) -> Int32 where {
  proof_require: valid_repeat(self),
  proof_ensure: result => 1 <= result,
} {
  match self {
    AfterDone(days) => days
    Monthly({ months, .. }) => months * 30
    Once(..) => 1
  }
}

///|
pub fn Repeat::is_once(self : Repeat) -> Bool {
  self is Once(..)
}

///|
pub fn Repeat::is_soon(
  self : Repeat,
  days_left : Int32,
) -> Bool where {
  proof_require: valid_repeat(self),
  proof_ensure: result => days_left > 0 || result,
} {
  match self {
    AfterDone(days) => days_left * 5 <= days
    Monthly({ lead_days, .. }) | Once(lead_days~) => days_left <= lead_days
  }
}

///|
pub fn Repeat::next_due_after_done(
  self : Repeat,
  due : Date,
  done_on : Date,
) -> Date where {
  proof_require: valid_repeat(self),
  proof_ensure: result => next_due_after_done_ok(self, due, done_on, result),
} {
  match self {
    AfterDone(days) => done_on.add_days(days)
    Monthly({ months, day, .. }) => due.add_months_unproved(months, day)
    Once(..) => due
  }
}

///|
pub fn Repeat::align(self : Repeat, date : Date) -> Date {
  match self {
    AfterDone(_) | Once(..) => date
    Monthly({ day, .. }) => date.add_months(0, day~)
  }
}
