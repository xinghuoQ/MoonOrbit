///|
fn related_notes_request(request_json : String) -> Result[Json, String] {
  let root = @json.parse(request_json) catch {
    (error : @json.ParseError) =>
      return Err("invalid JSON: " + error.to_string())
  }
  let request = match root {
    Object(obj) => obj
    _ => return Err("request must be a JSON object")
  }
  let note_items = match request.get("notes") {
    Some(Array(items)) => items
    Some(_) => return Err("field \"notes\" must be an array")
    None => return Err("missing required field \"notes\"")
  }
  let active_id = match required_string(request, "active_id") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let limit = match optional_number(request, "limit", 5.0) {
    Ok(value) => value.to_int()
    Err(message) => return Err(message)
  }
  let notes = match decode_notes(note_items) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let store = @graph.NoteStore::from_notes(notes)
  let related = store.related_notes(active_id, limit~)
  Ok({
    "ok": true,
    "error": @json.null,
    "related": @json.ToJson::to_json(related),
  })
}

///|
/// Recommend unlinked notes potentially related to `active_id` by shared
/// neighbors, shared tags and folder proximity.
#export_name("related_notes_json")
pub fn related_notes_json(request_json : String) -> String {
  match related_notes_request(request_json) {
    Ok(payload) => payload.stringify()
    Err(message) => failure_response(message).stringify()
  }
}

///|
fn shortest_path_request(request_json : String) -> Result[Json, String] {
  let root = @json.parse(request_json) catch {
    (error : @json.ParseError) =>
      return Err("invalid JSON: " + error.to_string())
  }
  let request = match root {
    Object(obj) => obj
    _ => return Err("request must be a JSON object")
  }
  let note_items = match request.get("notes") {
    Some(Array(items)) => items
    Some(_) => return Err("field \"notes\" must be an array")
    None => return Err("missing required field \"notes\"")
  }
  let from_id = match required_string(request, "from_id") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let to_id = match required_string(request, "to_id") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let notes = match decode_notes(note_items) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let store = @graph.NoteStore::from_notes(notes)
  let path = store.shortest_path(from_id, to_id)
  Ok({ "ok": true, "error": @json.null, "path": @json.ToJson::to_json(path) })
}

///|
/// Find the shortest undirected knowledge path between `from_id` and `to_id`.
#export_name("shortest_path_json")
pub fn shortest_path_json(request_json : String) -> String {
  match shortest_path_request(request_json) {
    Ok(payload) => payload.stringify()
    Err(message) => failure_response(message).stringify()
  }
}

///|
fn rename_note_links_request(request_json : String) -> Result[Json, String] {
  let root = @json.parse(request_json) catch {
    (error : @json.ParseError) =>
      return Err("invalid JSON: " + error.to_string())
  }
  let request = match root {
    Object(obj) => obj
    _ => return Err("request must be a JSON object")
  }
  let note_items = match request.get("notes") {
    Some(Array(items)) => items
    Some(_) => return Err("field \"notes\" must be an array")
    None => return Err("missing required field \"notes\"")
  }
  let old_title = match required_string(request, "old_title") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let new_title = match required_string(request, "new_title") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let notes = match decode_notes(note_items) {
    Ok(value) => value
    Err(message) => return Err(message)
  }

  let updated_notes : Array[@graph.Note] = []
  let updated_ids : Array[String] = []
  let mut total_replacements = 0

  for note in notes {
    let rewritten = @parser.rewrite_wikilinks(
      note.content,
      old_title,
      new_title,
    )
    if rewritten.replacements > 0 {
      updated_ids.push(note.id)
      total_replacements += rewritten.replacements
      updated_notes.push(
        @graph.Note::with_folder(
          note.id,
          note.title,
          rewritten.content,
          note.folder,
        ),
      )
    } else {
      updated_notes.push(note)
    }
  }

  Ok({
    "ok": true,
    "error": @json.null,
    "updated_count": updated_ids.length(),
    "total_replacements": total_replacements,
    "updated_ids": strings_to_json(updated_ids),
    "notes": notes_to_json(updated_notes),
  })
}

///|
/// Safely rewrite `[[old_title]]` and `[[old_title|alias]]` across all notes
/// in a vault while skipping code blocks, inline code spans and frontmatter.
#export_name("rename_note_links_json")
pub fn rename_note_links_json(request_json : String) -> String {
  match rename_note_links_request(request_json) {
    Ok(payload) => payload.stringify()
    Err(message) => failure_response(message).stringify()
  }
}
