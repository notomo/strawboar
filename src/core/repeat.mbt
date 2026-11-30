///|
using @schedule {type Date, type Repeat}

///|
pub const MAX_INTERVAL_MONTHS : Int32 = 120

///|
fn repeat_json_field(repeat : Repeat) -> (String, Json) {
  match repeat {
    AfterDone(days) => ("interval_days", Json(days))
    Monthly(monthly) => ("monthly", monthly.to_json())
    Once(lead_days~) => ("once", { "lead_days": Json(lead_days) })
  }
}

///|
fn read_repeat(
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
fn validate_repeat(repeat : Repeat) -> Unit raise ValidationError {
  match repeat {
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
