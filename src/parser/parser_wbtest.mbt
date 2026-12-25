///|
test "parser smoke" {
  assert_eq(parser_status(), "parser: ready")
}

// ---------------------------------------------------------------------------
// Empty and boundary inputs
// ---------------------------------------------------------------------------

///|
test "empty input produces empty result" {
  let result = parse_markdown("")
  assert_eq(result.html, "")
  assert_eq(result.links.length(), 0)
  assert_eq(result.tags.length(), 0)
}

///|
test "whitespace-only input produces empty html" {
  let result = parse_markdown("   \n\t\n  ")
  assert_eq(result.html, "")
  assert_eq(result.links.length(), 0)
  assert_eq(result.tags.length(), 0)
}

// ---------------------------------------------------------------------------
// Headings
// ---------------------------------------------------------------------------

///|
test "renders h1" {
  let result = parse_markdown("# Title")
  assert_eq(result.html, "<h1 id=\"title\">Title</h1>")
}

///|
test "renders h2 through h6" {
  let result = parse_markdown(
    "## Two\n### Three\n#### Four\n##### Five\n###### Six",
  )
  assert_eq(
    result.html,
    "<h2 id=\"two\">Two</h2>\n<h3 id=\"three\">Three</h3>\n<h4 id=\"four\">Four</h4>\n<h5 id=\"five\">Five</h5>\n<h6 id=\"six\">Six</h6>",
  )
}

///|
test "heading supports bold and collects tags" {
  let result = parse_markdown("# **Bold** #work")
  assert_eq(
    result.html,
    "<h1 id=\"bold-work\"><strong>Bold</strong> #work</h1>",
  )
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "work")
}

///|
test "heading level marker is not a tag" {
  let result = parse_markdown("# Title")
  assert_eq(result.tags.length(), 0)
}

// ---------------------------------------------------------------------------
// Paragraphs and inline formatting
// ---------------------------------------------------------------------------

///|
test "renders paragraph" {
  let result = parse_markdown("Hello world")
  assert_eq(result.html, "<p>Hello world</p>")
}

///|
test "joins paragraph soft line breaks with a space" {
  let result = parse_markdown("line one\nline two")
  assert_eq(result.html, "<p>line one line two</p>")
}

///|
test "renders bold" {
  let result = parse_markdown("**bold**")
  assert_eq(result.html, "<p><strong>bold</strong></p>")
}

///|
test "renders italic" {
  let result = parse_markdown("*italic*")
  assert_eq(result.html, "<p><em>italic</em></p>")
}

///|
test "renders italic nested inside bold" {
  let result = parse_markdown("**a *b* c**")
  assert_eq(result.html, "<p><strong>a <em>b</em> c</strong></p>")
}

///|
test "renders bold nested inside italic" {
  let result = parse_markdown("*a **b** c*")
  assert_eq(result.html, "<p><em>a <strong>b</strong> c</em></p>")
}

///|
test "escapes plain html special characters" {
  let result = parse_markdown("a < b & c > d")
  assert_eq(result.html, "<p>a &lt; b &amp; c &gt; d</p>")
}

// ---------------------------------------------------------------------------
// Lists and blockquotes
// ---------------------------------------------------------------------------

///|
test "renders unordered list with dash markers" {
  let result = parse_markdown("- one\n- two")
  assert_eq(result.html, "<ul><li>one</li><li>two</li></ul>")
}

///|
test "renders unordered list with star markers" {
  let result = parse_markdown("* a\n* b")
  assert_eq(result.html, "<ul><li>a</li><li>b</li></ul>")
}

///|
test "renders ordered list" {
  let result = parse_markdown("1. one\n2. two")
  assert_eq(result.html, "<ol><li>one</li><li>two</li></ol>")
}

///|
test "renders inline formatting inside list items" {
  let result = parse_markdown("- **bold** item")
  assert_eq(result.html, "<ul><li><strong>bold</strong> item</li></ul>")
}

///|
test "renders blockquote" {
  let result = parse_markdown("> quoted")
  assert_eq(result.html, "<blockquote>quoted</blockquote>")
}

///|
test "merges consecutive blockquote lines" {
  let result = parse_markdown("> first\n> second")
  assert_eq(result.html, "<blockquote>first second</blockquote>")
}

