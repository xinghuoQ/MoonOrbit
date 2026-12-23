///|
test "BOM metadata merges tags with body without parsing metadata links" {
  let p = parse_markdown(
    "\u{FEFF}---\r\ntitle: '[[Hidden]]'\r\ntags: [a, \"#b\", a]\r\naliases:\r\n  - One\r\n  - Two\r\n...\r\n#b #c",
  )
  assert_true(p.html.has_prefix("<div class=\"frontmatter-meta\">"))
  assert_false(p.html.contains("<hr"))
  assert_eq(join_strings(p.tags, ","), "a,b,c")
  assert_eq(join_strings(p.aliases, ","), "One,Two")
  assert_eq(p.links.length(), 0)
}

///|
test "metadata list tags and quoted flow aliases" {
  let p = parse_markdown(
    "---\ntags:\n- #项目\n- docs/guide\naliases: ['A, B', C]\nstatus: draft\n---\nBody",
  )
  assert_eq(join_strings(p.tags, ","), "项目,docs/guide")
  assert_eq(join_strings(p.aliases, "|"), "A, B|C")
  assert_true(p.html.contains("<b>status</b> draft"))
  assert_true(p.html.contains("</div><p>Body</p>"))
}

///|
test "unclosed metadata falls back to normal Markdown" {
  let p = parse_markdown("---\ntags: [secret]\n# Heading")
  assert_true(p.html.contains("<hr />"))
  assert_false(p.html.contains("frontmatter"))
  assert_true(p.tags.is_empty())
}

///|
test "metadata is limited to the first line" {
  for
    input in [
      "\n---\ntags: [a]\n---", "p\n---\ntags: [a]\n---", "> ---\n> tags: [a]\n> ---",
    ] {
    let p = parse_markdown(input)
    assert_false(p.html.contains("frontmatter"))
    assert_true(p.tags.is_empty())
  }
}

///|
test "metadata escapes keys values and attributes" {
  let p = parse_markdown(
    "---\n<x>: <img src=x onerror=\"bad\"> &\ntags: [<bad>]\n---",
  )
  assert_true(p.html.contains("&lt;x&gt;"))
  assert_true(p.html.contains("&quot;bad&quot;&gt; &amp;"))
  assert_false(p.html.contains("<img"))
  assert_false(p.html.contains("<bad>"))
}

///|
test "footnotes follow first reference order with independent returns" {
  let p = parse_markdown("B[^b] A[^a] B[^b]\n\n[^a]: first\n[^b]: second")
  assert_true(
    p.html.contains("<section class=\"footnotes\"><ol><li id=\"fn-1\">second"),
  )
  assert_true(p.html.contains("id=\"fn-2\">first"))
  assert_true(p.html.contains("id=\"fnref-1-2\" href=\"#fn-1\">1</a>"))
  assert_true(p.html.contains("href=\"#fnref-1-2\""))
  assert_true(p.html.contains("↩"))
}

///|
test "footnote continuation with markup and wikilinks" {
  let p = parse_markdown(
    "Text[^注]\n[^注]: **bold**\n    [[Target]] #tag\n\nEnd",
  )
  assert_true(p.html.contains("<strong>bold</strong>"))
  assert_eq(p.links[0].target, "Target")
  assert_eq(p.tags[0], "tag")
  assert_true(p.html.contains("<p>End</p>"))
}

///|
test "footnote references stay literal in code and raw HTML" {
  for
    sample in [
      "~~~\n[^x]\n~~~",
      "    [^x]",
      "text " + "\u{60}[^x]\u{60}",
      "<div>\n[^x]\n</div>",
      "a <span title=\"[^x]\"><em>[^x]</em></span>",
      "a <!-- [^x] -->",
    ] {
    let p = parse_markdown(sample + "\n\n[^x]: hidden")
    assert_true(p.html.contains("[^x]"))
    assert_false(p.html.contains("footnote"))
    assert_false(p.html.contains("hidden"))
  }
}

///|
test "code and HTML cannot define footnotes" {
  for
    sample in [
      "~~~\n[^x]: fake\n~~~", "    [^x]: fake", "<div>\n[^x]: fake\n</div>",
    ] {
    let p = parse_markdown(sample + "\n\nText[^x]")
    assert_false(p.html.contains("footnote"))
  }
}

///|
test "unused definitions and unresolved references" {
  let p = parse_markdown("A[^missing]\n\n[^x]: [[Unused]]")
  assert_eq(p.html, "<p>A[^missing]</p>")
  assert_true(p.links.is_empty())
}

///|
test "footnote identifiers never include source text" {
  let p = parse_markdown("A[^x\"<bad>]\n\n[^x\"<bad>]: text")
  assert_true(p.html.contains("id=\"fn-1\""))
  assert_false(p.html.contains("<bad>"))
}

///|
test "cyclic footnotes terminate and first definition wins" {
  let p = parse_markdown(
    "a[^a]\n\n[^a]: see [^b]\n[^a]: duplicate\n[^b]: see [^a]",
  )
  assert_false(p.html.contains("duplicate"))
  assert_true(p.html.contains("href=\"#fnref-1-2\""))
  assert_true(p.html.contains("id=\"fn-2\""))
}

///|
test "callout types are case insensitive" {
  for kind in ["NOTE", "tip", "Important", "WARNING", "CaUtIoN"] {
    let p = parse_markdown("> [!" + kind + "]\n> body")
    assert_true(
      p.html.has_prefix(
        "<div class=\"callout callout-" + kind.to_lower() + "\">",
      ),
    )
    assert_true(p.html.contains("<p>body</p>"))
  }
}

///|
test "callout titles are escaped and folding respects markers" {
  let open = parse_markdown("> [!TIP]+ 最佳实践 <x> & \"q\"\n> **yes**")
  assert_true(
    open.html.has_prefix(
      "<details class=\"callout callout-tip\" open><summary class=\"callout-title\">最佳实践 &lt;x&gt; &amp; &quot;q&quot;</summary>",
    ),
  )
  assert_true(open.html.contains("<strong>yes</strong>"))
  let closed = parse_markdown("> [!NOTE]-\n> body")
  assert_true(
    closed.html.has_prefix("<details class=\"callout callout-note\"><summary"),
  )
  assert_true(closed.html.contains(">Note</summary>"))
}

///|
test "nested callouts retain tasks wikilinks and footnotes" {
  let p = parse_markdown(
    "> [!TIP]\n> > [!NOTE]\n> > - [x] [[Goal]] [^x]\n\n[^x]: ok",
  )
  assert_true(p.html.contains("callout-note"))
  assert_true(p.html.contains("checkbox"))
  assert_eq(p.links[0].target, "Goal")
  assert_true(p.html.contains("footnote-ref"))
}

///|
test "ordinary and unknown quotes remain quotes" {
  assert_eq(
    parse_markdown("> text [!TIP]").html,
    "<blockquote>text [!TIP]</blockquote>",
  )
  assert_eq(
    parse_markdown("> [!OTHER]").html,
    "<blockquote>[!OTHER]</blockquote>",
  )
}

///|
test "CommonMark has no metadata footnotes or callouts" {
  assert_eq(
    render_commonmark("---\ntitle: Doc\n---"),
    "<hr />\n<h2>title: Doc</h2>\n",
  )
  assert_eq(
    render_commonmark("> [!TIP]+ Test"),
    "<blockquote>\n<p>[!TIP]+ Test</p>\n</blockquote>\n",
  )
  assert_eq(
    render_commonmark("A[^x]\n\n[^x]: /url"),
    "<p>A<a href=\"/url\">^x</a></p>\n",
  )
}
