///|
fn test_chore(id : Int32, labels~ : Array[Int32] = []) -> @core.Chore {
  {
    id,
    title: "chore \{id}",
    description: "",
    repeat: AfterDone(7),
    next_due: test_date("2026-09-30"),
    last_done: None,
    labels,
  }
}

///|
fn test_model() -> Model {
  Model::new().loaded({
    today: test_date("2026-09-24"),
    labels: [
      { id: 1, name: "bath", color: Red, },
      { id: 2, name: "kitchen", color: Blue, },
    ],
    chores: [test_chore(1, labels=[1]), test_chore(2, labels=[1, 2])],
    recent: [],
  })
}

///|
test "completing a chore is sent once" {
  let model = test_model().start_completing(1).unwrap()
  assert_eq(model.completing, [1])
  assert_true(model.start_completing(1) is None)
}

///|
test "a completed chore can be undone and is recent" {
  let done_on = test_date("2026-09-24")
  let chore = { ..test_chore(1), last_done: Some(done_on), }
  let model = test_model()
    .start_completing(1)
    .unwrap()
    .completed(1, { completion_id: 10, chore, })
  assert_eq(model.completing, [])
  assert_true(model.chores[0] == chore)
  assert_true(model.undo == Some({ completion_id: 10, title: "chore 1", }))
  assert_true(
    model.recent ==
    [
      {
        completion_id: 10,
        chore_id: 1,
        title: "chore 1",
        done_on,
        once: false,
      },
    ],
  )

  let undone = model.start_undo(10)
  assert_true(undone.undo == None)
  assert_true(undone.recent == [], msg="undoing removes it before the response")
}

///|
test "a completed chore due once is removed and can be undone" {
  let done_on = test_date("2026-09-24")
  let once = { ..test_chore(1), repeat: Once(lead_days=3), }
  let model = { ..test_model(), chores: [once, test_chore(2)], }.open_chore(1)
  let chore = { ..once, last_done: Some(done_on), }
  let model = model.completed(1, { completion_id: 10, chore, })
  assert_eq(model.chores.map(c => c.id), [2])
  assert_false(model.panel_open)
  assert_true(model.undo == Some({ completion_id: 10, title: "chore 1", }))
  assert_true(
    model.recent ==
    [{ completion_id: 10, chore_id: 1, title: "chore 1", done_on, once: true, }],
  )
  assert_eq(
    model.start_undo(10).undone(once).chores.map(c => c.id),
    [2, 1],
    msg="undoing brings it back",
  )
}

///|
test "a chore due once sends its due date when edited" {
  let once = { ..test_chore(1), repeat: Once(lead_days=3), }
  let model = { ..test_model(), chores: [once], }.open_chore(1)
  let editor = model.editor().unwrap()
  assert_true(editor.repeat == Once)
  assert_eq((editor.lead_days, editor.next_due), ("3", "2026-09-30"))
  let (_, request) = model
    .edit(editor => { ..editor, next_due: "2026-10-05", lead_days: "0", })
    .submit_chore()
  guard request is Some((Some(1), input)) else { fail("no request") }
  assert_true(input.repeat == Once(lead_days=0))
  assert_eq(input.next_due.map(d => d.to_string()), Some("2026-10-05"))
}

///|
test "a recurring chore sends no due date when edited, as it follows the completions" {
  let (_, request) = test_model().open_chore(1).submit_chore()
  assert_true(request is Some((Some(1), { next_due: None, .. })))
}

///|
test "the toast is kept for a newer completion" {
  let model = { ..test_model(), undo: Some({ completion_id: 11, title: "", }), }
  assert_true(model.dismiss_undo(10).undo is Some(_))
  assert_true(model.dismiss_undo(11).undo is None)
}

///|
test "a new chore is due today with the filtered label" {
  let model = { ..test_model(), label_filter: Some(2), }.open_new()
  assert_true(model.panel_open)
  let editor = model.editor().unwrap()
  assert_eq(editor.id, None)
  assert_eq(editor.next_due, "2026-09-24")
  assert_eq(editor.labels, [2])
}

///|
test "opening a monthly chore fills its fields" {
  let chore = {
    ..test_chore(3),
    repeat: Monthly({ months: 2, day: 15, lead_days: 5, }),
  }
  let model = { ..test_model(), chores: [chore], }.open_chore(3)
  let editor = model.editor().unwrap()
  assert_true(editor.repeat == Monthly)
  assert_eq((editor.months, editor.day, editor.lead_days), ("2", "15", "5"))
}

///|
test "a chore that is not shown is not opened" {
  assert_false(test_model().open_chore(3).panel_open)
}

///|
test "submitting an invalid chore shows the error and sends nothing" {
  let model = test_model().open_new()
  let (model, request) = model.submit_chore()
  assert_true(request is None)
  assert_true(model.editor().unwrap().error != "")

  let (model, request) = model
    .edit(editor => { ..editor, title: "new", })
    .submit_chore()
  assert_true(request is Some((None, { title: "new", .. })))
  assert_eq(model.editor().unwrap().error, "")
}

