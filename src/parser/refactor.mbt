///|
/// Outcome of rewriting `[[wikilinks]]` inside one Markdown document while
/// preserving YAML frontmatter, code blocks, inline code spans and aliases.
#derive(ToJson)
pub struct RewriteResult {
  content : String
  replacements : Int32
}

///|
fn split_preserving_newlines(input : String) -> Array[(String, String)] {
  let lines : Array[(String, String)] = []
  let n = input.length()
  let mut start = 0
  let mut i = 0
  while i < n {
    let c = char_at(input, i)
    if c == '\r' {
      let body = input[start:i].to_owned()
      if i + 1 < n && char_at(input, i + 1) == '\n' {
        lines.push((body, "\r\n"))
        i += 2
      } else {
        lines.push((body, "\r"))
        i += 1
      }
      start = i
    } else if c == '\n' {
      lines.push((input[start:i].to_owned(), "\n"))
      i += 1
      start = i
    } else {
      i += if c.is_bmp() { 1 } else { 2 }
    }
  }
  if start < n || lines.is_empty() {
    lines.push((input[start:n].to_owned(), ""))
  }
  lines
}

///|
fn leading_indent_and_offset(line : String) -> (Int32, Int32) {
  let mut col = 0
  let mut i = 0
  while i < line.length() {
    let c = char_at(line, i)
    if c == ' ' {
      col += 1
      i += 1
    } else if c == '\t' {
      col += 4 - col % 4
      i += 1
    } else {
      break
    }
  }
  (col, i)
}

///|
fn strip_quote_prefix(line : String) -> (Int32, String) {
  let mut depth = 0
  let mut rest = line
  while true {
    let (indent, offset) = leading_indent_and_offset(rest)
    if indent <= 3 && offset < rest.length() && char_at(rest, offset) == '>' {
      depth += 1
      let mut next = offset + 1
      if next < rest.length() && char_at(rest, next) == ' ' {
        next += 1
      }
      rest = rest[next:rest.length()].to_owned()
    } else {
      break
    }
  }
  (depth, rest)
}

///|
fn detect_fence_open(line : String) -> (Char, Int32)? {
  let (indent, offset) = leading_indent_and_offset(line)
  if indent > 3 || offset >= line.length() {
    return None
  }
  let marker = char_at(line, offset)
  if marker != '`' && marker != '~' {
    return None
  }
  let mut i = offset
  while i < line.length() && char_at(line, i) == marker {
    i += 1
  }
  let count = i - offset
  if count < 3 {
    return None
  }
  if marker == '`' && find_char_from(line, i, '`') is Some(_) {
    return None
  }
  Some((marker, count))
}

///|
fn is_refactor_fence_close(
  line : String,
  marker : Char,
  min_len : Int32,
) -> Bool {
  let (indent, offset) = leading_indent_and_offset(line)
  if indent > 3 || offset >= line.length() {
    return false
  }
  let mut i = offset
  while i < line.length() && char_at(line, i) == marker {
    i += 1
  }
  if i - offset < min_len {
    return false
  }
  while i < line.length() {
    let c = char_at(line, i)
    if c != ' ' && c != '\t' {
      return false
    }
    i += 1
  }
  true
}

///|
fn looks_like_list_item(trimmed : String) -> Bool {
  if trimmed.has_prefix("- ") ||
    trimmed.has_prefix("* ") ||
    trimmed.has_prefix("+ ") {
    return true
  }
  let mut i = 0
  while i < trimmed.length() && char_at(trimmed, i).is_ascii_digit() {
    i += 1
  }
  i > 0 &&
  i < trimmed.length() &&
  (char_at(trimmed, i) == '.' || char_at(trimmed, i) == ')') &&
  i + 1 < trimmed.length() &&
  char_at(trimmed, i + 1) == ' '
}

///|
fn frontmatter_end_index(lines : Array[(String, String)]) -> Int32 {
  if lines.is_empty() {
    return 0
  }
  let first = lines[0].0
  if first != "---" && first != "\u{FEFF}---" {
    return 0
  }
  let mut i = 1
  while i < lines.length() {
    let body = lines[i].0
    if body == "---" || body == "..." {
      return i + 1
    }
    i += 1
  }
  0
}