// ---------------------------------------------------------------------------
// Ordinary Markdown links
// ---------------------------------------------------------------------------

///|
test "renders markdown link" {
  let result = parse_markdown("[Example](https://example.com)")
  assert_eq(result.html, "<p><a href=\"https://example.com\">Example</a></p>")
}

///|
test "renders bold text inside markdown link label" {
  let result = parse_markdown("[**Bold**](https://example.com)")
  assert_eq(
    result.html,
    "<p><a href=\"https://example.com\"><strong>Bold</strong></a></p>",
  )
}

///|
test "does not extract tags from markdown link urls" {
  let result = parse_markdown("[x](https://example.com/#fragment)")
  assert_eq(result.tags.length(), 0)
  assert_eq(
    result.html,
    "<p><a href=\"https://example.com/#fragment\">x</a></p>",
  )
}

// ---------------------------------------------------------------------------
// Inline code
// ---------------------------------------------------------------------------

///|
test "inline code escapes html special characters" {
  let result = parse_markdown("`<b> & x`")
  assert_eq(result.html, "<p><code>&lt;b&gt; &amp; x</code></p>")
}

///|
test "inline code does not extract wikilinks" {
  let result = parse_markdown("`[[Nope]]`")
  assert_eq(result.links.length(), 0)
  assert_eq(result.html, "<p><code>[[Nope]]</code></p>")
}

///|
test "inline code does not extract tags" {
  let result = parse_markdown("`#code`")
  assert_eq(result.tags.length(), 0)
  assert_eq(result.html, "<p><code>#code</code></p>")
}

///|
test "inline code marker does not close surrounding bold" {
  let result = parse_markdown("**a `x**y` b**")
  assert_eq(result.html, "<p><strong>a <code>x**y</code> b</strong></p>")
}

// ---------------------------------------------------------------------------
// Fenced code blocks
// ---------------------------------------------------------------------------

///|
test "fenced code block escapes html special characters" {
  let result = parse_markdown("```\n<a> & b\n```")
  assert_eq(result.html, "<pre><code>&lt;a&gt; &amp; b</code></pre>")
}

///|
test "fenced code block does not extract wikilinks or tags" {
  let result = parse_markdown("```\n[[Nope]] #nope\n```")
  assert_eq(result.links.length(), 0)
  assert_eq(result.tags.length(), 0)
  assert_eq(result.html, "<pre><code>[[Nope]] #nope</code></pre>")
}

///|
test "fenced code block ignores language info" {
  let result = parse_markdown("```moonbit\nlet x = 1\n```")
  assert_eq(result.html, "<pre><code>let x = 1</code></pre>")
}

///|
test "fenced code block keeps internal newlines" {
  let result = parse_markdown("```\nline 1\nline 2\n```")
  assert_eq(result.html, "<pre><code>line 1\nline 2</code></pre>")
}

// ---------------------------------------------------------------------------
// CommonMark 0.31.2 code isolation
// ---------------------------------------------------------------------------

///|
test "tilde fenced code blocks isolate wikilinks and tags" {
  let result = parse_markdown("~~~md\n[[Nope]] #nope\n~~~\n\n[[Real]] #real")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Real")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "real")
  assert_true(result.html.contains("<pre><code>[[Nope]] #nope</code></pre>"))
  assert_false(result.html.contains("data-target=\"Nope\""))
}

///|
test "longer backtick fence is not closed by a shorter inner fence" {
  let markdown = "````\n" +
    "```\n" +
    "[[示例笔记]] #标签\n" +
    "```\n" +
    "````\n" +
    "[[真实笔记]] #真实标签"
  let result = parse_markdown(markdown)
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "真实笔记")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "真实标签")
  assert_eq(
    result.html,
    "<pre><code>```\n[[示例笔记]] #标签\n```</code></pre>\n<p><a class=\"wiki-link\" data-target=\"真实笔记\" href=\"#note/真实笔记\">真实笔记</a> #真实标签</p>",
  )
}

