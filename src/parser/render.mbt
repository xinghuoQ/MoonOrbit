///|
/// First whitespace-delimited word of a fenced-code info string.
fn info_first_word(info : String) -> String {
  let text = decode_backslash_and_entities(info)
  let n = text.length()
  let mut i = 0
  while i < n {
    let c = char_at(text, i)
    if c == ' ' || c == '\t' || c == '\n' {
      break
    }
    i += 1
  }
  text[0:i].to_owned()
}

///|
fn strip_final_newline(text : String) -> String {
  let n = text.length()
  if n > 0 && char_at(text, n - 1) == '\n' {
    text[0:n - 1].to_owned()
  } else {
    text
  }
}

///|
/// Convert a block's multi-line inline text to the single-line form used by
/// the Obsidian-style renderer (`parse_markdown`).
fn compat_inline_text(text : String) -> String {
  let parts : Array[String] = []
  let n = text.length()
  let mut start = 0
  let mut i = 0
  while i < n {
    if char_at(text, i) == '\n' {
      parts.push(trim_space(text[start:i].to_owned()))
      start = i + 1
    }
    i += 1
  }
  parts.push(trim_space(text[start:n].to_owned()))
  join_strings(parts, " ")
}

// ---------------------------------------------------------------------------
// CommonMark 0.31.2 HTML renderer
// ---------------------------------------------------------------------------

///|
fn render_commonmark_blocks(nodes : Array[BlockNode], refs : RefMap) -> String {
  let parts : Array[String] = []
  let mut i = 0
  while i < nodes.length() {
    parts.push(render_commonmark_block(nodes[i], false, refs))
    i += 1
  }
  join_strings(parts, "\n")
}

///|
fn render_commonmark_block(
  node : BlockNode,
  tight_paragraph : Bool,
  refs : RefMap,
) -> String {
  match node.block {
    Paragraph(text) =>
      if tight_paragraph {
        render_inline_commonmark(text, refs)
      } else {
        "<p>" + render_inline_commonmark(text, refs) + "</p>"
      }
    Heading(level, text) => {
      let tag = level.to_string()
      "<h" +
      tag +
      ">" +
      render_inline_commonmark(text, refs) +
      "</h" +
      tag +
      ">"
    }
    ThematicBreak => "<hr />"
    CodeBlock(info, literal) => {
      let class_attr = match info {
        Some(raw) => {
          let word = info_first_word(raw)
          if word.length() == 0 {
            ""
          } else {
            " class=\"language-" + escape_attr(word) + "\""
          }
        }
        None => ""
      }
      "<pre><code" +
      class_attr +
      ">" +
      escape_html_commonmark(literal) +
      "</code></pre>"
    }
    HtmlBlock(raw) => raw
    Callout(_, children) => render_commonmark_blocks(children, refs)
    BlockQuote(children) => {
      let inner = render_commonmark_blocks(children, refs)
      if inner.length() == 0 {
        "<blockquote>\n</blockquote>"
      } else {
        "<blockquote>\n" + inner + "\n</blockquote>"
      }
    }
    ListBlock(info, items) => render_commonmark_list(info, items, refs)
    ListItemBlock(children) => render_commonmark_item(children, false, refs)
    TableBlock(table) => render_commonmark_table(table, refs)
  }
}

///|
fn render_commonmark_list(
  info : ListInfo,
  items : Array[BlockNode],
  refs : RefMap,
) -> String {
  let open_tag = if info.ordered {
    if info.start == 1 {
      "<ol>"
    } else {
      "<ol start=\"" + info.start.to_string() + "\">"
    }
  } else {
    "<ul>"
  }
  let close_tag = if info.ordered { "</ol>" } else { "</ul>" }
  let rendered : Array[String] = []
  let mut i = 0
  while i < items.length() {
    match items[i].block {
      ListItemBlock(children) =>
        rendered.push(render_commonmark_item(children, info.tight, refs))
      _ => rendered.push(render_commonmark_block(items[i], false, refs))
    }
    i += 1
  }
  open_tag + "\n" + join_strings(rendered, "\n") + "\n" + close_tag
}

///|
fn render_commonmark_item(
  children : Array[BlockNode],
  tight : Bool,
  refs : RefMap,
) -> String {
  if children.length() == 0 {
    return "<li></li>"
  }
  let sb = StringBuilder()
  sb.write_string("<li>")
  let mut i = 0
  while i < children.length() {
    let child = children[i]
    let is_paragraph = match child.block {
      Paragraph(_) => true
      _ => false
    }
    if i == 0 && tight && is_paragraph {
      sb.write_string(render_commonmark_block(child, true, refs))
    } else {
      sb.write_string("\n")
      sb.write_string(
        render_commonmark_block(child, tight && is_paragraph, refs),
      )
    }
    i += 1
  }
  let last = children[children.length() - 1]
  let last_is_tight_paragraph = if tight {
    match last.block {
      Paragraph(_) => true
      _ => false
    }
  } else {
    false
  }
  if !last_is_tight_paragraph {
    sb.write_string("\n")
  }
  sb.write_string("</li>")
  sb.to_string()
}

// ---------------------------------------------------------------------------
// Obsidian-style renderer used by `parse_markdown`
// ---------------------------------------------------------------------------

