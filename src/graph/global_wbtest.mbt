///|
fn vault_sample() -> NoteStore {
  NoteStore::from_notes([
    Note::new("z", "Alone", ""),
    Note::new("b", "B", "[[A]]"),
    Note::new("c", "C", "[[Missing]]"),
    Note::with_folder("a", "A", "[[B]] [[B|again]] [[Missing]] #tag", "Notes"),
  ])
}

///|
test "global covers all notes, deduplicated directed links and shared ghosts" {
  let g = vault_sample().get_global_graph("z")
  assert_eq(join_strings(g.nodes.map(n => n.id), ","), "a,b,c,ghost:Missing,z")
  assert_eq(
    join_strings(g.edges.map(e => e.source + "->" + e.target), ","),
    "a->b,a->ghost:Missing,b->a,c->ghost:Missing",
  )
  let a = g.nodes[0]
  assert_eq(a.folder, "Notes")
  assert_eq(a.tags[0], "tag")
  assert_eq(a.degree, 3)
  assert_eq(a.in_degree, 1)
  assert_eq(a.out_degree, 2)
  assert_false(g.nodes[3].exists)
  assert_eq(g.nodes[3].in_degree, 2)
  assert_eq(g.nodes[4].degree, 0)
}

///|
test "orphan filter removes even the isolated active note" {
  let g = vault_sample().get_global_graph("z", include_orphans=false)
  assert_eq(g.center_id, "z")
  assert_eq(join_strings(g.nodes.map(n => n.id), ","), "a,b,c,ghost:Missing")
  assert_eq(g.edges.length(), 4)
}

///|
test "ghost removal recalculates degrees before orphan filtering" {
  let store = vault_sample()
  let g = store.get_global_graph("c", include_unresolved=false)
  assert_eq(g.nodes.length(), 4)
  assert_eq(g.edges.length(), 2)
  assert_eq(g.nodes[0].degree, 2)
  assert_eq(g.nodes[2].degree, 0)
  let filtered = store.get_global_graph(
    "c",
    include_unresolved=false,
    include_orphans=false,
  )
  assert_eq(join_strings(filtered.nodes.map(n => n.id), ","), "a,b")
  assert_eq(filtered.edges.length(), 2)
}

///|
test "self edge counts once per direction and real ghost-prefixed ids survive" {
  let store = NoteStore::from_notes([
    Note::new("ghost:X", "A", "[[A]] [[A]] [[X]]"),
  ])
  let g = store.get_global_graph(
    "ghost:X",
    include_unresolved=false,
    include_orphans=false,
  )
  assert_eq(g.nodes.length(), 1)
  assert_true(g.nodes[0].exists)
  assert_eq(g.nodes[0].degree, 2)
  assert_eq(g.edges.length(), 1)
}

///|
test "ambiguous names resolve deterministically without changing local priority" {
  let store = NoteStore::from_notes([
    Note::new("b", "Shared", ""),
    Note::new("a", "Shared", ""),
    Note::new("c", "C", "[[Shared]]"),
  ])
  assert_eq(store.get_global_graph("c").edges[0].target, "a")
  assert_eq(store.get_local_graph("c", 1).edges[0].target, "b")
}

///|
test "empty store and filtered empty graph are valid" {
  assert_true(NoteStore::new().get_global_graph("missing").nodes.is_empty())
  let store = NoteStore::from_notes([Note::new("a", "A", "")])
  assert_true(
    store.get_global_graph("a", include_orphans=false).nodes.is_empty(),
  )
}
