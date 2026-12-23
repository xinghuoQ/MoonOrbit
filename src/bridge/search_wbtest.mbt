///|
test "standalone and workspace render expose identical headings and stats" {
  let input = "# 月轨\n\nMoonBit"
  let single = as_object(parse_json(render_markdown_json(input)))
  let request =
    #|{"active_id":"a","notes":[{"id":"a","title":"A","content":"# 月轨\n\nMoonBit"}]}
  let response = as_object(parse_json(compute_workspace_json(request)))
  let active = as_object(field(response, "active_render"))
  for render in [single, active] {
    let heading = as_object(as_array(field(render, "headings"))[0])
    assert_eq(as_int(field(heading, "level")), 1)
    assert_eq(as_string(field(heading, "id")), "月轨")
    assert_eq(as_string(field(heading, "text")), "月轨")
    let stats = as_object(field(render, "stats"))
    assert_eq(as_int(field(stats, "words")), 3)
    assert_eq(as_int(field(stats, "chars")), 10)
    assert_eq(as_int(field(stats, "heading_count")), 1)
    assert_eq(as_int(field(stats, "reading_minutes")), 1)
    assert_true(as_array(field(render, "tags")).is_empty())
    assert_true(as_array(field(render, "links")).is_empty())
    assert_true(as_string(field(render, "html")).contains("id=\"月轨\""))
  }
}

///|
test "results rank independently of legacy matches and intersect with tag filter" {
  let request =
    #|{"notes":[{"id":"z","title":"Z","content":"Moon #work"},{"id":"a","title":"MOON","content":"---\ntags: [work]\n---"},{"id":"b","title":"Moon","content":"#other"}],"query":"mOon","tag":"#WORK"}
  let response = as_object(parse_json(query_notes_json(request)))
  assert_eq(string_array_text(as_array(field(response, "matches"))), "z,a")
  let results = as_array(field(response, "results"))
  assert_eq(item_ids_text(results), "a,z")
  let first = as_object(results[0])
  assert_eq(as_string(field(first, "match_in")), "title")
  assert_eq(as_string(field(first, "title")), "MOON")
  assert_eq(as_string(field(first, "folder")), "")
  assert_true(as_int(field(first, "score")) > 0)
  let part = as_object(as_array(field(first, "title_segments"))[0])
  assert_eq(as_string(field(part, "text")), "MOON")
  assert_true(as_bool(field(part, "matched")))
  assert_eq(as_array(field(first, "snippets")).length(), 1)
  assert_eq(as_array(field(first, "excerpt_segments")).length(), 1)
  assert_eq(find_tag_count(as_array(field(response, "tag_counts")), "other"), 1)
}

///|
test "empty result arrays preserve query metadata" {
  let response = as_object(
    parse_json(query_notes_json(query_request("absent", "work"))),
  )
  assert_true(as_array(field(response, "results")).is_empty())
  assert_true(as_array(field(response, "matches")).is_empty())
  assert_eq(as_array(field(response, "tags")).length(), 3)
  assert_true(as_bool(field(response, "ok")))
  assert_true(is_null(field(response, "error")))
}

///|
test "HTML-like search text round trips as literal data" {
  let request =
    #|{"notes":[{"id":"x","title":"<img>","content":"前 <IMG> 后"}],"query":"img"}
  let response = as_object(parse_json(query_notes_json(request)))
  let result = as_object(as_array(field(response, "results"))[0])
  let parts = as_array(field(result, "excerpt_segments"))
  assert_eq(as_string(field(as_object(parts[0]), "text")), "前 <")
  assert_eq(as_string(field(as_object(parts[1]), "text")), "IMG")
  assert_eq(as_string(field(as_object(parts[2]), "text")), "> 后")
}
