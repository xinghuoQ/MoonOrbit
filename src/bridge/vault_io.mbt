///|
const VAULT_BACKUP_FORMAT : String = "moonorbit-vault"

///|
const VAULT_BACKUP_VERSION : Int32 = 1

///|
const DEFAULT_IMPORT_TITLE : String = "未命名笔记"

///|
fn notes_to_json(notes : Array[@graph.Note]) -> Json {
  let items : Array[Json] = []
  for note in notes {
    items.push({
      "id": note.id,
      "title": note.title,
      "content": note.content,
      "folder": note.folder,
    })
  }
  Json::array(items)
}

///|
fn decode_trimmed_folders(value : Json?) -> Result[Array[String], String] {
  match value {
    None => Ok([])
    Some(Array(items)) => {
      let folders : Array[String] = []
      for i, item in items {
        match item {
          String(raw) => {
            let name = raw.trim().to_owned()
            if name != "" && !contains_string(folders, name) {
              folders.push(name)
            }
          }
          _ => return Err("\"folders\"[" + i.to_string() + "] must be a string")
        }
      }
      Ok(folders)
    }
    Some(_) => Err("field \"folders\" must be an array")
  }
}

///|
fn next_unique_id(base : String, used : Map[String, Bool]) -> String {
  let prefix = if base == "" { "note" } else { base }
  let mut seq = if base == "" { 1 } else { 2 }
  let mut candidate = prefix + "-" + seq.to_string()
  while used.contains(candidate) {
    seq += 1
    candidate = prefix + "-" + seq.to_string()
  }
  candidate
}

///|
fn export_vault(request_json : String) -> Result[Json, String] {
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
  let notes = match decode_notes(note_items) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let extra_folders = match decode_trimmed_folders(request.get("folders")) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let requested_active = match optional_string(request, "active_id", "") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let store = @graph.NoteStore::from_notes(notes)
  let insights = store.vault_insights()
  let folders = merged_folders(notes, extra_folders)
  let active_json : Json = if requested_active != "" &&
    store.get_note(requested_active) is Some(_) {
    Json::string(requested_active)
  } else if notes.length() > 0 {
    Json::string(notes[0].id)
  } else {
    @json.null
  }
  Ok({
    "ok": true,
    "error": @json.null,
    "backup": {
      "format": VAULT_BACKUP_FORMAT,
      "version": VAULT_BACKUP_VERSION,
      "active_id": active_json,
      "folders": strings_to_json(folders),
      "notes": notes_to_json(notes),
      "stats": {
        "note_count": insights.note_count,
        "folder_count": folders.length(),
        "tag_count": insights.tag_count,
        "link_count": insights.link_count,
        "unresolved_count": insights.unresolved_count,
        "orphan_count": insights.orphan_count,
      },
    },
  })
}

///|
/// Build a versioned, self-describing vault backup JSON payload.
#export_name("export_vault_json")
pub fn export_vault_json(request_json : String) -> String {
  match export_vault(request_json) {
    Ok(payload) => payload.stringify()
    Err(message) => failure_response(message).stringify()
  }
}

