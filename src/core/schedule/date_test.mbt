///|
test "parse and format" {
  inspect(@schedule.Date::parse("2026-09-24"), content="2026-09-24")
  inspect(@schedule.Date::parse("2024-02-29"), content="2024-02-29")
  inspect(@schedule.Date::parse("0999-01-01"), content="0999-01-01")
}

///|
test "parse rejects invalid dates" {
  let invalid = [
    "", "2026-9-24", "2026/09/24", "2026-13-01", "2026-00-01", "2026-02-29", "2026-09-31",
    "2026-09-2x", "+026-09-24", "2026-09-24T00:00",
  ]
  for input in invalid {
    let parsed = try @schedule.Date::parse(input) catch {
      _ => None
    } noraise {
      date => Some(date)
    }
    assert_true(parsed is None, msg="\{input} should be invalid")
  }
}

///|
test "add_days and days_until across month and year boundaries" {
  let date = @schedule.Date::parse("2026-12-30")
  inspect(date.add_days(3), content="2027-01-02")
  inspect(date.add_days(-365), content="2025-12-30")
  inspect(@schedule.Date::parse("2024-02-28").add_days(1), content="2024-02-29")
  assert_eq(date.days_until(@schedule.Date::parse("2027-01-02")), 3)
  assert_eq(date.days_until(@schedule.Date::parse("2026-12-01")), -29)
}

///|
test "from_unix_seconds uses the given offset" {
  let utc_2026_09_23_15_00 = 1790175600.0
  let seconds = utc_2026_09_23_15_00
  inspect(
    @schedule.Date::from_unix_seconds(seconds, offset_minutes=540),
    content="2026-09-24",
  )
  inspect(
    @schedule.Date::from_unix_seconds(seconds - 1, offset_minutes=540),
    content="2026-09-23",
  )
  inspect(
    @schedule.Date::from_unix_seconds(seconds, offset_minutes=0),
    content="2026-09-23",
  )
}

///|
test "weekday" {
  inspect(@schedule.Date::parse("2026-09-24").weekday().label(), content="Thu")
  inspect(@schedule.Date::parse("1970-01-01").weekday().label(), content="Thu")
  inspect(@schedule.Date::parse("1969-12-28").weekday().label(), content="Sun")
}

///|
test "json" {
  let date = @schedule.Date::parse("2026-09-24")
  inspect(date.to_json().stringify(), content="\"2026-09-24\"")
  let decoded : @schedule.Date = @json.from_json(Json("2026-09-24"))
  assert_true(decoded == date)
}

///|
test "add_months returns the day of the month months after" {
  let d = (s : String) => {
    @schedule.Date::parse(s) catch {
      _ => abort("invalid date: \{s}")
    }
  }
  inspect(d("2026-10-28").add_months(1, day=28), content="2026-11-28")
  inspect(d("2026-11-30").add_months(2, day=31), content="2027-01-31")
  inspect(d("2026-03-15").add_months(-3, day=1), content="2025-12-01")
}

///|
test "add_months returns the last day of a month without the day" {
  let d = (s : String) => {
    @schedule.Date::parse(s) catch {
      _ => abort("invalid date: \{s}")
    }
  }
  inspect(d("2027-01-31").add_months(1, day=31), content="2027-02-28")
  inspect(d("2028-01-31").add_months(1, day=31), content="2028-02-29")
  inspect(d("2026-04-15").add_months(0, day=31), content="2026-04-30")
}