///|
test "longer tilde fence is not closed by a shorter inner fence" {
  let markdown = "~~~~\n" +
    "~~~\n" +
    "[[TildeNope]] #tn\n" +
    "~~~\n" +
    "~~~~\n" +
    "[[TildeReal]] #tr"
  let result = parse_markdown(markdown)
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "TildeReal")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "tr")
  assert_true(
    result.html.contains("<pre><code>~~~\n[[TildeNope]] #tn\n~~~</code></pre>"),
  )
}

///|
test "backtick fence info string containing a backtick is not a fence" {
  let result = parse_markdown("``` `lang`\n[[Visible]] #visible")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Visible")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "visible")
}

///|
test "closing fence must not carry trailing content" {
  let result = parse_markdown("```\n[[Nope]]\n``` extra\n[[After]] #after")
  assert_eq(result.links.length(), 0)
  assert_eq(result.tags.length(), 0)
  assert_true(result.html.contains("``` extra"))
}

///|
test "closing fence may be followed by trailing spaces" {
  let result = parse_markdown("```\n[[Nope]]\n```   \n[[After]] #after")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "After")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "after")
}

///|
test "four-space indented code at document start is isolated" {
  let result = parse_markdown("    [[配置项]] #标签\n\n[[真实]] #真实")
  assert_eq(
    result.html,
    "<pre><code>[[配置项]] #标签</code></pre>\n<p><a class=\"wiki-link\" data-target=\"真实\" href=\"#note/真实\">真实</a> #真实</p>",
  )
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "真实")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "真实")
}

///|
test "tab-indented code at document start is isolated" {
  let result = parse_markdown("\t[[Tabbed]] #tabbed\n\n[[Real]] #real")
  assert_true(
    result.html.contains("<pre><code>[[Tabbed]] #tabbed</code></pre>"),
  )
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Real")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "real")
}

///|
test "indented code does not interrupt an ongoing paragraph" {
  let result = parse_markdown("paragraph\n    [[Inline]] #inline")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Inline")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "inline")
  assert_true(result.html.contains("<p>paragraph <a class=\"wiki-link\""))
}

///|
test "multi-backtick inline code uses run-length pairing" {
  let result = parse_markdown(
    "``[[节点C]] #标签C`` and [[节点D]] #标签D",
  )
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "节点D")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "标签D")
  assert_true(result.html.contains("<code>[[节点C]] #标签C</code>"))
  assert_false(result.html.contains("data-target=\"节点C\""))
}

///|
test "double-backtick span may contain a single backtick" {
  let result = parse_markdown("``a ` [[Nope]] #nope`` [[Real]] #real")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Real")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "real")
  assert_true(result.html.contains("<code>a ` [[Nope]] #nope</code>"))
}

///|
test "single backtick is not closed by a longer run" {
  let result = parse_markdown("`a``b` [[Real]]")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Real")
  assert_true(result.html.contains("<code>a``b</code>"))
}

///|
test "unclosed backtick falls back to literal and links still extract" {
  let result = parse_markdown("`unclosed [[有效链接]] #有效标签")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "有效链接")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "有效标签")
  assert_true(result.html.contains("`unclosed"))
  assert_true(result.html.contains("data-target=\"有效链接\""))
}

///|
test "blockquote fence isolates links and extraction resumes after the fence" {
  let markdown = "> ```\n" +
    "> [[引用假节点]] #假标签\n" +
    "> ```\n" +
    "> [[真实节点]] #真实标签"
  let result = parse_markdown(markdown)
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "真实节点")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "真实标签")
  assert_true(
    result.html.contains(
      "<pre><code>[[引用假节点]] #假标签</code></pre>",
    ),
  )
  assert_false(result.html.contains("data-target=\"引用假节点\""))
}

///|
test "blockquote indented code isolates links" {
  let result = parse_markdown(
    ">     [[引用缩进假]] #假\n> [[引用真实]] #真",
  )
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "引用真实")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "真")
  assert_false(result.html.contains("data-target=\"引用缩进假\""))
}

///|
test "list item fence isolates links and sibling extraction resumes" {
  let markdown = "- ```\n" +
    "  [[列表假节点]] #假标签\n" +
    "  ```\n" +
    "- [[列表真节点]] #真标签"
  let result = parse_markdown(markdown)
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "列表真节点")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "真标签")
  assert_true(
    result.html.contains(
      "<pre><code>[[列表假节点]] #假标签</code></pre>",
    ),
  )
  assert_false(result.html.contains("data-target=\"列表假节点\""))
}

