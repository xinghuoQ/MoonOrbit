///|
fn demo_render() -> Map[String, Json] {
  let response = as_object(
    parse_json(compute_workspace_json(sample_workspace_request(""))),
  )
  as_object(field(response, "active_render"))
}

///|
test "demo metadata supplies guide tags and three outline levels" {
  let render = demo_render()
  assert_true(as_string(field(render, "html")).contains("frontmatter-meta"))
  assert_eq(
    string_array_text(as_array(field(render, "tags"))),
    "指南,moonorbit",
  )
  let headings = as_array(field(render, "headings"))
  for i in 0..<3 {
    assert_eq(as_int(field(as_object(headings[i]), "level")), i + 1)
  }
}

///|
test "demo renders GFM and an expanded tip beside a note" {
  let html = as_string(field(demo_render(), "html"))
  for
    marker in [
      "<table", "task-list-item", "<del>", "callout-note", "<details class=\"callout callout-tip\" open>",
    ] {
    assert_true(html.contains(marker))
  }
}

///|
test "demo footnote links to MoonBit and fenced examples stay literal" {
  let render = demo_render()
  let html = as_string(field(render, "html"))
  assert_true(html.contains("footnote-ref"))
  assert_true(html.contains("看看 <a"))
  assert_true(html.contains("[[假链接]] #假标签"))
  for link in as_array(field(render, "links")) {
    assert_false(as_string(field(as_object(link), "target")) == "假链接")
  }
}

///|
test "demo alias returns to the guide across folders" {
  let request = "{\"notes\":" +
    get_sample_notes_json() +
    ",\"active_id\":\"wikilinks\"}"
  let response = as_object(parse_json(compute_workspace_json(request)))
  let render = as_object(field(response, "active_render"))
  let mut found = false
  for link in as_array(field(render, "links")) {
    let item = as_object(link)
    if as_string(field(item, "target")) == "月轨入门" {
      assert_eq(as_string(field(item, "target_id")), "guide")
      found = true
    }
  }
  assert_true(found)
}

///|
test "demo global graph connects folders and keeps only the roadmap ghost" {
  let request = sample_workspace_request(",\"graph_mode\":\"global\"")
  let response = as_object(parse_json(compute_workspace_json(request)))
  let layout = as_object(field(response, "layout"))
  let nodes = as_array(field(layout, "nodes"))
  assert_eq(nodes.length(), 7)
  assert_true(has_node(nodes, "ghost:路线图规划"))
  let guide = find_node(nodes, "guide")
  let wiki = find_node(nodes, "wikilinks")
  assert_true(
    as_string(field(guide, "folder")) != as_string(field(wiki, "folder")),
  )
  let mut connected = false
  for edge in as_array(field(layout, "edges")) {
    let item = as_object(edge)
    if as_string(field(item, "source")) == "wikilinks" &&
      as_string(field(item, "target")) == "guide" {
      connected = true
    }
  }
  assert_true(connected)
}
