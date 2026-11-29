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
pub const MAX_INTERVAL_MONTHS : Int32 = 120

///|
pub fn Repeat::approx_days(self : Repeat) -> Int32 {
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
pub fn Repeat::align(self : Repeat, date : Date) -> Date {
  match self {
    AfterDone(_) | Once(..) => date
    Monthly({ day, .. }) => date.add_months(0, day~)
  }
}

///|
fn Repeat::json_field(self : Repeat) -> (String, Json) {
  match self {
    AfterDone(days) => ("interval_days", Json(days))
    Monthly(monthly) => ("monthly", monthly.to_json())
    Once(lead_days~) => ("once", { "lead_days": Json(lead_days) })
  }
}

///|
fn Repeat::read_json(
  json : Json,
  path : @json.JsonPath,
) -> Repeat raise @json.JsonDecodeError {
  match json {
    { "monthly": Object(_) as monthly, .. } =>
      Monthly(@json.from_json(monthly, path=path.add_key("monthly")))
    { "once": { "lead_days": Number(lead_days, ..), .. }, .. } =>
      Once(lead_days=lead_days.to_int())
    { "interval_days": Number(days, ..), .. } => AfterDone(days.to_int())
    _ =>
      raise @json.JsonDecodeError(
        (path, "interval_days, monthly or once is required"),
      )
  }
}

///|
fn Repeat::validate(self : Repeat) -> Unit raise ValidationError {
  match self {
    AfterDone(days) => validate_interval(days)
    Monthly({ months, day, lead_days, }) => {
      guard months is (1..<=MAX_INTERVAL_MONTHS) else {
        raise ValidationError(
          "Months must be between 1 and \{MAX_INTERVAL_MONTHS}.",
        )
      }
      guard day is (1..<=31) else {
        raise ValidationError("Day must be between 1 and 31.")
      }
      let max_lead_days = months * 28 - 1
      guard lead_days >= 0 && lead_days <= max_lead_days else {
        raise ValidationError(
          "Lead days must be between 0 and \{max_lead_days}.",
        )
      }
    }
    Once(lead_days~) => {
      guard lead_days is (0..<=MAX_INTERVAL_DAYS) else {
        raise ValidationError(
          "Lead days must be between 0 and \{MAX_INTERVAL_DAYS}.",
        )
      }
    }
  }
}