///|
test "list fence content that looks like a list marker stays in the code block" {
  let markdown = "- ```\n" +
    "  - [[FakeItem]] #fake\n" +
    "  ```\n" +
    "- [[RealItem]] #real"
  let result = parse_markdown(markdown)
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "RealItem")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "real")
  assert_true(
    result.html.contains("<pre><code>- [[FakeItem]] #fake</code></pre>"),
  )
  assert_false(result.html.contains("data-target=\"FakeItem\""))
}

///|
test "list item indented code isolates links" {
  let markdown = "- item\n" +
    "\n" +
    "      [[列表缩进假]] #假\n" +
    "- [[列表真实]] #真"
  let result = parse_markdown(markdown)
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "列表真实")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "真")
  assert_true(
    result.html.contains("<pre><code>[[列表缩进假]] #假</code></pre>"),
  )
  assert_false(result.html.contains("data-target=\"列表缩进假\""))
}

// ---------------------------------------------------------------------------
// Obsidian wikilinks
// ---------------------------------------------------------------------------

///|
test "renders simple wikilink" {
  let result = parse_markdown("See [[Note A]].")
  assert_eq(
    result.html,
    "<p>See <a class=\"wiki-link\" data-target=\"Note A\" href=\"#note/Note A\">Note A</a>.</p>",
  )
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Note A")
  assert_true(result.links[0].alias_text is None)
}

///|
test "renders wikilink with alias" {
  let result = parse_markdown("[[Target|Alias]]")
  assert_eq(
    result.html,
    "<p><a class=\"wiki-link\" data-target=\"Target\" href=\"#note/Target\">Alias</a></p>",
  )
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Target")
  assert_eq(result.links[0].alias_text, Some("Alias"))
}

///|
test "renders chinese wikilink" {
  let result = parse_markdown("[[中文笔记]]")
  assert_eq(
    result.html,
    "<p><a class=\"wiki-link\" data-target=\"中文笔记\" href=\"#note/中文笔记\">中文笔记</a></p>",
  )
  assert_eq(result.links[0].target, "中文笔记")
}

///|
test "trims spaces in chinese wikilink targets and aliases" {
  let result = parse_markdown("[[ 目标 笔记 | 显示 别名 ]]")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "目标 笔记")
  assert_eq(result.links[0].alias_text, Some("显示 别名"))
  assert_true(result.html.contains(">显示 别名</a>"))
}

///|
test "records wikilinks in document order" {
  let result = parse_markdown("[[Alpha]] then [[Beta]]")
  assert_eq(result.links.length(), 2)
  assert_eq(result.links[0].target, "Alpha")
  assert_eq(result.links[1].target, "Beta")
  assert_true(result.html.contains(">Alpha</a>"))
  assert_true(result.html.contains(">Beta</a>"))
}

///|
test "deduplicates repeated identical wikilinks" {
  let result = parse_markdown("[[Alpha]] and [[Alpha]]")
  assert_eq(result.links.length(), 1)
  assert_true(result.html.contains(">Alpha</a>"))
}

///|
test "keeps same target with different aliases" {
  let result = parse_markdown("[[Alpha|x]] [[Alpha|y]]")
  assert_eq(result.links.length(), 2)
}

///|
test "empty wikilink stays literal text" {
  let result = parse_markdown("[[]]")
  assert_eq(result.links.length(), 0)
  assert_eq(result.html, "<p>[[]]</p>")
}

///|
test "unclosed wikilink stays literal text" {
  let result = parse_markdown("[[oops")
  assert_eq(result.links.length(), 0)
  assert_eq(result.html, "<p>[[oops</p>")
}

///|
test "wikilink in list and blockquote is extracted" {
  let result = parse_markdown("- [[Alpha]]\n\n> [[Beta|B]]")
  assert_eq(result.links.length(), 2)
  assert_eq(result.links[0].target, "Alpha")
  assert_eq(result.links[1].target, "Beta")
  assert_true(result.html.contains("<ul><li>"))
  assert_true(result.html.contains("<blockquote>"))
}

// ---------------------------------------------------------------------------
// Obsidian tags
// ---------------------------------------------------------------------------

