///|
pub using @parser {
  type ParseResult,
  type WikiLink,
  type HeadingInfo,
  type DocumentStats,
  type RewriteResult,
}

///|
pub using @graph {
  type Note,
  type NoteStore,
  type GraphNode,
  type GraphEdge,
  type LocalGraph,
  type VaultNode,
  type VaultGraph,
  type SearchSegment,
  type SearchResult,
  type LinkSuggestion,
  type NoteSummary,
  type HubNote,
  type TagStat,
  type VaultInsights,
  type RelatedNote,
  type PathNode,
  type PathResult,
}

///|
pub using @layout {
  type Pin,
  type PositionedNode,
  type LayoutEdge,
  type GraphLayout,
  type SceneNode,
  type Scene,
}

///|
/// Parse Markdown with MoonOrbit editor extensions enabled (GFM tables, task
/// lists, strikethrough, YAML frontmatter, footnotes, collapsible callouts,
/// `[[wikilinks]]`, `#tags`, document outline and reading statistics).
pub fn parse_markdown(input : String) -> @parser.ParseResult {
  @parser.parse_markdown(input)
}

///|
/// Render Markdown strictly as CommonMark 0.31.2 HTML (652/652 official spec
/// examples), with all MoonOrbit editor extensions disabled.
pub fn render_commonmark(input : String) -> String {
  @parser.render_commonmark(input)
}

///|
/// Safely rewrite `[[old_target]]` and `[[old_target|alias]]` wikilinks to
/// `new_target` in a Markdown document while skipping YAML frontmatter,
/// fenced/indented code blocks, inline code spans and escaped brackets.
pub fn rewrite_wikilinks(
  input : String,
  old_target : String,
  new_target : String,
) -> @parser.RewriteResult {
  @parser.rewrite_wikilinks(input, old_target, new_target)
}

///|
/// Construct a `Note` value, optionally placed inside `folder` (empty string
/// represents the vault root).
pub fn note(
  id : String,
  title : String,
  content : String,
  folder~ : String = "",
) -> @graph.Note {
  @graph.Note::with_folder(id, title, content, folder)
}

///|
/// Create an empty `NoteStore` ready for incremental note upserts and queries.
pub fn new_store() -> @graph.NoteStore {
  @graph.NoteStore::new()
}

///|
/// Build a `NoteStore` from a batch of notes in one pass.
///
/// Set `canonical_order=true` to sort notes by `id` before indexing so
/// ambiguous titles or aliases resolve identically to global graph mode.
pub fn store_from_notes(
  notes : Array[@graph.Note],
  canonical_order~ : Bool = false,
) -> @graph.NoteStore {
  @graph.NoteStore::from_notes(notes, canonical_order~)
}

///|
/// Search `store` by case-insensitive keyword `query` and/or optional `#tag`,
/// returning ranked results with pre-split highlight segments.
pub fn search_vault(
  store : @graph.NoteStore,
  query : String,
  tag~ : String = "",
) -> Array[@graph.SearchResult] {
  let searched = store.search_notes(query)
  let matches = if tag.trim().to_owned() == "" {
    searched
  } else {
    let tagged = store.get_notes_by_tag(tag)
    let tagged_ids : Map[String, Bool] = Map([])
    for item in tagged {
      tagged_ids[item.id] = true
    }
    searched.filter(item => tagged_ids.contains(item.id))
  }
  @graph.rank_matches(matches, query, tag)
}

///|
/// Rank wikilink autocomplete candidates matching `query` across titles,
/// frontmatter aliases, folders, ids and existing unresolved ghost links.
pub fn suggest_links(
  store : @graph.NoteStore,
  query : String,
  exclude_id~ : String = "",
  limit~ : Int32 = 8,
) -> Array[@graph.LinkSuggestion] {
  store.suggest_link_targets(query, exclude_id~, limit~)
}

///|
/// Compute vault-wide health and graph connectivity analytics (hubs, orphans,
/// unresolved link targets, top tags and content totals).
pub fn vault_insights(
  store : @graph.NoteStore,
  top_limit~ : Int32 = 5,
) -> @graph.VaultInsights {
  store.vault_insights(top_limit~)
}

///|
/// Recommend unlinked notes potentially related to `id` based on shared
/// undirected neighbors, shared tags and folder proximity.
pub fn related_notes(
  store : @graph.NoteStore,
  id : String,
  limit~ : Int32 = 5,
) -> Array[@graph.RelatedNote] {
  store.related_notes(id, limit~)
}

///|
/// Find the shortest undirected knowledge path between `from_id` and `to_id`.
pub fn shortest_path(
  store : @graph.NoteStore,
  from_id : String,
  to_id : String,
) -> @graph.PathResult {
  store.shortest_path(from_id, to_id)
}

///|
/// Construct a fixed canvas-space pin coordinate for `local_scene` or
/// `global_scene`.
pub fn pin(x : Double, y : Double) -> @layout.Pin {
  { x, y, }
}

///|
/// Extract a 1-hop or 2-hop local subgraph centered on `center_id`.
pub fn local_graph(
  store : @graph.NoteStore,
  center_id : String,
  depth~ : Int32 = 1,
) -> @graph.LocalGraph {
  store.get_local_graph(center_id, depth)
}

///|
/// Extract the vault-wide directed graph around `active_id`, optionally
/// filtering unresolved ghost nodes or zero-degree orphan notes.
pub fn global_graph(
  store : @graph.NoteStore,
  active_id : String,
  include_unresolved~ : Bool = true,
  include_orphans~ : Bool = true,
) -> @graph.VaultGraph {
  store.get_global_graph(active_id, include_unresolved~, include_orphans~)
}

///|
/// Compute deterministic concentric-orbit coordinates for a `LocalGraph`.
pub fn compute_layout(
  graph : @graph.LocalGraph,
  width~ : Double = 600.0,
  height~ : Double = 400.0,
) -> @layout.GraphLayout {
  @layout.compute_layout(graph, width, height)
}

///|
/// Return `true` when any two nodes in `layout` overlap visually.
pub fn has_node_overlap(layout : @layout.GraphLayout) -> Bool {
  @layout.has_node_overlap(layout)
}

///|
/// Compute a complete local-graph `Scene` around `center_id`, honoring
/// optional user-pinned node coordinates and label collision clearance.
pub fn local_scene(
  store : @graph.NoteStore,
  center_id : String,
  depth~ : Int32 = 1,
  width~ : Double = 600.0,
  height~ : Double = 400.0,
  pinned_nodes~ : Map[String, @layout.Pin] = Map([]),
) -> @layout.Scene {
  let graph = store.get_local_graph(center_id, depth)
  @layout.local_scene(store, graph, width, height, pinned_nodes~)
}

///|
/// Compute a complete vault-wide `Scene` around `active_id` with folder
/// clustering, deterministic force relaxation, filter flags and pinned nodes.
pub fn global_scene(
  store : @graph.NoteStore,
  active_id : String,
  width~ : Double = 600.0,
  height~ : Double = 400.0,
  include_unresolved~ : Bool = true,
  include_orphans~ : Bool = true,
  pinned_nodes~ : Map[String, @layout.Pin] = Map([]),
) -> @layout.Scene {
  let graph = store.get_global_graph(
    active_id,
    include_unresolved~,
    include_orphans~,
  )
  @layout.global_scene(graph, width, height, pinned_nodes~)
}
