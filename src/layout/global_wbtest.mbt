///|
fn scene_node(scene : Scene, id : String) -> SceneNode {
  for n in scene.nodes {
    if n.id == id {
      return n
    }
  }
  abort("missing node " + id)
}

///|
fn clustered_notes(count : Int32) -> Array[@graph.Note] {
  let notes = []
  for i = 0; i < count; i = i + 1 {
    let id = i.to_string()
    let content = if i == 0 {
      ""
    } else {
      "[[0]] [[Note " + ((i + 1) % count).to_string() + "]]"
    }
    notes.push(
      @graph.Note::with_folder(
        id,
        "Note " + id,
        content,
        "Group " + (i % 4).to_string(),
      ),
    )
  }
  notes
}

///|
fn assert_clear(scene : Scene, labels : Bool) -> Unit raise {
  for i, a in scene.nodes {
    assert_true(a.x.is_finite() && a.y.is_finite())
    assert_true(a.x >= a.radius && a.x <= scene.width - a.radius)
    assert_true(a.y >= a.radius && a.y <= scene.height - a.radius)
    for j = 0; j < i; j = j + 1 {
      let b = scene.nodes[j]
      let dx = (a.x - b.x).abs()
      let dy = (a.y - b.y).abs()
      assert_true((dx * dx + dy * dy).sqrt() >= a.radius + b.radius)
      if labels {
        let gap = (
            estimate_label_width(a.title) + estimate_label_width(b.title)
          ) /
          2.0
        assert_true(
          dx >= gap || (a.y + a.radius - b.y - b.radius).abs() >= 15.0,
        )
      }
    }
  }
}

///|
test "global coordinates independent of note order including pinned points" {
  let notes = clustered_notes(18)
  let pins : Map[String, Pin] = { "4": { x: 123.5, y: 87.25, } }
  let first = global_scene(
    @graph.NoteStore::from_notes(notes).get_global_graph("1"),
    600.0,
    400.0,
    pinned_nodes=pins,
  )
  notes.sort_by((a, b) => compare_string(b.id, a.id))
  let second = global_scene(
    @graph.NoteStore::from_notes(notes).get_global_graph("1"),
    600.0,
    400.0,
    pinned_nodes=pins,
  )
  for i, n in first.nodes {
    assert_eq(n.id, second.nodes[i].id)
    assert_eq(n.x, second.nodes[i].x)
    assert_eq(n.y, second.nodes[i].y)
  }
  assert_eq(scene_node(first, "4").x, 123.5)
  assert_eq(scene_node(first, "4").y, 87.25)
  assert_true(scene_node(first, "4").pinned)
  assert_clear(first, true)
}

///|
test "global radius follows degree, with active highlight and readable spacing" {
  let graph = @graph.NoteStore::from_notes(clustered_notes(24)).get_global_graph(
    "3",
  )
  let scene = global_scene(graph, 600.0, 400.0)
  assert_eq(scene_node(scene, "3").radius, 14.0)
  assert_true(scene_node(scene, "0").radius > scene_node(scene, "2").radius)
  for n in scene.nodes {
    assert_true(n.radius >= 7.0 && n.radius <= 14.0)
    assert_false(n.pinned)
  }
  assert_clear(scene, true)
}

///|
test "dense portrait layout keeps circles apart" {
  let g = @graph.NoteStore::from_notes(clustered_notes(80)).get_global_graph(
    "0",
  )
  assert_clear(global_scene(g, 260.0, 400.0), false)
}

///|
test "small or invalid global canvas falls back even for an empty graph" {
  let graph = @graph.NoteStore::new().get_global_graph("missing")
  for w in [-5.0, 0.0, 40.0, 0.0 / 0.0, 1.0 / 0.0] {
    let scene = global_scene(graph, w, 200.0)
    assert_eq(scene.width, 600.0)
    assert_eq(scene.height, 400.0)
    assert_true(scene.nodes.is_empty())
    assert_true(scene.edges.is_empty())
  }
}

///|
test "local without visible pins exactly matches existing orbit coordinates" {
  let store = @graph.NoteStore::from_notes(clustered_notes(7))
  let g = store.get_local_graph("2", 1)
  let old = compute_layout(g, 420.0, 620.0)
  let scene = local_scene(store, g, 420.0, 620.0, pinned_nodes={
    "unknown": { x: 3.0, y: 4.0, },
  })
  for i, n in scene.nodes {
    assert_eq(n.id, old.nodes[i].id)
    assert_eq(n.x, old.nodes[i].x)
    assert_eq(n.y, old.nodes[i].y)
    assert_false(n.pinned)
  }
}

///|
test "local pin repels center and updates edge endpoint" {
  let store = make_store([make_note("A", "[[B]]"), make_note("B", "")])
  let scene = local_scene(store, store.get_local_graph("A", 1), 600.0, 400.0, pinned_nodes={
    "B": { x: 300.0, y: 200.0, },
  })
  let b = scene_node(scene, "B")
  assert_true(b.pinned)
  assert_eq(b.x, 300.0)
  assert_eq(b.y, 200.0)
  assert_eq(scene.edges[0].x2, b.x)
  assert_eq(scene.edges[0].y2, b.y)
  assert_eq(scene.edges[0].x1, scene_node(scene, "A").x)
  assert_clear(scene, true)
}

///|
test "global pins clamp to bounds and unknown ids are inert" {
  let g = @graph.NoteStore::from_notes(clustered_notes(4)).get_global_graph("0")
  let scene = global_scene(g, 600.0, 400.0, pinned_nodes={
    "0": { x: -100.0, y: 5000.0, },
    "gone": { x: 0.0, y: 0.0, },
  })
  let n = scene_node(scene, "0")
  assert_true(n.pinned)
  assert_eq(scene.nodes.length(), 4)
  assert_true(n.x >= n.radius && n.y <= 400.0 - n.radius)
  assert_clear(scene, true)
}

///|
test "global pin takes another node's place without displacing other pins" {
  let g = @graph.NoteStore::from_notes(clustered_notes(12)).get_global_graph(
    "0",
  )
  let base = global_scene(g, 600.0, 400.0)
  let other = scene_node(base, "2")
  let pins : Map[String, Pin] = {
    "0": { x: other.x, y: other.y, },
    "3": { x: 50.5, y: 80.0, },
  }
  let scene = global_scene(g, 600.0, 400.0, pinned_nodes=pins)
  let fixed = scene_node(scene, "0")
  assert_eq(fixed.x, other.x)
  assert_eq(fixed.y, other.y)
  assert_eq(scene_node(scene, "3").x, 50.5)
  assert_eq(scene_node(scene, "3").y, 80.0)
  assert_clear(scene, true)
}

///|
test "two pins requesting the same point remain locked" {
  let g = @graph.NoteStore::from_notes(clustered_notes(3)).get_global_graph("1")
  let scene = global_scene(g, 600.0, 400.0, pinned_nodes={
    "0": { x: 200.0, y: 100.0, },
    "1": { x: 200.0, y: 100.0, },
  })
  for id in ["0", "1"] {
    let n = scene_node(scene, id)
    assert_true(n.pinned)
    assert_eq(n.x, 200.0)
    assert_eq(n.y, 100.0)
  }
}
