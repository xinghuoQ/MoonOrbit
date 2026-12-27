///|
/// A node in a vault-wide or enriched local graph, carrying folder membership
/// and directed/total link degrees.
pub struct VaultNode {
  id : String
  title : String
  folder : String
  exists : Bool
  tags : Array[String]
  hop : Int32
  degree : Int32
  in_degree : Int32
  out_degree : Int32
}

///|
/// Enriched graph representation shared by global vault views and `local_scene`.
pub struct VaultGraph {
  center_id : String
  nodes : Array[VaultNode]
  edges : Array[GraphEdge]
}

///|
/// Resolve ambiguous titles, aliases and ghost-id collisions in id order in
/// global mode. Local graphs keep their historical insertion-order priority.
fn NoteStore::canonical(self : NoteStore) -> NoteStore {
  for i = 1; i < self.notes.length(); i = i + 1 {
    if compare_string(self.notes[i - 1].id, self.notes[i].id) > 0 {
      return NoteStore::from_notes(self.notes, canonical_order=true)
    }
  }
  self
}

///|
/// Count only retained edges. A self-reference contributes one to each
/// direction. An isolated active note follows the same filter as its peers.
fn describe_nodes(
  store : NoteStore,
  graph : LocalGraph,
  include_orphans : Bool,
) -> VaultGraph {
  let incoming : Map[String, Int32] = Map([])
  let outgoing : Map[String, Int32] = Map([])
  let folders : Map[String, String] = Map([])
  for note in store.notes {
    folders[note.id] = note.folder
  }
  for edge in graph.edges {
    outgoing[edge.source] = outgoing.get(edge.source).unwrap_or(0) + 1
    incoming[edge.target] = incoming.get(edge.target).unwrap_or(0) + 1
  }
  let nodes = []
  for node in graph.nodes {
    let in_degree = incoming.get(node.id).unwrap_or(0)
    let out_degree = outgoing.get(node.id).unwrap_or(0)
    let degree = in_degree + out_degree
    if include_orphans || degree > 0 {
      nodes.push({
        id: node.id,
        title: node.title,
        folder: folders.get(node.id).unwrap_or(""),
        exists: node.exists,
        tags: node.tags,
        hop: node.hop,
        degree,
        in_degree,
        out_degree,
      })
    }
  }
  { center_id: graph.center_id, nodes, edges: graph.edges, }
}

///|
/// Enrich a `LocalGraph` with folder names and per-node degree counts.
pub fn NoteStore::describe_local(
  self : NoteStore,
  graph : LocalGraph,
) -> VaultGraph {
  describe_nodes(self, graph, true)
}

///|
/// Build the vault-wide directed graph around `active_id`, optionally
/// excluding unresolved ghost targets or zero-degree orphan notes.
pub fn NoteStore::get_global_graph(
  self : NoteStore,
  active_id : String,
  include_unresolved~ : Bool = true,
  include_orphans~ : Bool = true,
) -> VaultGraph {
  let store = self.canonical()
  let nodes : Array[GraphNode] = []
  let edges : Array[GraphEdge] = []
  let ghosts : Map[String, Bool] = Map([])
  for i, note in store.notes {
    nodes.push({
      id: note.id,
      title: note.title,
      exists: true,
      hop: if note.id == active_id {
        0
      } else {
        1
      },
      tags: store.tags[i].tags.copy(),
    })
  }
  // The index already deduplicates links by resolved source and target.
  for link in store.links {
    if link.is_ghost {
      if !include_unresolved {
        continue
      }
      if !ghosts.contains(link.target) {
        ghosts[link.target] = true
        nodes.push({
          id: link.target,
          title: link.label,
          exists: false,
          hop: 1,
          tags: [],
        })
      }
    }
    edges.push({ source: link.source, target: link.target, })
  }
  nodes.sort_by((a, b) => compare_string(a.id, b.id))
  edges.sort_by(edge_compare)
  describe_nodes(
    store,
    { center_id: active_id, depth: 0, nodes, edges, },
    include_orphans,
  )
}