///|
test "extracts simple tag" {
  let result = parse_markdown("Hello #moonbit world")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "moonbit")
  assert_eq(result.html, "<p>Hello #moonbit world</p>")
}

///|
test "extracts nested tag" {
  let result = parse_markdown("#work/plan")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "work/plan")
}

///|
test "extracts chinese nested tag" {
  let result = parse_markdown("今天 #工作/计划 完成")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "工作/计划")
}

///|
test "deduplicates repeated tags" {
  let result = parse_markdown("#alpha #beta #alpha")
  assert_eq(result.tags.length(), 2)
  assert_eq(result.tags[0], "alpha")
  assert_eq(result.tags[1], "beta")
}

///|
test "csharp token is not a tag" {
  let result = parse_markdown("C# is a language")
  assert_eq(result.tags.length(), 0)
}

///|
test "bare hash is not a tag" {
  let result = parse_markdown("text #")
  assert_eq(result.tags.length(), 0)
}

///|
test "tag after punctuation is extracted" {
  let result = parse_markdown("文字：#标签。")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "标签")
  assert_eq(result.html, "<p>文字：#标签。</p>")
}

///|
test "tag inside wikilink is not extracted separately" {
  let result = parse_markdown("[[Note#Section]]")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Note#Section")
  assert_eq(result.tags.length(), 0)
}

// ---------------------------------------------------------------------------
// Integration
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Setext headings
// ---------------------------------------------------------------------------

///|
test "setext heading renders h1 and h2" {
  assert_eq(parse_markdown("Title\n=====").html, "<h1 id=\"title\">Title</h1>")
  assert_eq(parse_markdown("Title\n-----").html, "<h2 id=\"title\">Title</h2>")
  assert_eq(
    render_commonmark("Title\n=====\n\nSubtitle\n-----"),
    "<h1>Title</h1>\n<h2>Subtitle</h2>\n",
  )
}

///|
test "setext heading keeps soft line breaks and strips trailing space" {
  assert_eq(render_commonmark("Foo\nbar\n---   "), "<h2>Foo\nbar</h2>\n")
  assert_eq(render_commonmark("Foo  \n---"), "<h2>Foo</h2>\n")
}

///|
test "setext underline does not consume a preceding thematic break" {
  assert_eq(
    render_commonmark("Foo\n***\nbar"),
    "<p>Foo</p>\n<hr />\n<p>bar</p>\n",
  )
}

///|
test "link definition only setext candidate leaves the underline as text" {
  assert_eq(
    render_commonmark("[foo]: /url\n===\n[foo]"),
    "<p>===\n<a href=\"/url\">foo</a></p>\n",
  )
}

// ---------------------------------------------------------------------------
// HTML blocks never leak wikilinks or tags
// ---------------------------------------------------------------------------

///|
test "html block type 6 does not extract wikilinks or tags" {
  let result = parse_markdown("<div>\n[[Fake]] #fake\n</div>")
  assert_eq(result.links.length(), 0)
  assert_eq(result.tags.length(), 0)
  assert_true(result.html.contains("<div>"))
  assert_false(result.html.contains("data-target=\"Fake\""))
}

///|
test "html block ends at blank line and extraction resumes" {
  let result = parse_markdown("<div>\n[[Fake]] #fake\n\n[[Real]] #real")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Real")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "real")
  assert_false(result.html.contains("data-target=\"Fake\""))
}

///|
test "html block type 1 script contents stay literal" {
  let result = parse_markdown(
    "<script>\n[[Fake]] #fake\n</script>\n\n[[Real]] #real",
  )
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Real")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "real")
  assert_true(result.html.contains("<script>"))
  assert_false(result.html.contains("data-target=\"Fake\""))
}

///|
test "html block keeps raw html in commonmark output" {
  assert_eq(
    render_commonmark("<table>\n<tr><td>\n\nokay."),
    "<table>\n<tr><td>\n<p>okay.</p>\n",
  )
}

// ---------------------------------------------------------------------------
// Tight and loose lists
// ---------------------------------------------------------------------------

///|
test "tight list omits paragraph wrappers" {
  assert_eq(
    render_commonmark("- a\n- b\n"),
    "<ul>\n<li>a</li>\n<li>b</li>\n</ul>\n",
  )
}

