///|
test "outline uses heading nodes including nested and setext headings" {
  let p = parse_markdown(
    "# A\n\nB\n---\n\n> [!NOTE]-\n> ### C\n\n- #### D\n\n##### E\n\n###### F",
  )
  assert_eq(p.headings.length(), 6)
  for i, h in p.headings {
    assert_eq(h.level, i + 1)
    assert_true(
      p.html.contains("<h" + h.level.to_string() + " id=\"" + h.id + "\">"),
    )
  }
  assert_eq(p.stats.heading_count, 6)
}

///|
test "outline captures formatted display text including wikilink aliases" {
  let p = parse_markdown(
    "# **Bold** & [link](https://example.test) [[Page|月轨]] ~~old~~ \u{60}<a>\u{60} [^n]\n\n[^n]: note",
  )
  assert_eq(p.headings[0].text, "Bold & link 月轨 old <a>")
  assert_eq(p.headings[0].id, "bold-link-月轨-old-a")
  assert_eq(p.links.length(), 1)
  assert_false(p.html.contains("fnref-1-2"))
}

///|
test "slug collision handling is stable even with numbered titles" {
  let input = "# Overview\n## overview\n# Overview 2\n# Overview\n# !!!\n# ???\n# 2026 月轨"
  let p = parse_markdown(input)
  let ids = p.headings.map(h => h.id)
  assert_eq(
    join_strings(ids, ","),
    "overview,overview-2,overview-2-2,overview-3,section,section-2,2026-月轨",
  )
  assert_eq(
    join_strings(parse_markdown(input).headings.map(h => h.id), ","),
    join_strings(ids, ","),
  )
}

///|
test "slug does not interpolate markup or collide with footnote ids" {
  let p = parse_markdown("# fn-1\n# \" onclick=\"bad\n\nx[^a]\n\n[^a]: text")
  assert_eq(p.headings[0].id, "section-fn-1")
  assert_eq(p.headings[1].id, "onclick-bad")
  assert_false(p.html.contains("id=\"\" onclick"))
}

///|
test "code blocks and metadata are excluded from outline" {
  let p = parse_markdown(
    "---\ntitle: Hidden\n# metadata\n---\n~~~\n# code\n~~~\n\n    # indented\n\n# Visible",
  )
  assert_eq(p.headings.length(), 1)
  assert_eq(p.headings[0].text, "Visible")
}

///|
test "all CommonMark levels remain unanchored" {
  for level = 1; level <= 6; level = level + 1 {
    let tag = "h" + level.to_string()
    assert_eq(
      render_commonmark("#".repeat(level) + " Title"),
      "<" + tag + ">Title</" + tag + ">\n",
    )
  }
}

///|
test "stats count Unicode characters and visible mixed words excluding frontmatter" {
  let p = parse_markdown(
    "---\ntitle: Ignore this\ntags: [extra]\n---\n# 月轨\n\n**MoonBit** 2026 中文🙂",
  )
  assert_eq(p.stats.words, 6)
  assert_eq(
    p.stats.chars,
    "月轨\nMoonBit 2026 中文🙂".to_array().length(),
  )
  assert_eq(p.stats.heading_count, 1)
  assert_eq(p.stats.reading_minutes, 1)
}

///|
test "reading time rounds up and distinguishes empty documents" {
  for text in ["", "   ", "---\ntitle: Empty\n..."] {
    let stats = parse_markdown(text).stats
    assert_eq(stats.chars, 0)
    assert_eq(stats.words, 0)
    assert_eq(stats.reading_minutes, 0)
  }
  assert_eq(parse_markdown("🙂").stats.reading_minutes, 1)
  assert_eq(parse_markdown("字".repeat(300)).stats.reading_minutes, 1)
  assert_eq(parse_markdown("字".repeat(301)).stats.reading_minutes, 2)
  assert_eq(parse_markdown("word ".repeat(601)).stats.reading_minutes, 3)
}

///|
test "footnote text counts once and is separated from the paragraph" {
  let p = parse_markdown("word[^x][^x]\n\n[^x]: more")
  assert_eq(p.stats.words, 2)
  assert_eq(parse_markdown("---").stats.reading_minutes, 1)
}
