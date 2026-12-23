///|
priv struct Metadata {
  end_line : Int32
  tags : Array[String]
  aliases : Array[String]
  html : String
}

///|
/// Lightweight scalar handling, including quoted commas in flow sequences.
fn yaml_scalar(raw : String) -> String {
  let s = trim_space(raw)
  let q = char_at(s, 0)
  let last = s.length() - 1
  if last > 0 && (q == '"' || q == '\'') && char_at(s, last) == q {
    trim_space(s[1:last].to_owned())
  } else {
    s
  }
}

///|
fn yaml_items(raw : String) -> Array[String] {
  let last = raw.length() - 1
  if char_at(raw, 0) != '[' || char_at(raw, last) != ']' {
    return [yaml_scalar(raw)]
  }
  let items = []
  let mut start = 1
  let mut quote = '\u{0}'
  for i = 1; i < last; i = i + 1 {
    let c = char_at(raw, i)
    if quote != '\u{0}' {
      if c == quote && char_at(raw, i - 1) != '\\' {
        quote = '\u{0}'
      }
    } else if c == ',' {
      items.push(yaml_scalar(raw[start:i].to_owned()))
      start = i + 1
    } else if (c == '"' || c == '\'') &&
      (i == start || is_space_char(char_at(raw, i - 1))) {
      quote = c
    }
  }
  items.push(yaml_scalar(raw[start:last].to_owned()))
  items
}

///|
fn read_metadata(lines : Array[String], enabled : Bool) -> Metadata {
  let empty : Metadata = { end_line: 0, tags: [], aliases: [], html: "", }
  if !enabled ||
    lines.is_empty() ||
    (lines[0] != "---" && lines[0] != "\u{FEFF}---") {
    return empty
  }
  let mut end = 1
  while end < lines.length() && lines[end] != "---" && lines[end] != "..." {
    end += 1
  }
  if end == lines.length() {
    return empty
  }
  let tags = []
  let aliases = []
  let sb = StringBuilder()
  sb.write_string("<div class=\"frontmatter-meta\">")
  let mut i = 1
  while i < end {
    let line = trim_space(lines[i])
    i += 1
    if line.has_prefix("#") {
      continue
    }
    guard find_char_from(line, 0, ':') is Some(colon) else { continue }
    let key = yaml_scalar(line[:colon].to_owned())
    if key == "" {
      continue
    }
    let raw = trim_space(line[colon + 1:].to_owned())
    let values = if key == "tags" || key == "aliases" {
      if raw == "" {
        let items = []
        while i < end {
          let item = trim_space(lines[i])
          if item == "" || item.has_prefix("#") {
            i += 1
          } else if item.has_prefix("- ") {
            items.push(yaml_scalar(item[2:].to_owned()))
            i += 1
          } else {
            break
          }
        }
        items
      } else {
        yaml_items(raw)
      }
    } else {
      [yaml_scalar(raw)]
    }
    for value in values {
      if key == "tags" {
        let tag = if value.has_prefix("#") {
          trim_space(value[1:].to_owned())
        } else {
          value
        }
        if tag != "" && !contains_tag(tags, tag) {
          tags.push(tag)
        }
      } else if key == "aliases" && value != "" && !aliases.contains(value) {
        aliases.push(value)
      }
    }
    sb.write_string(
      "<span><b>" +
      escape_attr(key) +
      "</b> " +
      escape_attr(join_strings(values, ", ")) +
      "</span>",
    )
  }
  sb.write_string("</div>")
  { end_line: end + 1, tags, aliases, html: sb.to_string(), }
}
