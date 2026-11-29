///|
test "completions of archived chores are hidden only while filtering by a label" {
  fn done(completion_id : Int32, chore_id : Int32) -> @core.RecentDone {
    {
      completion_id,
      chore_id,
      title: "chore \{chore_id}",
      done_on: test_date("2026-09-24"),
      once: false,
    }
  }

  let model = { ..test_model(), recent: [done(1, 2), done(2, 99)], }
  let today = test_date("2026-09-24")
  assert_eq(filtered(model, today).1.map(done => done.chore_id), [2, 99])
  assert_eq(
    filtered({ ..model, label_filter: Some(2), }, today).1.map(done => {
      done.chore_id
    }),
    [2],
  )
}
