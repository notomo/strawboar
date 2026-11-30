///|
fn decode(row : String) -> String {
  try decode_chore(@json.parse(row)) catch {
    InternalError(message) => "error: \{message}"
    error => "error: \{error}"
  } noraise {
    chore => chore.to_json().stringify()
  }
}

///|
test "decode_chore" {
  inspect(
    decode(
      (
        #|{"id":1,"title":"Bath","description":"","interval_days":7,"monthly_months":null,"monthly_day":null,"monthly_lead_days":null,"next_due":"2026-10-01","last_done":null,"labels":"[2,1]"}
      ),
    ),
    content=(
      #|{"id":1,"title":"Bath","description":"","interval_days":7,"next_due":"2026-10-01","last_done":null,"labels":[2,1]}
    ),
  )
}

///|
test "decode_chore reads a monthly chore from the monthly_* columns, with an approximate interval_days" {
  inspect(
    decode(
      (
        #|{"id":2,"title":"Rent","description":"Transfer.","interval_days":30,"monthly_months":1,"monthly_day":27,"monthly_lead_days":21,"next_due":"2026-10-27","last_done":"2026-09-27","labels":"[]"}
      ),
    ),
    content=(
      #|{"id":2,"title":"Rent","description":"Transfer.","monthly":{"months":1,"day":27,"lead_days":21},"next_due":"2026-10-27","last_done":"2026-09-27","labels":[]}
    ),
  )
}

///|
test "decode_chore reads a chore due once from once_lead_days" {
  inspect(
    decode(
      (
        #|{"id":3,"title":"Passport","description":"","interval_days":1,"monthly_months":null,"monthly_day":null,"monthly_lead_days":null,"once_lead_days":14,"next_due":"2026-12-01","last_done":null,"labels":"[]"}
      ),
    ),
    content=(
      #|{"id":3,"title":"Passport","description":"","once":{"lead_days":14},"next_due":"2026-12-01","last_done":null,"labels":[]}
    ),
  )
}

///|
test "decode_recent_done" {
  let once = (row : String) => {
    try decode_recent_done(@json.parse(row)) catch {
      _ => "error"
    } noraise {
      done => done.once.to_string()
    }
  }
  inspect(
    once(
      (
        #|{"completion_id":1,"chore_id":2,"title":"Bath","done_on":"2026-10-01","once_lead_days":null}
      ),
    ),
    content="false",
  )
  inspect(
    once(
      (
        #|{"completion_id":1,"chore_id":2,"title":"Passport","done_on":"2026-10-01","once_lead_days":0}
      ),
    ),
    content="true",
  )
  inspect(once("[]"), content="error")
}

///|
test "decode_chore errors" {
  inspect(
    decode(
      (
        #|{"id":1,"title":"Bath","interval_days":7,"next_due":"2026-10-01","last_done":null}
      ),
    ),
    content="error: invalid chore row: labels",
  )
  inspect(
    decode(
      (
        #|{"id":1,"title":"Bath","interval_days":7,"next_due":"2026-10-01","last_done":null,"labels":"[1,"}
      ),
    ),
    content=(
      #|error: invalid chore labels: Unexpected end of file
    ),
  )
}

///|
test "repeat_params" {
  let show = (repeat : @schedule.Repeat) => {
    repeat_params(repeat).map(param => {
      match param {
        Text(value) => value
        Integer(value) => value.to_string()
        Null => "null"
      }
    })
  }
  assert_eq(show(AfterDone(7)), ["7", "null", "null", "null", "null"])
  let monthly : @schedule.Repeat = Monthly({
    months: 2,
    day: 27,
    lead_days: 21,
  })
  assert_eq(show(monthly), [
    monthly.approx_days().to_string(),
    "2",
    "27",
    "21",
    "null",
  ])
  assert_eq(show(Once(lead_days=14)), ["1", "null", "null", "null", "14"])
}
