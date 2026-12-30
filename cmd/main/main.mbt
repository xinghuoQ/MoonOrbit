///|
fn parse_sample_notes() -> Array[@graph.Note] {
  let parsed = @json.parse(@bridge.get_sample_notes_json()) catch {
    _ => return []
  }
  let items = match parsed {
    Array(items) => items
    _ => return []
  }
  let notes : Array[@graph.Note] = []
  for item in items {
    guard item is Object(obj) else { continue }
    let id = match obj.get("id") {
      Some(String(v)) => v
      _ => continue
    }
    let title = match obj.get("title") {
      Some(String(v)) => v
      _ => ""
    }
    let content = match obj.get("content") {
      Some(String(v)) => v
      _ => ""
    }
    let folder = match obj.get("folder") {
      Some(String(v)) => v
      _ => ""
    }
    notes.push(@graph.Note::with_folder(id, title, content, folder))
  }
  notes
}

///|
fn main {
  println(
    "MoonOrbit (xinghuoQ/moon_orbit 0.2.0) — MoonBit Markdown & Knowledge Graph Engine",
  )
  println("Status: " + @bridge.bridge_status())
  println("")

  // 1. Parser showcase (CommonMark + Editor extensions)
  let demo_md =
    #|---
    #|aliases: [月轨示例]
    #|tags: [moonbit, demo]
    #|---
    #|# MoonOrbit CLI Demo
    #|
    #|Explore [[局部图谱]] and [[双链笔记|Wikilinks]] with #knowledge-graph.
  let rich = @parser.parse_markdown(demo_md)
  let plain = @parser.render_commonmark("**MoonBit** _1.0_").trim().to_owned()
  println("[Parser]")
  println("  CommonMark HTML : " + plain)
  println(
    "  Rich parse      : " +
    rich.headings.length().to_string() +
    " heading(s), " +
    rich.links.length().to_string() +
    " wikilink(s), " +
    rich.tags.length().to_string() +
    " tag(s), " +
    rich.aliases.length().to_string() +
    " alias(es), " +
    rich.stats.words.to_string() +
    " words",
  )
  println("")

  // 2. Graph, insights, search & wikilink suggestions
  let notes = parse_sample_notes()
  let store = @graph.NoteStore::from_notes(notes)
  let insights = store.vault_insights(top_limit=3)
  println("[Vault Insights]")
  println(
    "  Notes / Folders : " +
    insights.note_count.to_string() +
    " notes across " +
    insights.folder_count.to_string() +
    " folders",
  )
  println(
    "  Links / Health  : " +
    insights.resolved_link_count.to_string() +
    "/" +
    insights.link_count.to_string() +
    " resolved, " +
    insights.unresolved_count.to_string() +
    " unresolved, " +
    insights.orphan_count.to_string() +
    " orphan(s)",
  )
  println(
    "  Content totals  : " +
    insights.total_words.to_string() +
    " words, " +
    insights.total_headings.to_string() +
    " headings, " +
    insights.tag_count.to_string() +
    " tags",
  )
  for hub in insights.top_hubs {
    println(
      "  Hub             : " +
      hub.title +
      " (in=" +
      hub.in_degree.to_string() +
      ", out=" +
      hub.out_degree.to_string() +
      ", degree=" +
      hub.degree.to_string() +
      ")",
    )
  }
  println("")

  let suggestions = store.suggest_link_targets("月轨", limit=3)
  let ranked = @graph.rank_matches(store.search_notes("图谱"), "图谱", "")
  println("[Search & Autocomplete]")
  if suggestions.length() > 0 {
    let top = suggestions[0]
    println(
      "  [[月轨]] -> " +
      top.title +
      " (insert: [[" +
      top.insert_text +
      "]], via " +
      top.match_in +
      ")",
    )
  }
  println(
    "  Query \"图谱\"    : " +
    ranked.length().to_string() +
    " match(es)" +
    (if ranked.length() > 0 { ", top: " + ranked[0].title } else { "" }),
  )
  println("")

  // 3. Deterministic 2D layout (local 2-hop & global vault)
  let local_graph = store.get_local_graph("guide", 2)
  let local_layout = @layout.compute_layout(local_graph, 800.0, 600.0)
  let global_graph = store.get_global_graph("guide")
  let global_scene = @layout.global_scene(global_graph, 800.0, 600.0)
  println("[Layout]")
  println(
    "  Local 2-hop     : " +
    local_layout.nodes.length().to_string() +
    " nodes, " +
    local_layout.edges.length().to_string() +
    " edges, overlap=" +
    @layout.has_node_overlap(local_layout).to_string(),
  )
  println(
    "  Global vault    : " +
    global_scene.nodes.length().to_string() +
    " nodes, " +
    global_scene.edges.length().to_string() +
    " edges",
  )
  println("")

  // 4. Discovery & Safe Rename Refactoring
  let related = store.related_notes("guide", limit=3)
  let path = store.shortest_path("guide", "tags")
  let rewritten = @parser.rewrite_wikilinks(
    "Link [[双链笔记]] and `[[双链笔记]]`", "双链笔记", "双向链接",
  )
  println("[Discovery & Refactor]")
  if related.length() > 0 {
    println(
      "  Related to guide: " +
      related[0].title +
      " (score=" +
      related[0].score.to_string() +
      ")",
    )
  }
  if path.found {
    let labels = path.nodes.map(n => n.title)
    let sb = StringBuilder()
    for i, label in labels {
      if i > 0 {
        sb.write_string(" -> ")
      }
      sb.write_string(label)
    }
    println(
      "  Shortest path   : " +
      sb.to_string() +
      " (" +
      path.hops.to_string() +
      " hops)",
    )
  }
  println(
    "  Safe rename     : " +
    rewritten.replacements.to_string() +
    " link rewritten (code span preserved)",
  )
}
