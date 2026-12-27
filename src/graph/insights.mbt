///|
/// A ranked wikilink autocomplete candidate returned by `suggest_link_targets`.
///
/// `insert_text` can be inserted directly inside `[[...]]`; when a matched
/// frontmatter alias is shadowed by another note's title or id, `insert_text`
/// automatically falls back to `title|alias`.
#derive(ToJson)
pub struct LinkSuggestion {
  id : String
  title : String
  folder : String
  exists : Bool
  insert_text : String
  matched_alias : String?
  match_in : String
  score : Int32
  title_segments : Array[SearchSegment]
  alias_segments : Array[SearchSegment]
}

///|
/// Lightweight `{id, title, folder}` reference to a note in vault analytics.
#derive(ToJson)
pub struct NoteSummary {
  id : String
  title : String
  folder : String
}

///|
/// A connected note ranked by link degree in `VaultInsights::top_hubs`.
#derive(ToJson)
pub struct HubNote {
  id : String
  title : String
  folder : String
  degree : Int32
  in_degree : Int32
  out_degree : Int32
}

///|
/// Frequency of a distinct tag across the vault.
#derive(ToJson)
pub struct TagStat {
  tag : String
  count : Int32
}

///|
/// Vault-wide link health, connectivity and content totals returned by
/// `NoteStore::vault_insights`.
#derive(ToJson)
pub struct VaultInsights {
  note_count : Int32
  folder_count : Int32
  tag_count : Int32
  link_count : Int32
  resolved_link_count : Int32
  unresolved_count : Int32
  orphan_count : Int32
  total_words : Int32
  total_chars : Int32
  total_headings : Int32
  top_hubs : Array[HubNote]
  orphans : Array[NoteSummary]
  unresolved_targets : Array[String]
  top_tags : Array[TagStat]
}

///|
fn match_tier(
  haystack : String,
  needle : String,
  exact : Int32,
  prefix : Int32,
  contains : Int32,
) -> Int32 {
  let folded = haystack.to_lower()
  if folded == needle {
    exact
  } else if folded.has_prefix(needle) {
    prefix
  } else if folded.contains(needle) {
    contains
  } else {
    0
  }
}

///|
fn degree_maps(self : NoteStore) -> (Map[String, Int32], Map[String, Int32]) {
  let incoming : Map[String, Int32] = Map([])
  let outgoing : Map[String, Int32] = Map([])
  for link in self.links {
    outgoing[link.source] = outgoing.get(link.source).unwrap_or(0) + 1
    incoming[link.target] = incoming.get(link.target).unwrap_or(0) + 1
  }
  (incoming, outgoing)
}

///|
/// Suggest wikilink targets matching `query`, considering titles, frontmatter
/// aliases, folders, ids and existing unresolved ghost targets.
pub fn NoteStore::suggest_link_targets(
  self : NoteStore,
  query : String,
  exclude_id~ : String = "",
  limit~ : Int32 = 8,
) -> Array[LinkSuggestion] {
  let cap = limit.clamp(min=1, max=50)
  let needle = query.trim().to_lower().to_owned()
  let (incoming, outgoing) = degree_maps(self)
  let ranked : Array[(LinkSuggestion, Int32)] = []

  for i, note in self.notes {
    if exclude_id != "" && note.id == exclude_id {
      continue
    }
    let deg = incoming.get(note.id).unwrap_or(0) +
      outgoing.get(note.id).unwrap_or(0)
    if needle == "" {
      ranked.push(
        (
          {
            id: note.id,
            title: note.title,
            folder: note.folder,
            exists: true,
            insert_text: note.title,
            matched_alias: None,
            match_in: "recent",
            score: 10,
            title_segments: segments(note.title, ""),
            alias_segments: [],
          },
          deg,
        ),
      )
      continue
    }

    let mut best_score = match_tier(note.title, needle, 200, 160, 120)
    let mut match_in = if best_score > 0 { "title" } else { "" }
    let mut matched_alias : String? = None
    let mut insert_text = note.title

    if i < self.aliases.length() {
      for alternate in self.aliases[i] {
        let alias_score = match_tier(alternate, needle, 150, 130, 100)
        if alias_score > best_score {
          best_score = alias_score
          match_in = "alias"
          matched_alias = Some(alternate)
          insert_text = if self.resolve_target(alternate) == Some(note.id) {
            alternate
          } else {
            note.title + "|" + alternate
          }
        }
      }
    }

    if best_score == 0 &&
      note.folder != "" &&
      note.folder.to_lower().contains(needle) {
      best_score = 60
      match_in = "folder"
    }
    if best_score == 0 && note.id.to_lower().contains(needle) {
      best_score = 55
      match_in = "id"
    }

    if best_score > 0 {
      let alias_segs = match matched_alias {
        Some(alias_name) => segments(alias_name, needle)
        None => []
      }
      ranked.push(
        (
          {
            id: note.id,
            title: note.title,
            folder: note.folder,
            exists: true,
            insert_text,
            matched_alias,
            match_in,
            score: best_score,
            title_segments: segments(note.title, needle),
            alias_segments: alias_segs,
          },
          deg,
        ),
      )
    }
  }

  let seen_ghosts : Map[String, Bool] = Map([])
  for link in self.links {
    if !link.is_ghost || seen_ghosts.contains(link.target) {
      continue
    }
    seen_ghosts[link.target] = true
    let deg = incoming.get(link.target).unwrap_or(0)
    let score = if needle == "" {
      5
    } else {
      match_tier(link.label, needle, 90, 70, 50)
    }
    if score > 0 {
      ranked.push(
        (
          {
            id: link.target,
            title: link.label,
            folder: "",
            exists: false,
            insert_text: link.label,
            matched_alias: None,
            match_in: "ghost",
            score,
            title_segments: segments(link.label, needle),
            alias_segments: [],
          },
          deg,
        ),
      )
    }
  }

  ranked.sort_by((a, b) => {
    let (sa, da) = a
    let (sb, db) = b
    if sa.score != sb.score {
      sb.score - sa.score
    } else if da != db {
      db - da
    } else {
      compare_string(sa.id, sb.id)
    }
  })

  let result : Array[LinkSuggestion] = []
  let mut k = 0
  while k < ranked.length() && k < cap {
    result.push(ranked[k].0)
    k += 1
  }
  result
}

