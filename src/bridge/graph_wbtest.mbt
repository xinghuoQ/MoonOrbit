///|
fn graph_request(extra : String) -> String {
  "{\"notes\":[{\"id\":\"a\",\"title\":\"A\",\"folder\":\"Folder\",\"content\":\"[[B]] [[Ghost]]\"},{\"id\":\"b\",\"title\":\"B\",\"content\":\"\"},{\"id\":\"c\",\"title\":\"C\",\"content\":\"\"}],\"active_id\":\"a\"" +
  extra +
  "}"
}

///|
fn graph_response(extra : String) -> Map[String, Json] {
  as_object(parse_json(compute_workspace_json(graph_request(extra))))
}

///|
test "default local response preserves old envelope and position" {
  let response = graph_response("")
  assert_eq(response.length(), 6)
  let layout = as_object(field(response, "layout"))
  assert_eq(as_string(field(layout, "mode")), "local")
  let nodes = as_array(field(layout, "nodes"))
  assert_eq(nodes.length(), 3)
  let center = find_node(nodes, "a")
  assert_eq(as_number(field(center, "x")), 300.0)
  assert_eq(as_number(field(center, "y")), 200.0)
  assert_eq(as_int(field(center, "degree")), 2)
  assert_false(as_bool(field(center, "pinned")))
  assert_eq(as_string(field(center, "folder")), "Folder")
}

///|
test "global default includes orphan and unresolved nodes" {
  let layout = as_object(
    field(graph_response(",\"graph_mode\":\"global\""), "layout"),
  )
  assert_eq(as_string(field(layout, "mode")), "global")
  let nodes = as_array(field(layout, "nodes"))
  assert_eq(nodes.length(), 4)
  assert_true(has_node(nodes, "ghost:Ghost"))
  assert_eq(as_int(field(find_node(nodes, "c"), "degree")), 0)
  assert_eq(as_int(field(find_node(nodes, "b"), "in_degree")), 1)
}

///|
test "global graph filters do not filter workspace links or pin missing nodes" {
  let extra =
    #|,"graph_mode":"global","include_unresolved":false,"include_orphans":false,"pinned_nodes":[{"id":"c","x":1,"y":2},{"id":"missing","x":0,"y":0},{"id":"other"}]
  let response = graph_response(extra)
  let layout = as_object(field(response, "layout"))
  let nodes = as_array(field(layout, "nodes"))
  assert_eq(nodes.length(), 2)
  assert_eq(as_array(field(layout, "edges")).length(), 1)
  assert_eq(as_int(field(find_node(nodes, "a"), "degree")), 1)
  assert_eq(as_array(field(response, "unresolved_links")).length(), 1)
  for node in nodes {
    assert_false(as_bool(field(as_object(node), "pinned")))
  }
}

///|
test "fractional pins round trip in both modes with correct edge geometry" {
  for mode in ["local", "global"] {
    let extra = ",\"graph_mode\":\"" +
      mode +
      "\",\"pinned_nodes\":[{\"id\":\"a\",\"x\":120.5,\"y\":240.25}]"
    let layout = as_object(field(graph_response(extra), "layout"))
    let node = find_node(as_array(field(layout, "nodes")), "a")
    assert_true(as_bool(field(node, "pinned")))
    assert_eq(as_number(field(node, "x")), 120.5)
    assert_eq(as_number(field(node, "y")), 240.25)
    for edge in as_array(field(layout, "edges")) {
      assert_eq(as_number(field(as_object(edge), "x1")), 120.5)
      assert_eq(as_number(field(as_object(edge), "y1")), 240.25)
    }
  }
}

///|
test "invalid mode, filters and malformed pin entries return standard errors" {
  for
    extra in [
      ",\"graph_mode\":\"bad\"", ",\"include_orphans\":1", ",\"include_unresolved\":null",
      ",\"pinned_nodes\":{}", ",\"pinned_nodes\":[{\"id\":\"a\",\"x\":1}]",
    ] {
    ignore(expect_failure(graph_request(extra)))
  }
}

///|
test "local depth ignores global filters and stale pins" {
  let extra =
    #|,"depth":2,"include_orphans":false,"include_unresolved":false,"pinned_nodes":[{"id":"c"}]
  let layout = as_object(field(graph_response(extra), "layout"))
  let nodes = as_array(field(layout, "nodes"))
  assert_true(has_node(nodes, "ghost:Ghost"))
  assert_false(has_node(nodes, "c"))
  assert_eq(as_string(field(layout, "mode")), "local")
}