///|
test "loose list wraps item paragraphs" {
  assert_eq(
    render_commonmark("- a\n\n- b\n"),
    "<ul>\n<li>\n<p>a</p>\n</li>\n<li>\n<p>b</p>\n</li>\n</ul>\n",
  )
}

///|
test "blank line inside one item loosens only its list" {
  let markdown = "- a\n  - b\n\n    c\n- d"
  assert_eq(
    render_commonmark(markdown),
    "<ul>\n<li>a\n<ul>\n<li>\n<p>b</p>\n<p>c</p>\n</li>\n</ul>\n</li>\n<li>d</li>\n</ul>\n",
  )
}

///|
test "blank line between an empty item and the next item stays in the list" {
  assert_eq(
    render_commonmark("* a\n*\n\n* c\n"),
    "<ul>\n<li>\n<p>a</p>\n</li>\n<li></li>\n<li>\n<p>c</p>\n</li>\n</ul>\n",
  )
}

// ---------------------------------------------------------------------------
// Link reference definitions
// ---------------------------------------------------------------------------

///|
test "reference definition resolves an inline reference link" {
  assert_eq(
    render_commonmark("[foo]: /url \"title\"\n\n[foo]\n"),
    "<p><a href=\"/url\" title=\"title\">foo</a></p>\n",
  )
}

///|
test "reference definition alone produces no output" {
  assert_eq(render_commonmark("[foo]: /url\n"), "")
}

///|
test "first reference definition wins" {
  assert_eq(
    render_commonmark("[foo]\n\n[foo]: first\n[foo]: second\n"),
    "<p><a href=\"first\">foo</a></p>\n",
  )
}

///|
test "collapsed and full reference links resolve" {
  assert_eq(
    render_commonmark("[foo]: /url\n\n[foo][] [bar][foo]\n"),
    "<p><a href=\"/url\">foo</a> <a href=\"/url\">bar</a></p>\n",
  )
}

///|
test "reference definition inside a block quote is document scoped" {
  assert_eq(
    render_commonmark("[foo]\n\n> [foo]: /url\n"),
    "<p><a href=\"/url\">foo</a></p>\n<blockquote>\n</blockquote>\n",
  )
}

///|
test "reference labels fold unicode case and whitespace" {
  assert_eq(
    render_commonmark("[ΑΓΩ]: /φου\n\n[αγω]\n"),
    "<p><a href=\"/%CF%86%CE%BF%CF%85\">αγω</a></p>\n",
  )
}

///|
test "parses a mixed document end to end" {
  let markdown = "# MoonOrbit\n\n" +
    "See [[Alpha]] and #moonbit.\n\n" +
    "- item **one**\n" +
    "- item `code`\n\n" +
    "> quote [[Beta|B]]\n\n" +
    "```\n[[Ignored]] #ignored\n```"
  let result = parse_markdown(markdown)
  assert_true(result.html.contains("<h1 id=\"moonorbit\">MoonOrbit</h1>"))
  assert_true(
    result.html.contains(
      "<ul><li>item <strong>one</strong></li><li>item <code>code</code></li></ul>",
    ),
  )
  assert_true(result.html.contains("data-target=\"Beta\""))
  assert_true(
    result.html.contains("<pre><code>[[Ignored]] #ignored</code></pre>"),
  )
  assert_eq(result.links.length(), 2)
  assert_eq(result.links[0].target, "Alpha")
  assert_eq(result.links[1].target, "Beta")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "moonbit")
}

// ---------------------------------------------------------------------------
// CommonMark 0.31.2 inline rules
// ---------------------------------------------------------------------------

///|
test "commonmark emphasis handles delimiter runs and flanking" {
  assert_eq(
    render_commonmark("***foo***\n"),
    "<p><em><strong>foo</strong></em></p>\n",
  )
  assert_eq(
    render_commonmark("foo***bar***baz\n"),
    "<p>foo<em><strong>bar</strong></em>baz</p>\n",
  )
  assert_eq(render_commonmark("foo_bar_baz\n"), "<p>foo_bar_baz</p>\n")
  assert_eq(render_commonmark("*foo**bar*\n"), "<p><em>foo**bar</em></p>\n")
  // Rule of three uses the original run lengths even after a run has already
  // closed an earlier span.
  assert_eq(render_commonmark("*a***b*\n"), "<p><em>a</em>*<em>b</em></p>\n")
}

