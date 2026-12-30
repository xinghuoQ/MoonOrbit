///|
/// An unlinked note recommended as potentially related to a source note based
/// on shared graph neighbors, shared tags and folder proximity.
#derive(ToJson)
pub struct RelatedNote {
  id : String
  title : String
  folder : String
  score : Int32
  shared_neighbors : Array[String]
  shared_tags : Array[String]
  same_folder : Bool
}

///|
/// One step along a shortest undirected knowledge path between two notes.
#derive(ToJson)
pub struct PathNode {
  id : String
  title : String
  folder : String
  exists : Bool
}

///|
/// Shortest undirected knowledge path result computed by BFS.
#derive(ToJson)
pub struct PathResult {
  from_id : String
  to_id : String
  found : Bool
  hops : Int32
  nodes : Array[PathNode]
}

///|
fn node_display_title(store : NoteStore, id : String) -> String {
  match store.get_note(id) {
    Some(note) => note.title
    None => ghost_title_for(store, id)
  }
}

///|
fn build_path_node(store : NoteStore, id : String) -> PathNode {
  match store.get_note(id) {
    Some(note) =>
      { id: note.id, title: note.title, folder: note.folder, exists: true, }
    None =>
      { id, title: ghost_title_for(store, id), folder: "", exists: false, }
  }
}

///|
/// Recommend unlinked notes potentially related to `id` by scoring shared
/// undirected neighbors (+30 each), shared normalized tags (+20 each), and
/// same non-root folder (+10).
pub fn NoteStore::related_notes(
  self : NoteStore,
  id : String,
  limit~ : Int32 = 5,
) -> Array[RelatedNote] {
  let cap = limit.clamp(min=1, max=20)
  guard self.get_note(id) is Some(source) else { return [] }
  let direct : Map[String, Bool] = Map([])
  for neighbor in undirected_neighbors(self, id) {
    direct[neighbor] = true
  }
  let source_tags : Map[String, Bool] = Map([])
  for tag in tags_for(self, id) {
    source_tags[normalize_tag(tag)] = true
  }

  let ranked : Array[RelatedNote] = []
  for cand in self.notes {
    if cand.id == id || direct.contains(cand.id) {
      continue
    }
    let shared_neighbors : Array[String] = []
    for neighbor in undirected_neighbors(self, cand.id) {
      if neighbor != id && direct.contains(neighbor) {
        let title = node_display_title(self, neighbor)
        if !contains_string(shared_neighbors, title) {
          shared_neighbors.push(title)
        }
      }
    }
    sort_strings(shared_neighbors)

    let shared_tags : Array[String] = []
    for tag in tags_for(self, cand.id) {
      let norm = normalize_tag(tag)
      if source_tags.contains(norm) && !contains_string(shared_tags, norm) {
        shared_tags.push(norm)
      }
    }
    sort_strings(shared_tags)

    let same_folder = source.folder != "" && source.folder == cand.folder
    let score = shared_neighbors.length() * 30 +
      shared_tags.length() * 20 +
      (if same_folder { 10 } else { 0 })
    if score > 0 {
      ranked.push({
        id: cand.id,
        title: cand.title,
        folder: cand.folder,
        score,
        shared_neighbors,
        shared_tags,
        same_folder,
      })
    }
  }

  ranked.sort_by((a, b) => {
    if a.score != b.score {
      b.score - a.score
    } else if a.shared_neighbors.length() != b.shared_neighbors.length() {
      b.shared_neighbors.length() - a.shared_neighbors.length()
    } else if a.shared_tags.length() != b.shared_tags.length() {
      b.shared_tags.length() - a.shared_tags.length()
    } else {
      compare_string(a.id, b.id)
    }
  })

  let out : Array[RelatedNote] = []
  let mut i = 0
  while i < ranked.length() && i < cap {
    out.push(ranked[i])
    i += 1
  }
  out
}

///|
/// Find the shortest undirected knowledge path between `from_id` and `to_id`
/// using deterministic BFS (neighbors visited in ascending id order).
pub fn NoteStore::shortest_path(
  self : NoteStore,
  from_id : String,
  to_id : String,
) -> PathResult {
  let empty : PathResult = { from_id, to_id, found: false, hops: 0, nodes: [], }
  if !store_has_node(self, from_id) || !store_has_node(self, to_id) {
    return empty
  }
  if from_id == to_id {
    return {
      from_id,
      to_id,
      found: true,
      hops: 0,
      nodes: [build_path_node(self, from_id)],
    }
  }

  let visited : Map[String, Bool] = Map([(from_id, true)])
  let parent : Map[String, String] = Map([])
  let queue : Array[String] = [from_id]
  let mut head = 0
  let mut reached = false

  while head < queue.length() && !reached {
    let cur = queue[head]
    head += 1
    let neighbors = undirected_neighbors(self, cur)
    sort_strings(neighbors)
    for next in neighbors {
      if visited.contains(next) {
        continue
      }
      visited[next] = true
      parent[next] = cur
      if next == to_id {
        reached = true
        break
      }
      queue.push(next)
    }
  }

  if !reached {
    return empty
  }

  let reversed : Array[String] = []
  let mut cursor = to_id
  while true {
    reversed.push(cursor)
    if cursor == from_id {
      break
    }
    match parent.get(cursor) {
      Some(prev) => cursor = prev
      None => break
    }
  }
  let nodes : Array[PathNode] = []
  let mut k = reversed.length() - 1
  while k >= 0 {
    nodes.push(build_path_node(self, reversed[k]))
    k -= 1
  }
  { from_id, to_id, found: true, hops: nodes.length() - 1, nodes, }
}