///|
/// A GFM task-list marker found at the start of a list item paragraph.
priv struct TaskMarker {
  checked : Bool
  content : String
}

///|
/// Recognize `[ ] `, `[x] `, or `[X] ` at the very start of inline text.
/// The closing bracket must be followed by whitespace.
fn parse_task_marker(text : String) -> TaskMarker? {
  if text.length() < 4 {
    return None
  }
  if char_at(text, 0) != '[' || char_at(text, 2) != ']' {
    return None
  }
  let mark = char_at(text, 1)
  let checked = if mark == 'x' || mark == 'X' {
    true
  } else if mark == ' ' {
    false
  } else {
    return None
  }
  let separator = char_at(text, 3)
  if separator != ' ' && separator != '\t' {
    return None
  }
  Some({ checked, content: text[4:].to_owned(), })
}

///|
/// Return the task marker of a list item, if its first child is a paragraph
/// that starts with a checkbox marker.
fn list_item_task(children : Array[BlockNode]) -> TaskMarker? {
  if children.length() == 0 {
    return None
  }
  match children[0].block {
    Paragraph(text) => parse_task_marker(compat_inline_text(text))
    _ => None
  }
}

///|
fn task_checkbox_html(checked : Bool) -> String {
  if checked {
    "<input type=\"checkbox\" checked=\"\" disabled=\"\" /> "
  } else {
    "<input type=\"checkbox\" disabled=\"\" /> "
  }
}

///|
fn render_compat_blocks(
  nodes : Array[BlockNode],
  ctx : EditorContext,
) -> String {
  let parts : Array[String] = []
  let mut i = 0
  while i < nodes.length() {
    parts.push(render_compat_block(nodes[i], ctx))
    i += 1
  }
  join_strings(parts, "\n")
}

///|
fn render_compat_block(node : BlockNode, ctx : EditorContext) -> String {
  match node.block {
    Paragraph(text) =>
      "<p>" + render_inline(compat_inline_text(text), ctx, true) + "</p>"
    Heading(level, text) => {
      let tag = level.to_string()
      let inline = render_inline(compat_inline_text(text), ctx, true)
      let attr = match ctx.outline {
        Some(outline) =>
          " id=\"" +
          escape_attr(outline.add(level, trim_space(visible_text(inline)))) +
          "\""
        None => ""
      }
      "<h" + tag + attr + ">" + inline + "</h" + tag + ">"
    }
    ThematicBreak => "<hr />"
    CodeBlock(_, literal) =>
      "<pre><code>" +
      escape_html(strip_final_newline(literal)) +
      "</code></pre>"
    HtmlBlock(raw) => raw
    Callout(h, children) =>
      render_callout(h, render_compat_blocks(children, ctx))
    BlockQuote(children) =>
      if children.length() == 1 {
        match children[0].block {
          Paragraph(text) =>
            "<blockquote>" +
            render_inline(compat_inline_text(text), ctx, true) +
            "</blockquote>"
          _ => render_compat_block_container("blockquote", children, ctx)
        }
      } else {
        render_compat_block_container("blockquote", children, ctx)
      }
    ListBlock(info, items) => {
      let wrapper = if info.ordered { "ol" } else { "ul" }
      let mut contains_task = false
      let mut t = 0
      while t < items.length() {
        match items[t].block {
          ListItemBlock(children) =>
            if list_item_task(children) is Some(_) {
              contains_task = true
            }
          _ => ()
        }
        t += 1
      }
      let class_attr = if contains_task {
        " class=\"contains-task-list\""
      } else {
        ""
      }
      let sb = StringBuilder()
      sb.write_string("<" + wrapper + class_attr + ">")
      let mut i = 0
      while i < items.length() {
        match items[i].block {
          ListItemBlock(children) =>
            match list_item_task(children) {
              Some(task) => {
                sb.write_string("<li class=\"task-list-item\">")
                sb.write_string(task_checkbox_html(task.checked))
                sb.write_string(render_inline(task.content, ctx, true))
                let mut c = 1
                while c < children.length() {
                  if c > 1 {
                    sb.write_string("\n")
                  }
                  sb.write_string(render_compat_block(children[c], ctx))
                  c += 1
                }
                sb.write_string("</li>")
              }
              None => {
                sb.write_string("<li>")
                if children.length() == 1 {
                  match children[0].block {
                    Paragraph(text) =>
                      sb.write_string(
                        render_inline(compat_inline_text(text), ctx, true),
                      )
                    _ => sb.write_string(render_compat_blocks(children, ctx))
                  }
                } else if children.length() > 1 {
                  sb.write_string(render_compat_blocks(children, ctx))
                }
                sb.write_string("</li>")
              }
            }
          _ => ()
        }
        i += 1
      }
      sb.write_string("</" + wrapper + ">")
      sb.to_string()
    }
    ListItemBlock(children) =>
      "<li>" + render_compat_blocks(children, ctx) + "</li>"
    TableBlock(table) => render_compat_table(table, ctx)
  }
}

///|
fn render_compat_block_container(
  tag : String,
  children : Array[BlockNode],
  ctx : EditorContext,
) -> String {
  "<" + tag + ">" + render_compat_blocks(children, ctx) + "</" + tag + ">"
}