///|
test "commonmark image alt text flattens nested inline markup" {
  assert_eq(
    render_commonmark("![*foo* bar](/url \"title\")\n"),
    "<p><img src=\"/url\" alt=\"foo bar\" title=\"title\" /></p>\n",
  )
  assert_eq(
    render_commonmark("![foo [bar](/inner)](/outer)\n"),
    "<p><img src=\"/outer\" alt=\"foo bar\" /></p>\n",
  )
}

///|
test "commonmark autolinks render uri and email targets" {
  assert_eq(
    render_commonmark("<https://example.com?q=1&x=2>\n"),
    "<p><a href=\"https://example.com?q=1&amp;x=2\">https://example.com?q=1&amp;x=2</a></p>\n",
  )
  assert_eq(
    render_commonmark("<foo@bar.example.com>\n"),
    "<p><a href=\"mailto:foo@bar.example.com\">foo@bar.example.com</a></p>\n",
  )
}

///|
test "commonmark decodes named and numeric character references" {
  assert_eq(
    render_commonmark("&amp; &copy; &NotEqualTilde; &bopf; &#35; &#0;\n"),
    "<p>&amp; © ≂̸ 𝕓 # �</p>\n",
  )
  assert_eq(render_commonmark("`&amp;`\n"), "<p><code>&amp;amp;</code></p>\n")
}

///|
test "inline raw html and multi-backtick code spans isolate extensions" {
  let raw_html = parse_markdown(
    "<!-- [[Nope]] #nope --> and <span data-x=\"[[Nope2]] #nope2\">ok</span>",
  )
  assert_eq(raw_html.links.length(), 0)
  assert_eq(raw_html.tags.length(), 0)
  let code = parse_markdown("``[[Nope]] #nope``")
  assert_eq(code.links.length(), 0)
  assert_eq(code.tags.length(), 0)
  assert_true(code.html.contains("<code>[[Nope]] #nope</code>"))
}

// ---------------------------------------------------------------------------
// GFM strikethrough
// ---------------------------------------------------------------------------

///|
test "gfm strikethrough renders single and double tilde spans" {
  assert_eq(parse_markdown("~~gone~~").html, "<p><del>gone</del></p>")
  assert_eq(parse_markdown("~gone~").html, "<p><del>gone</del></p>")
  assert_eq(
    parse_markdown("**~~gone~~**").html,
    "<p><strong><del>gone</del></strong></p>",
  )
}

///|
test "gfm strikethrough respects whitespace boundaries" {
  assert_eq(parse_markdown("~~ spaced ~~").html, "<p>~~ spaced ~~</p>")
}

///|
test "gfm strikethrough does not parse inside code spans or raw html" {
  let code = parse_markdown("`~~not del~~`")
  assert_eq(code.html, "<p><code>~~not del~~</code></p>")
  let raw = parse_markdown(
    "before <span data-x=\"~~not del~~\">ok</span> after",
  )
  assert_false(raw.html.contains("<del>"))
}

///|
test "gfm strikethrough links and tags are extracted" {
  let result = parse_markdown("~~[[Link]] #tag~~")
  assert_eq(
    result.html,
    "<p><del><a class=\"wiki-link\" data-target=\"Link\" href=\"#note/Link\">Link</a> #tag</del></p>",
  )
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Link")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "tag")
}

// ---------------------------------------------------------------------------
// GFM task lists
// ---------------------------------------------------------------------------

///|
test "gfm task list renders unchecked and checked checkboxes" {
  assert_eq(
    parse_markdown("- [ ] todo").html,
    "<ul class=\"contains-task-list\"><li class=\"task-list-item\"><input type=\"checkbox\" disabled=\"\" /> todo</li></ul>",
  )
  assert_eq(
    parse_markdown("- [x] done").html,
    "<ul class=\"contains-task-list\"><li class=\"task-list-item\"><input type=\"checkbox\" checked=\"\" disabled=\"\" /> done</li></ul>",
  )
  assert_eq(
    parse_markdown("1. [X] done").html,
    "<ol class=\"contains-task-list\"><li class=\"task-list-item\"><input type=\"checkbox\" checked=\"\" disabled=\"\" /> done</li></ol>",
  )
}