///|
fn import_vault(request_json : String) -> Result[Json, String] {
  let root = @json.parse(request_json) catch {
    (error : @json.ParseError) =>
      return Err("invalid JSON: " + error.to_string())
  }
  let (note_items, extra_folders, requested_active) = match root {
    Array(items) => (items, [], "")
    Object(obj) => {
      match obj.get("format") {
        None => ()
        Some(String(fmt)) =>
          if fmt != VAULT_BACKUP_FORMAT {
            return Err("unsupported vault format: " + fmt)
          }
        Some(_) => return Err("field \"format\" must be a string")
      }
      match obj.get("version") {
        None => ()
        Some(Number(ver, ..)) =>
          if ver != VAULT_BACKUP_VERSION.to_double() {
            return Err("unsupported vault version: " + ver.to_int().to_string())
          }
        Some(_) => return Err("field \"version\" must be a number")
      }
      let items = match obj.get("notes") {
        Some(Array(items)) => items
        Some(_) => return Err("field \"notes\" must be an array")
        None => return Err("missing required field \"notes\"")
      }
      let folders = match decode_trimmed_folders(obj.get("folders")) {
        Ok(value) => value
        Err(message) => return Err(message)
      }
      let active = match obj.get("active_id") {
        None | Some(Null) => ""
        Some(String(value)) => value.trim().to_owned()
        Some(_) => return Err("field \"active_id\" must be a string")
      }
      (items, folders, active)
    }
    _ => return Err("vault payload must be a JSON object or an array of notes")
  }

  if note_items.is_empty() {
    return Err("vault backup contains no notes")
  }

  let notes : Array[@graph.Note] = []
  let used_ids : Map[String, Bool] = Map([])
  let mut renamed_ids = 0

  for i, item in note_items {
    let path = "\"notes\"[" + i.to_string() + "]"
    let note_obj = match item {
      Object(obj) => obj
      _ => return Err(path + " must be an object")
    }
    let raw_id = match optional_string(note_obj, "id", "") {
      Ok(value) => value.trim().to_owned()
      Err(message) => return Err(path + " " + message)
    }
    let raw_title = match required_string(note_obj, "title") {
      Ok(value) => value.trim().to_owned()
      Err(message) => return Err(path + " " + message)
    }
    let content = match required_string(note_obj, "content") {
      Ok(value) => value
      Err(message) => return Err(path + " " + message)
    }
    let folder = match optional_string(note_obj, "folder", "") {
      Ok(value) => value.trim().to_owned()
      Err(message) => return Err(path + " " + message)
    }
    let id = if raw_id == "" || used_ids.contains(raw_id) {
      renamed_ids += 1
      next_unique_id(raw_id, used_ids)
    } else {
      raw_id
    }
    used_ids[id] = true
    let title = if raw_title == "" { DEFAULT_IMPORT_TITLE } else { raw_title }
    notes.push(@graph.Note::with_folder(id, title, content, folder))
  }

  let folders = merged_folders(notes, extra_folders)
  let store = @graph.NoteStore::from_notes(notes)
  let insights = store.vault_insights()
  let active_id = if requested_active != "" &&
    used_ids.contains(requested_active) {
    requested_active
  } else {
    notes[0].id
  }

  Ok({
    "ok": true,
    "error": @json.null,
    "notes": notes_to_json(notes),
    "folders": strings_to_json(folders),
    "active_id": active_id,
    "summary": {
      "note_count": notes.length(),
      "folder_count": folders.length(),
      "renamed_ids": renamed_ids,
      "tag_count": insights.tag_count,
      "link_count": insights.link_count,
    },
  })
}

///|
/// Validate and normalize a vault backup JSON payload (either a versioned
/// `moonorbit-vault` object or a raw note array) for safe import.
#export_name("import_vault_json")
pub fn import_vault_json(request_json : String) -> String {
  match import_vault(request_json) {
    Ok(payload) => payload.stringify()
    Err(message) => failure_response(message).stringify()
  }
}

///|
fn suggest_links(request_json : String) -> Result[Json, String] {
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
  let notes = match decode_notes(note_items) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let query = match optional_string(request, "query", "") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let exclude_id = match optional_string(request, "exclude_id", "") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let limit = match optional_number(request, "limit", 8.0) {
    Ok(value) => value.to_int()
    Err(message) => return Err(message)
  }
  let store = @graph.NoteStore::from_notes(notes)
  let suggestions = store.suggest_link_targets(query, exclude_id~, limit~)
  Ok({
    "ok": true,
    "error": @json.null,
    "suggestions": @json.ToJson::to_json(suggestions),
  })
}

///|
/// Rank wikilink autocomplete candidates across titles, frontmatter aliases,
/// folders and existing unresolved ghost links.
#export_name("suggest_links_json")
pub fn suggest_links_json(request_json : String) -> String {
  match suggest_links(request_json) {
    Ok(payload) => payload.stringify()
    Err(message) => failure_response(message).stringify()
  }
}

///|
fn compute_vault_insights(request_json : String) -> Result[Json, String] {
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
  let notes = match decode_notes(note_items) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let top_limit = match optional_number(request, "top_limit", 5.0) {
    Ok(value) => value.to_int()
    Err(message) => return Err(message)
  }
  let store = @graph.NoteStore::from_notes(notes)
  let insights = store.vault_insights(top_limit~)
  Ok({
    "ok": true,
    "error": @json.null,
    "insights": @json.ToJson::to_json(insights),
  })
}

///|
/// Compute structured vault health and graph analytics as JSON.
#export_name("vault_insights_json")
pub fn vault_insights_json(request_json : String) -> String {
  match compute_vault_insights(request_json) {
    Ok(payload) => payload.stringify()
    Err(message) => failure_response(message).stringify()
  }
}
