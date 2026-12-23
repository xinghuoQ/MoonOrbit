///|
/// One render owns the numbering, including references in nested blocks.
priv struct EditorContext {
  outline : Outline?
  links : Array[WikiLink]
  tags : Array[String]
  definitions : Map[String, String]
  numbers : Map[String, Int32]
  order : Array[String]
  counts : Array[Int32]
  html_tags : Array[String]
}

///|
fn EditorContext::new(
  definitions : Map[String, String],
  tags : Array[String],
  outline : Outline?,
) -> EditorContext {
  {
    outline,
    links: [],
    tags,
    definitions,
    numbers: {},
    order: [],
    counts: [],
    html_tags: [],
  }
}

///|
fn footnote_label(text : String, start : Int32) -> (String, Int32)? {
  if char_at(text, start) != '[' || char_at(text, start + 1) != '^' {
    return None
  }
  let mut i = start + 2
  while i < text.length() {
    let c = char_at(text, i)
    if c == ']' && i > start + 2 {
      return Some((text[start + 2:i].to_owned(), i + 1))
    }
    if is_space_char(c) || c == '[' || c == ']' {
      break
    }
    i += 1
  }
  None
}

///|
fn footnote_definition(line : SLine) -> (String, String)? {
  let (indent, offset, _) = leading_info(line)
  if indent >= 4 || char_at(line.text, offset) != '[' {
    return None
  }
  let text = line.text[offset:].to_owned()
  guard footnote_label(text, 0) is Some((label, next)) else { return None }
  if char_at(text, next) != ':' {
    return None
  }
  Some((label, trim_space(text[next + 1:].to_owned())))
}

///|
fn collect_footnote(
  lines : Array[SLine],
  start : Int32,
  refs : RefMap,
) -> Int32 {
  let (label, first) = footnote_definition(lines[start]).unwrap()
  let parts = [first]
  let mut i = start + 1
  while i < lines.length() {
    if is_blank_line(lines[i]) {
      let mut j = i + 1
      while j < lines.length() && is_blank_line(lines[j]) {
        j += 1
      }
      if j >= lines.length() || leading_columns(lines[j]) < 2 {
        break
      }
      parts.push("")
      i = j
    } else if leading_columns(lines[i]) >= 2 &&
      footnote_definition(lines[i]) is None {
      parts.push(trim_space(lines[i].text))
      i += 1
    } else {
      break
    }
  }
  if !refs.footnotes.contains(label) {
    refs.footnotes[label] = join_strings(parts, "\n")
  }
  i
}

///|
/// Only generated decimal numbers enter HTML ids, never source labels.
fn render_footnote_ref(ctx : EditorContext, label : String) -> String {
  let index = match ctx.numbers.get(label) {
    Some(i) => i
    None => {
      let i = ctx.order.length()
      ctx.numbers[label] = i
      ctx.order.push(label)
      ctx.counts.push(0)
      i
    }
  }
  ctx.counts[index] += 1
  let n = (index + 1).to_string()
  let id = n + "-" + ctx.counts[index].to_string()
  "<sup class=\"footnote-ref\"><a id=\"fnref-" +
  id +
  "\" href=\"#fn-" +
  n +
  "\">" +
  n +
  "</a></sup>"
}

///|
fn render_footnotes(ctx : EditorContext) -> String {
  if ctx.order.is_empty() {
    return ""
  }
  // Expand each definition once, even for cycles. Collect all backlinks first.
  let bodies = []
  while bodies.length() < ctx.order.length() {
    let label = ctx.order[bodies.length()]
    bodies.push(render_inline(ctx.definitions[label], ctx, true))
  }
  let sb = StringBuilder()
  sb.write_string("<section class=\"footnotes\"><ol>")
  for i, body in bodies {
    let n = (i + 1).to_string()
    sb.write_string("<li id=\"fn-" + n + "\">" + body)
    for j = 1; j <= ctx.counts[i]; j = j + 1 {
      let id = n + "-" + j.to_string()
      sb.write_string(
        " <a class=\"footnote-backref\" href=\"#fnref-" +
        id +
        "\" aria-label=\"返回引用 " +
        id +
        "\">↩</a>",
      )
    }
    sb.write_string("</li>")
  }
  sb.write_string("</ol></section>")
  sb.to_string()
}

///|
/// Inline HTML tokens are already consumed by the scanner. Suppress footnote
/// recognition between paired tags as well, without swallowing adjacent text.
fn track_html_element(
  ctx : EditorContext,
  text : String,
  start : Int32,
  end : Int32,
) -> Unit {
  let closing = char_at(text, start + 1) == '/'
  let from = if closing { start + 2 } else { start + 1 }
  guard scan_tag_name(text, from) is Some(stop) else { return }
  let name = text[from:stop].to_owned().to_lower()
  if closing {
    if ctx.html_tags.last() == Some(name) {
      ignore(ctx.html_tags.pop())
    }
  } else if char_at(text, end - 2) != '/' {
    match name {
      "area"
      | "base"
      | "br"
      | "col"
      | "embed"
      | "hr"
      | "img"
      | "input"
      | "link"
      | "meta"
      | "param"
      | "source"
      | "track"
      | "wbr" => ()
      _ => ctx.html_tags.push(name)
    }
  }
}
