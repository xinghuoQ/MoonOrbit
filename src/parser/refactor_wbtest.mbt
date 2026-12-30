///|
test "rewrite_wikilinks rewrites plain and aliased links while preserving surrounding text" {
  let md = "# Title\n\nSee [[Old Note]] and [[Old Note|Custom Label]] plus [[Other]].\n"
  let res = rewrite_wikilinks(md, "Old Note", "New Note")
  assert_eq(res.replacements, 2)
  assert_eq(
    res.content,
    "# Title\n\nSee [[New Note]] and [[New Note|Custom Label]] plus [[Other]].\n",
  )
}

///|
test "rewrite_wikilinks skips frontmatter, fenced code, inline code and escaped brackets" {
  let md =
    #|---
    #|title: Old Note
    #|aliases: [Old Note]
    #|---
    #|Real link: [[Old Note]]
    #|
    #|Inline code: `[[Old Note]]` and ``[[Old Note|Keep]]`` and \[[Old Note]]
    #|
    #|```markdown
    #|[[Old Note]]
    #|```
    #|
    #|~~~
    #|[[Old Note|Inside Tilde]]
    #|~~~
    #|
    #|    [[Old Note]]
    #|
    #|> Quote with [[Old Note]]
  let res = rewrite_wikilinks(md, "Old Note", "Renamed")
  assert_eq(res.replacements, 2)
  assert_true(res.content.contains("title: Old Note"))
  assert_true(res.content.contains("Real link: [[Renamed]]"))
  assert_true(res.content.contains("`[[Old Note]]`"))
  assert_true(res.content.contains("``[[Old Note|Keep]]``"))
  assert_true(res.content.contains("\\[[Old Note]]"))
  assert_true(res.content.contains("```markdown\n[[Old Note]]\n```"))
  assert_true(res.content.contains("~~~\n[[Old Note|Inside Tilde]]\n~~~"))
  assert_true(res.content.contains("    [[Old Note]]"))
  assert_true(res.content.contains("> Quote with [[Renamed]]"))
}

///|
test "rewrite_wikilinks handles CRLF, no-op inputs, trimmed targets and unicode" {
  let crlf = "第一行 [[旧笔记]]\r\n第二行 `[[旧笔记]]` 🚀 [[ 旧笔记 | 别名 ]]\r\n"
  let res = rewrite_wikilinks(crlf, "旧笔记", "新笔记")
  assert_eq(res.replacements, 2)
  assert_eq(
    res.content,
    "第一行 [[新笔记]]\r\n第二行 `[[旧笔记]]` 🚀 [[新笔记| 别名 ]]\r\n",
  )

  let noop_same = rewrite_wikilinks("[[Same]]", "Same", "Same")
  assert_eq(noop_same.replacements, 0)
  assert_eq(noop_same.content, "[[Same]]")

  let noop_empty = rewrite_wikilinks("[[Same]]", "", "New")
  assert_eq(noop_empty.replacements, 0)
  assert_eq(noop_empty.content, "[[Same]]")
}
