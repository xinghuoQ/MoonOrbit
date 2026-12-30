///|
test "root facade parses rich markdown and renders strict CommonMark" {
  let rich = @moon_orbit.parse_markdown(
    "---\naliases: [Orbit]\ntags: [moonbit]\n---\n# Guide\n\nSee [[Graph]] #notes\n",
  )
  assert_eq(rich.headings.length(), 1)
  assert_eq(rich.headings[0].text, "Guide")
  assert_eq(rich.links.length(), 1)
  assert_eq(rich.links[0].target, "Graph")
  assert_eq(rich.aliases, ["Orbit"])
  assert_eq(rich.tags, ["moonbit", "notes"])
  assert_true(rich.stats.words >= 3)

  let plain = @moon_orbit.render_commonmark("**CommonMark** [[literal]]")
  assert_eq(plain, "<p><strong>CommonMark</strong> [[literal]]</p>\n")
}

///|
test "root facade supports search intersection, link suggestions and insights" {
  let store = @moon_orbit.store_from_notes([
    @moon_orbit.note(
      "guide",
      "MoonOrbit Guide",
      "---\naliases: [Start]\ntags: [docs]\n---\n# Guide\n\nLink to [[Graph Engine]] and [[Planned]] #moonbit",
      folder="Intro",
    ),
    @moon_orbit.note(
      "graph",
      "Graph Engine",
      "## Graph\n\nBack to [[Start]] #moonbit #graph",
      folder="Core",
    ),
    @moon_orbit.note("orphan", "Scratchpad", "Standalone note #draft"),
  ])

  let hits = @moon_orbit.search_vault(store, "graph", tag="#moonbit")
  assert_eq(hits.length(), 2)
  assert_eq(hits[0].id, "graph")
  assert_eq(hits[0].match_in, "title")

  let tag_only = @moon_orbit.search_vault(store, "", tag="draft")
  assert_eq(tag_only.length(), 1)
  assert_eq(tag_only[0].id, "orphan")

  let suggestions = @moon_orbit.suggest_links(store, "sta", exclude_id="graph")
  assert_eq(suggestions.length(), 1)
  assert_eq(suggestions[0].id, "guide")
  assert_eq(suggestions[0].insert_text, "Start")

  let insights = @moon_orbit.vault_insights(store, top_limit=2)
  assert_eq(insights.note_count, 3)
  assert_eq(insights.folder_count, 2)
  assert_eq(insights.unresolved_count, 1)
  assert_eq(insights.orphan_count, 1)
  assert_eq(insights.top_hubs.length(), 2)
}

///|
test "root facade builds non-overlapping local and global scenes with pins" {
  let store = @moon_orbit.store_from_notes([
    @moon_orbit.note("a", "Alpha", "[[Beta]] [[Missing]]", folder="Group1"),
    @moon_orbit.note("b", "Beta", "[[Alpha]] [[Gamma]]", folder="Group1"),
    @moon_orbit.note("c", "Gamma", "[[Beta]]", folder="Group2"),
    @moon_orbit.note("d", "Orphan", "No links", folder="Group3"),
  ])

  let local_g = @moon_orbit.local_graph(store, "a", depth=2)
  let raw_layout = @moon_orbit.compute_layout(
    local_g,
    width=800.0,
    height=600.0,
  )
  assert_false(@moon_orbit.has_node_overlap(raw_layout))

  let pins : Map[String, @moon_orbit.Pin] = Map([
    ("a", @moon_orbit.pin(180.0, 220.0)),
  ])
  let local_s = @moon_orbit.local_scene(
    store,
    "a",
    depth=2,
    width=800.0,
    height=600.0,
    pinned_nodes=pins,
  )
  assert_eq(local_s.mode, "local")
  assert_eq(local_s.nodes.length(), 4)
  let pinned_a = local_s.nodes.filter(n => n.id == "a")
  assert_eq(pinned_a.length(), 1)
  assert_true(pinned_a[0].pinned)

  let global_filtered = @moon_orbit.global_scene(
    store,
    "a",
    width=800.0,
    height=600.0,
    include_unresolved=false,
    include_orphans=false,
  )
  assert_eq(global_filtered.mode, "global")
  assert_eq(global_filtered.nodes.length(), 3)
}

///|
test "root facade discovers related notes, shortest path and rewrites wikilinks safely" {
  let store = @moon_orbit.store_from_notes([
    @moon_orbit.note("a", "Start", "[[Bridge]] #moonbit", folder="Docs"),
    @moon_orbit.note("b", "Bridge", "[[End]]"),
    @moon_orbit.note("c", "End", "Back to [[Bridge]] #moonbit", folder="Docs"),
  ])

  let recs = @moon_orbit.related_notes(store, "a")
  assert_eq(recs.length(), 1)
  assert_eq(recs[0].id, "c")
  assert_eq(recs[0].shared_neighbors, ["Bridge"])
  assert_eq(recs[0].shared_tags, ["moonbit"])

  let path = @moon_orbit.shortest_path(store, "a", "c")
  assert_true(path.found)
  assert_eq(path.hops, 2)
  assert_eq(path.nodes.length(), 3)

  let rewritten = @moon_orbit.rewrite_wikilinks(
    "Visit [[Bridge]] and `[[Bridge]]` plus [[Bridge|Hub]]", "Bridge", "Gateway",
  )
  assert_eq(rewritten.replacements, 2)
  assert_eq(
    rewritten.content,
    "Visit [[Gateway]] and `[[Bridge]]` plus [[Gateway|Hub]]",
  )
}