///|
fn rewrite_inline_line(
  line : String,
  old_trimmed : String,
  new_trimmed : String,
) -> (String, Int32) {
  let sb = StringBuilder()
  let n = line.length()
  let mut i = 0
  let mut count = 0
  while i < n {
    let c = char_at(line, i)
    if c == '\\' && i + 1 < n && is_ascii_punctuation(char_at(line, i + 1)) {
      sb.write_string(line[i:i + 2].to_owned())
      i += 2
      continue
    }
    if c == '`' {
      let run = backtick_run_len(line, i)
      match find_code_span_close(line, i + run, run) {
        Some(close_pos) => {
          sb.write_string(line[i:close_pos + run].to_owned())
          i = close_pos + run
        }
        None => {
          sb.write_string(line[i:i + run].to_owned())
          i += run
        }
      }
      continue
    }
    if c == '[' && i + 1 < n && char_at(line, i + 1) == '[' {
      match find_wiki_close(line, i + 2) {
        Some(close_pos) => {
          let inner = line[i + 2:close_pos].to_owned()
          if find_char_from(inner, 0, '[') is None {
            match find_char_from(inner, 0, '|') {
              Some(bar) => {
                let target = trim_space(inner[0:bar].to_owned())
                if target == old_trimmed {
                  let alias_part = inner[bar + 1:inner.length()].to_owned()
                  sb.write_string("[[" + new_trimmed + "|" + alias_part + "]]")
                  count += 1
                } else {
                  sb.write_string(line[i:close_pos + 2].to_owned())
                }
              }
              None =>
                if trim_space(inner) == old_trimmed {
                  sb.write_string("[[" + new_trimmed + "]]")
                  count += 1
                } else {
                  sb.write_string(line[i:close_pos + 2].to_owned())
                }
            }
            i = close_pos + 2
            continue
          }
        }
        None => ()
      }
    }
    let step = if c.is_bmp() { 1 } else { 2 }
    sb.write_string(line[i:i + step].to_owned())
    i += step
  }
  (sb.to_string(), count)
}

///|
/// Safely rewrite `[[old_target]]` and `[[old_target|alias]]` wikilinks to
/// `new_target` across a Markdown document.
///
/// YAML frontmatter, fenced code blocks (`` ``` `` / `~~~`), indented code
/// blocks, inline code spans and backslash-escaped brackets are left untouched.
pub fn rewrite_wikilinks(
  input : String,
  old_target : String,
  new_target : String,
) -> RewriteResult {
  let old_trimmed = trim_space(old_target)
  let new_trimmed = trim_space(new_target)
  if old_trimmed == "" || new_trimmed == "" || old_trimmed == new_trimmed {
    return { content: input, replacements: 0, }
  }
  let lines = split_preserving_newlines(input)
  let fm_end = frontmatter_end_index(lines)
  let sb = StringBuilder()
  let mut total = 0
  let mut in_fence = false
  let mut fence_marker = '`'
  let mut fence_len = 0
  let mut fence_quote_depth = 0
  let mut in_indented_code = false
  let mut prev_blank = true

  for idx, entry in lines {
    let (body, nl) = entry
    if idx < fm_end {
      sb.write_string(body)
      sb.write_string(nl)
      prev_blank = true
      continue
    }
    let (quote_depth, inner_line) = strip_quote_prefix(body)
    let is_blank = trim_space(inner_line) == ""

    if in_fence {
      sb.write_string(body)
      sb.write_string(nl)
      if quote_depth < fence_quote_depth ||
        (
          quote_depth == fence_quote_depth &&
          is_refactor_fence_close(inner_line, fence_marker, fence_len)
        ) {
        in_fence = false
        prev_blank = false
      }
      continue
    }

    if !in_indented_code {
      if detect_fence_open(inner_line) is Some((marker, count)) {
        in_fence = true
        fence_marker = marker
        fence_len = count
        fence_quote_depth = quote_depth
        prev_blank = false
        sb.write_string(body)
        sb.write_string(nl)
        continue
      }
    }

    let (indent, _) = leading_indent_and_offset(body)
    if quote_depth == 0 && !is_blank {
      if in_indented_code {
        if indent >= 4 {
          sb.write_string(body)
          sb.write_string(nl)
          continue
        } else {
          in_indented_code = false
        }
      } else if prev_blank &&
        indent >= 4 &&
        !looks_like_list_item(trim_space(body)) {
        in_indented_code = true
        prev_blank = false
        sb.write_string(body)
        sb.write_string(nl)
        continue
      }
    }

    if is_blank {
      prev_blank = true
      sb.write_string(body)
      sb.write_string(nl)
      continue
    }

    prev_blank = false
    let (rewritten, count) = rewrite_inline_line(body, old_trimmed, new_trimmed)
    total += count
    sb.write_string(rewritten)
    sb.write_string(nl)
  }

  { content: sb.to_string(), replacements: total, }
}