///|
test "saving closes the panel only if it is still for the chore" {
  let model = test_model().open_chore(1)
  assert_false(model.saved(Some(1), test_chore(1)).panel_open)
  assert_true(model.saved(Some(2), test_chore(2)).panel_open)
  assert_false(model.archived(1).panel_open)
  assert_eq(model.archived(1).chores.map(c => c.id), [2])
}

///|
test "a failed save shows the error in the panel only if it is still for the chore" {
  let model = test_model().open_chore(1)
  let shown = model.editor_error(Some(1), "failed")
  assert_eq((shown.editor().unwrap().error, shown.notice), ("failed", ""))
  let other = model.editor_error(Some(2), "failed")
  assert_eq((other.editor().unwrap().error, other.notice), ("", "failed"))
  let closed = { ..model, panel_open: false, }.editor_error(Some(1), "failed")
  assert_eq((closed.editor().unwrap().error, closed.notice), ("", "failed"))
}

///|
test "a deleted label is removed from the chores and the filter" {
  let model = { ..test_model(), label_filter: Some(1), }
    .open_labels()
    .select_label(1)
    .label_deleted(1)
  assert_eq(model.labels.map(l => l.id), [2])
  assert_eq(model.chores.map(c => c.labels), [[], [2]])
  assert_eq(model.label_filter, None)
  assert_true(
    model.panel is Some(Labels({ id: None, .. })),
    msg="the form goes back to a new label",
  )
}

///|
test "a saved label resets the form only if it was for it" {
  let model = test_model().open_labels().select_label(2)
  let label : @core.Label = { id: 1, name: "bathroom", color: Red, }
  assert_true(
    model.label_saved(Some(1), label).panel is Some(Labels({ id: Some(2), .. })),
  )
  let saved = model.label_saved(Some(2), { id: 2, name: "food", color: Blue, })
  assert_true(saved.panel is Some(Labels({ id: None, .. })))
  assert_eq(saved.labels.map(l => l.name), ["bath", "food"])
}

///|
test "a failed label save shows the error in the panel only if it is still for the label" {
  fn error(model : Model) -> (String, String) {
    match model.panel {
      Some(Labels(form)) => (form.error, model.notice)
      _ => abort("no labels panel")
    }
  }

  let model = test_model().open_labels().select_label(1)
  assert_eq(error(model.label_error(Some(1), "failed")), ("failed", ""))
  assert_eq(error(model.label_error(Some(2), "failed")), ("", "failed"))
  assert_eq(
    error({ ..model, panel_open: false, }.label_error(Some(1), "failed")),
    ("", "failed"),
  )
}

///|
test "invalid definitions are rejected before they are confirmed, so that the user sees why" {
  let model = test_model().open_transfer()
  let (model, confirm) = model
    .edit_transfer(transfer => { ..transfer, text: "not json", })
    .submit_import()
  assert_true(confirm is None)
  assert_true(model.panel is Some(Transfer({ error, .. })) && error != "")
  let (_, confirm) = test_model().open_transfer().submit_import()
  assert_true(
    confirm is Some(ConfirmImport(_, preview)) && preview.is_empty(),
    msg="the exported definitions change nothing",
  )
}

///|
test "closing the panel keeps its form, so that a late close event does not empty the panel" {
  let model = test_model().open_chore(1).close_panel()
  assert_false(model.panel_open)
  assert_eq(model.editor().map(editor => editor.id), Some(Some(1)))
}

///|
test "the search moves around the results and wraps" {
  let model = test_model().open_search().input_search("chore")
  assert_eq(model.search.map(s => s.active), Some(0))
  assert_eq(model.move_search(1).search.map(s => s.active), Some(1))
  assert_eq(
    model.move_search(-1).search.map(s => s.active),
    Some(1),
    msg="up from the first goes to the last",
  )
  assert_eq(
    model.move_search(1).input_search("chore 2").search.map(s => s.active),
    Some(0),
    msg="typing starts again from the first",
  )
}

///|
test "selecting a search result shows the chore in its tab and panel" {
  let soon = { ..test_chore(3), next_due: test_date("2026-09-24"), }
  let model = {
      ..test_model(),
      chores: [..test_model().chores, soon],
      tab: Later,
      label_filter: Some(2),
    }
    .open_search()
    .input_search("chore 3")
  let (selected, id) = model.select_search(0)
  assert_eq(id, Some(3))
  assert_true(selected.search is None)
  assert_true(selected.tab == Soon)
  assert_eq(
    selected.label_filter,
    None,
    msg="a filter that hides the chore is cleared",
  )
  assert_eq(selected.selected_id(), Some(3))
}

///|
test "a search result keeps a filter that shows it" {
  let model = { ..test_model(), label_filter: Some(1), }
    .open_search()
    .input_search("chore 2")
  let (selected, _) = model.select_search(0)
  assert_eq(selected.label_filter, Some(1))
  assert_true(selected.tab == Later)
}

///|
test "the search opens only after loading" {
  assert_true(Model::new().open_search().search is None)
  let (model, id) = test_model().open_search().select_search(0)
  assert_eq(id, None, msg="nothing is listed before typing")
  assert_true(model.search is Some(_))
}