///|
test "gfm task list requires whitespace after the bracket" {
  assert_eq(parse_markdown("- [x]done").html, "<ul><li>[x]done</li></ul>")
  assert_eq(parse_markdown("[ ] not a list").html, "<p>[ ] not a list</p>")
}

///|
test "gfm task list extracts links and tags" {
  let result = parse_markdown("- [ ] [[Task]] #todo")
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Task")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "todo")
  assert_true(
    result.html.contains("<input type=\"checkbox\" disabled=\"\" /> "),
  )
  assert_true(result.html.contains("data-target=\"Task\""))
}

///|
test "gfm task marker inside code is not a task item" {
  let markdown = "- ```\n  [ ] [[Fake]] #fake\n  ```"
  let result = parse_markdown(markdown)
  assert_eq(result.links.length(), 0)
  assert_eq(result.tags.length(), 0)
  assert_false(result.html.contains("checkbox"))
  assert_eq(
    parse_markdown("- `[ ]` literal").html,
    "<ul><li><code>[ ]</code> literal</li></ul>",
  )
}

// ---------------------------------------------------------------------------
// GFM tables
// ---------------------------------------------------------------------------

///|
test "gfm table renders alignment from the delimiter row" {
  let markdown = "| Left | Center | Right | Plain |\n" +
    "| :--- | :----: | ----: | ----- |\n" +
    "| a | b | c | d |"
  assert_eq(
    parse_markdown(markdown).html,
    "<table><thead><tr>" +
    "<th align=\"left\">Left</th>" +
    "<th align=\"center\">Center</th>" +
    "<th align=\"right\">Right</th>" +
    "<th>Plain</th>" +
    "</tr></thead><tbody>" +
    "<tr><td align=\"left\">a</td>" +
    "<td align=\"center\">b</td>" +
    "<td align=\"right\">c</td>" +
    "<td>d</td></tr>" +
    "</tbody></table>",
  )
}

///|
test "gfm table supports escaped pipes and cell inline formatting" {
  let markdown = "| A | B | C |\n" +
    "| --- | --- | --- |\n" +
    "| a \\| b | **bold** and ~~gone~~ | [x](https://example.com) |"
  assert_eq(
    parse_markdown(markdown).html,
    "<table><thead><tr><th>A</th><th>B</th><th>C</th></tr></thead><tbody>" +
    "<tr><td>a | b</td>" +
    "<td><strong>bold</strong> and <del>gone</del></td>" +
    "<td><a href=\"https://example.com\">x</a></td></tr>" +
    "</tbody></table>",
  )
}

///|
test "gfm table isolates code spans and extracts cell links and tags" {
  let markdown = "| Code | Note |\n" +
    "| --- | --- |\n" +
    "| `[[Fake]] #fake|x` | [[Real]] #real |"
  let result = parse_markdown(markdown)
  assert_eq(result.links.length(), 1)
  assert_eq(result.links[0].target, "Real")
  assert_eq(result.tags.length(), 1)
  assert_eq(result.tags[0], "real")
  assert_true(result.html.contains("<code>[[Fake]] #fake|x</code>"))
  assert_false(result.html.contains("data-target=\"Fake\""))
  assert_true(result.html.contains("data-target=\"Real\""))
}

///|
test "gfm table requires a matching delimiter row" {
  let result = parse_markdown("| a | b |\n| --- |")
  assert_false(result.html.contains("<table>"))
  assert_true(result.html.contains("| a | b |"))
}

///|
test "render_commonmark stays free of gfm extensions" {
  let markdown = "~~gone~~\n\n" +
    "| a | b |\n" +
    "| --- | --- |\n" +
    "| c | d |\n\n" +
    "- [ ] task"
  let html = render_commonmark(markdown)
  assert_eq(
    html, "<p>~~gone~~</p>\n<p>| a | b |\n| --- | --- |\n| c | d |</p>\n<ul>\n<li>[ ] task</li>\n</ul>\n",
  )
  assert_false(html.contains("<table>"))
  assert_false(html.contains("<del>"))
  assert_false(html.contains("checkbox"))
}
