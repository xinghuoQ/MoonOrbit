///|
/// A slice of display text marked as either matching or non-matching the query,
/// allowing callers to render `<mark>` highlights safely without HTML parsing.
#derive(ToJson)
pub struct SearchSegment {
  text : String
  matched : Bool
}

///|
/// One ranked search hit returned by `rank_matches`, carrying pre-split
/// highlight segments for its title, body excerpt and primary matched field.
#derive(ToJson)
pub struct SearchResult {
  id : String
  title : String
  folder : String
  score : Int32
  match_in : String
  snippets : Array[SearchSegment]
  title_segments : Array[SearchSegment]
  excerpt_segments : Array[SearchSegment]
}

///|
/// Batch loading keeps the last value for duplicate ids in first-insertion
/// order by default. Global graphs sort by id before building the index.
pub fn NoteStore::from_notes(
  notes : Array[Note],
  canonical_order~ : Bool = false,
) -> NoteStore {
  let store = NoteStore::new()
  let positions : Map[String, Int32] = Map([])
  for note in notes {
    match positions.get(note.id) {
      Some(index) => store.notes[index] = note
      None => {
        positions[note.id] = store.notes.length()
        store.notes.push(note)
      }
    }
  }
  if canonical_order {
    store.notes.sort_by((a, b) => compare_string(a.id, b.id))
  }
  rebuild_index(store)
  store
}

///|
/// MoonBit ASCII lowercasing preserves code-unit positions. Keep slices in
/// the original string and advance by the whole match (never overlap).
fn segments(text : String, needle : String) -> Array[SearchSegment] {
  if text == "" {
    return []
  }
  if needle == "" {
    return [{ text, matched: false, }]
  }
  let folded = text.to_lower()
  let parts = []
  let mut pos = 0
  while pos < text.length() {
    guard folded[pos:].find(needle) is Some(offset) else {
      parts.push({ text: text[pos:].to_owned(), matched: false, })
      break
    }
    let start = pos + offset
    if start > pos {
      parts.push({ text: text[pos:start].to_owned(), matched: false, })
    }
    pos = start + needle.length()
    parts.push({ text: text[start:pos].to_owned(), matched: true, })
  }
  parts
}

///|
/// Limit only the surrounding context, never the match. Snap both edges to
/// Unicode scalar boundaries before slicing a UTF-16 string.
fn excerpt(
  text : String,
  needle : String,
  hit : Int32?,
) -> Array[SearchSegment] {
  let first = hit.unwrap_or(0)
  let mut start = if first > 36 { first - 36 } else { 0 }
  let mut end = (first + (if hit is Some(_) { needle.length() } else { 0 }) + 84).min(
    text.length(),
  )
  if start > 0 && text.get_char(start) is None {
    start -= 1
  }
  if end < text.length() && text.get_char(end) is None {
    end += 1
  }
  let parts = []
  if start > 0 {
    parts.push({ text: "…", matched: false, })
  }
  for part in segments(text[start:end].to_owned(), needle) {
    parts.push(part)
  }
  if end < text.length() {
    parts.push({ text: "…", matched: false, })
  }
  parts
}

///|
/// Rank only the already-filtered intersection. The legacy matches array is
/// never reordered. Field weights dominate all lower tiers combined.
pub fn rank_matches(
  matches : Array[Note],
  query : String,
  tag : String,
) -> Array[SearchResult] {
  let needle = query.trim().to_lower().to_owned()
  let results = []
  for note in matches {
    let title = note.title.to_lower()
    let title_hit = needle != "" && title.contains(needle)
    let hit = if needle == "" {
      None
    } else {
      note.content.to_lower().find(needle)
    }
    let folder_hit = needle != "" && note.folder.to_lower().contains(needle)
    let mut score = 0
    let mut field = if tag.trim().is_empty() { "all" } else { "tag" }
    if folder_hit {
      score += 10
      field = "folder"
    }
    if hit is Some(_) {
      score += 30
      field = "content"
    }
    if title_hit {
      score += if title == needle {
        150
      } else if title.has_prefix(needle) {
        110
      } else {
        100
      }
      field = "title"
    }
    let title_segments = segments(note.title, needle)
    let excerpt_segments = excerpt(note.content, needle, hit)
    let snippets = match field {
      "title" => title_segments
      "folder" => segments(note.folder, needle)
      _ => excerpt_segments
    }
    results.push({
      id: note.id,
      title: note.title,
      folder: note.folder,
      score,
      match_in: field,
      snippets,
      title_segments,
      excerpt_segments,
    })
  }
  results.sort_by((a, b) => {
    if a.score == b.score {
      compare_string(a.id, b.id)
    } else {
      b.score - a.score
    }
  })
  results
}