///|
/// Compute structural and content health analytics for the entire vault.
pub fn NoteStore::vault_insights(
  self : NoteStore,
  top_limit~ : Int32 = 5,
) -> VaultInsights {
  let cap = top_limit.clamp(min=1, max=50)
  let (incoming, outgoing) = degree_maps(self)
  let mut resolved_link_count = 0
  for link in self.links {
    if !link.is_ghost {
      resolved_link_count += 1
    }
  }
  let unresolved_targets = self.get_unresolved_links()
  let hubs : Array[HubNote] = []
  let orphans : Array[NoteSummary] = []
  let mut total_words = 0
  let mut total_chars = 0
  let mut total_headings = 0

  for i, note in self.notes {
    if i < self.stats.length() {
      total_words += self.stats[i].words
      total_chars += self.stats[i].chars
      total_headings += self.stats[i].heading_count
    }
    let in_degree = incoming.get(note.id).unwrap_or(0)
    let out_degree = outgoing.get(note.id).unwrap_or(0)
    let degree = in_degree + out_degree
    if degree == 0 {
      orphans.push({ id: note.id, title: note.title, folder: note.folder, })
    } else {
      hubs.push({
        id: note.id,
        title: note.title,
        folder: note.folder,
        degree,
        in_degree,
        out_degree,
      })
    }
  }

  hubs.sort_by((a, b) => {
    if a.degree != b.degree {
      b.degree - a.degree
    } else if a.in_degree != b.in_degree {
      b.in_degree - a.in_degree
    } else {
      compare_string(a.id, b.id)
    }
  })
  orphans.sort_by((a, b) => compare_string(a.id, b.id))

  let top_hubs : Array[HubNote] = []
  let mut hi = 0
  while hi < hubs.length() && hi < cap {
    top_hubs.push(hubs[hi])
    hi += 1
  }

  let tags = self.list_tags()
  let tag_stats : Array[TagStat] = []
  for tag in tags {
    tag_stats.push({ tag, count: self.get_notes_by_tag(tag).length(), })
  }
  tag_stats.sort_by((a, b) => {
    if a.count != b.count {
      b.count - a.count
    } else {
      compare_string(a.tag, b.tag)
    }
  })
  let top_tags : Array[TagStat] = []
  let mut ti = 0
  while ti < tag_stats.length() && ti < cap {
    top_tags.push(tag_stats[ti])
    ti += 1
  }

  {
    note_count: self.notes.length(),
    folder_count: self.list_folders().length(),
    tag_count: tags.length(),
    link_count: self.links.length(),
    resolved_link_count,
    unresolved_count: unresolved_targets.length(),
    orphan_count: orphans.length(),
    total_words,
    total_chars,
    total_headings,
    top_hubs,
    orphans,
    unresolved_targets,
    top_tags,
  }
}
