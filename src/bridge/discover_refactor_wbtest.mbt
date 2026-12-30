///|
test "related_notes_json recommends unlinked notes in the sample vault" {
  let req = "{\"notes\":" +
    get_sample_notes_json() +
    ",\"active_id\":\"guide\",\"limit\":5}"
  let resp = as_object(parse_json(related_notes_json(req)))
  assert_true(as_bool(field(resp, "ok")))
  let related = as_array(field(resp, "related"))
  // In the sample vault, `tags` (标签系统) is NOT directly linked by `guide`,
  // yet shares neighbors (`双链笔记`, `局部图谱`, `Markdown 语法`)!
  assert_true(related.length() >= 1)
  assert_eq(as_string(field(as_object(related[0]), "id")), "tags")
}

///|
test "shortest_path_json finds 2-hop path from guide to tags" {
  let req = "{\"notes\":" +
    get_sample_notes_json() +
    ",\"from_id\":\"guide\",\"to_id\":\"tags\"}"
  let resp = as_object(parse_json(shortest_path_json(req)))
  assert_true(as_bool(field(resp, "ok")))
  let path = as_object(field(resp, "path"))
  assert_true(as_bool(field(path, "found")))
  assert_eq(as_int(field(path, "hops")), 2)
  assert_eq(as_array(field(path, "nodes")).length(), 3)
}

///|
test "rename_note_links_json rewrites vault references while preserving code blocks" {
  let req =
    #|{"notes":[{"id":"a","title":"A","content":"Link [[Old]] and `[[Old]]`\n```\n[[Old]]\n```\n[[Old|Display]]","folder":"Docs"},{"id":"b","title":"B","content":"No match here"}],"old_title":"Old","new_title":"Fresh"}
  let resp = as_object(parse_json(rename_note_links_json(req)))
  assert_true(as_bool(field(resp, "ok")))
  assert_eq(as_int(field(resp, "updated_count")), 1)
  assert_eq(as_int(field(resp, "total_replacements")), 2)
  let updated_ids = as_array(field(resp, "updated_ids"))
  assert_eq(as_string(updated_ids[0]), "a")
  let notes = as_array(field(resp, "notes"))
  let content_a = as_string(field(as_object(notes[0]), "content"))
  assert_true(content_a.contains("Link [[Fresh]]"))
  assert_true(content_a.contains("`[[Old]]`"))
  assert_true(content_a.contains("```\n[[Old]]\n```"))
  assert_true(content_a.contains("[[Fresh|Display]]"))
}

///|
test "discover and refactor bridge APIs return failure envelopes on invalid input" {
  let bad_rel = as_object(parse_json(related_notes_json("{}")))
  assert_false(as_bool(field(bad_rel, "ok")))
  let bad_path = as_object(parse_json(shortest_path_json("{\"notes\":[]}")))
  assert_false(as_bool(field(bad_path, "ok")))
  let bad_rename = as_object(
    parse_json(rename_note_links_json("{\"notes\":[],\"old_title\":\"A\"}")),
  )
  assert_false(as_bool(field(bad_rename, "ok")))
}
