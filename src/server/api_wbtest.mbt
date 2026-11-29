///|
fn parse_id_text(segment : String) -> String {
  try parse_id(segment) catch {
    NotFound => "not found"
    _ => "other error"
  } noraise {
    id => id.to_string()
  }
}

///|
test "parse_id" {
  let parse = parse_id_text
  inspect(parse("1"), content="1")
  inspect(parse("042"), content="42")
  inspect(parse("999999999"), content="999999999")
  inspect(parse(""), content="not found")
  inspect(parse("-1"), content="not found")
  inspect(parse("1a"), content="not found")
}

///|
test "ids beyond 9 digits are not found, as they could overflow Int32" {
  inspect(parse_id_text("1000000000"), content="not found")
}

///|
test "a full-width digit is not an id" {
  inspect(parse_id_text("\u{FF11}"), content="not found")
}
