///|
test "metadata tags feed the tag index and deduplicate" {
  let store = NoteStore::new()
  store.upsert_note(
    make_note("a", "A", "---\ntags: [#work, project]\n---\n#work"),
  )
  assert_eq(join_strings(store.list_tags(), ","), "project,work")
  assert_eq(note_ids_text(store.get_notes_by_tag("#WORK")), "a")
}

///|
test "forward alias resolution, backlinks and invalidation" {
  let store = NoteStore::new()
  store.upsert_note(make_note("a", "A", "[[Old|See]] [[B]]"))
  store.upsert_note(make_note("b", "B", "---\naliases:\n  - Old\n---"))
  assert_eq(join_strings(store.get_outgoing_links("a"), ","), "b")
  assert_eq(note_ids_text(store.get_backlinks("b")), "a")
  assert_true(store.get_unresolved_links().is_empty())
  store.upsert_note(make_note("b", "B", ""))
  assert_eq(join_strings(store.get_unresolved_links(), ","), "Old")
}

///|
test "titles then ids then first alias owner" {
  let store = NoteStore::new()
  store.upsert_note(make_note("a", "A", "---\naliases: [B, c, shared]\n---"))
  store.upsert_note(make_note("c", "B", "---\naliases: [shared]\n---"))
  store.upsert_note(make_note("B", "D", "[[B]] [[c]] [[shared]]"))
  assert_eq(store.resolve_target("B"), Some("c"))
  assert_eq(store.resolve_target("c"), Some("c"))
  assert_eq(store.resolve_target("shared"), Some("a"))
  assert_eq(join_strings(store.get_outgoing_links("B"), ","), "c,a")
}
