///|
fn segment_text(parts : Array[SearchSegment]) -> String {
  join_strings(parts.map(p => p.text), "")
}

///|
test "ranked hits order title then content then folder and break ties by id" {
  let store = NoteStore::from_notes([
    Note::with_folder("f", "Other", "", "Moon"),
    Note::new("z", "Z", "MOON"),
    Note::new("a", "A", "moon"),
    Note::new("t", "A Moon", ""),
  ])
  let matches = store.search_notes(" moon ")
  let ranked = rank_matches(matches, " moon ", "")
  assert_eq(note_ids_text(matches), "f,z,a,t")
  assert_eq(join_strings(ranked.map(r => r.id), ","), "t,a,z,f")
  assert_eq(
    join_strings(ranked.map(r => r.match_in), ","),
    "title,content,content,folder",
  )
  assert_true(ranked[0].score > ranked[1].score)
  assert_true(ranked[2].score > ranked[3].score)
  assert_true(ranked[3].snippets[0].matched)
}

///|
test "case insensitive segments preserve original text and adjacent matches" {
  let text = "🙂月MoonMOON中moon!"
  let r = rank_matches([Note::new("a", "Moon 月 moon", text)], "MoOn", "")[0]
  assert_eq(segment_text(r.title_segments), "Moon 月 moon")
  assert_eq(segment_text(r.excerpt_segments), text)
  let hits = r.excerpt_segments.filter(p => p.matched)
  assert_eq(join_strings(hits.map(p => p.text), ","), "Moon,MOON,moon")
  assert_eq(segments("aaa", "aa").length(), 2)
}

///|
test "excerpt never cuts through emoji on either side of a Chinese match" {
  let left = "🙂" + "甲".repeat(35)
  let right = "乙".repeat(83) + "🙂"
  let text = "prefix" + left + "月轨" + right + "suffix"
  let r = rank_matches([Note::new("a", "title", text)], "月轨", "")[0]
  assert_eq(
    segment_text(r.excerpt_segments),
    "…" + left + "月轨" + right + "…",
  )
  assert_eq(segment_text(r.excerpt_segments.filter(p => p.matched)), "月轨")
}

///|
test "edge hits and long needles are never truncated" {
  let long = "月".repeat(160)
  assert_eq(segment_text(excerpt(long, long, Some(0))), long)
  assert_eq(
    segment_text(excerpt("a".repeat(100) + "b", "b", Some(100))),
    "…" + "a".repeat(36) + "b",
  )
  assert_eq(
    segment_text(excerpt("b" + "a".repeat(100), "b", Some(0))),
    "b" + "a".repeat(84) + "…",
  )
}

///|
test "tag-only and unfiltered results contain no empty highlights" {
  let notes = [Note::new("a", "A", "#work")]
  let hit = rank_matches(notes, "", "#work")[0]
  assert_eq(hit.match_in, "tag")
  assert_false(hit.title_segments[0].matched)
  assert_false(hit.excerpt_segments[0].matched)
  assert_eq(rank_matches(notes, "", "")[0].match_in, "all")
  assert_true(segments("", "").is_empty())
}

///|
test "bulk loading preserves upsert semantics for duplicate ids" {
  let store = NoteStore::from_notes([
    Note::new("a", "A", "#old"),
    Note::new("b", "B", "[[New]]"),
    Note::new("a", "New", "#latest"),
  ])
  assert_eq(note_ids_text(store.list_notes()), "a,b")
  assert_eq(join_strings(store.list_tags(), ","), "latest")
  assert_eq(store.get_outgoing_links("b")[0], "a")
}
