///|
/// A wikilink occurrence found in the Markdown source.
///
/// `target` is the note name inside `[[...]]`; `alias_text` is the optional
/// display text after `|` in `[[target|alias]]`.
pub struct WikiLink {
  target : String
  alias_text : String?
}

///|
/// Result of parsing one Markdown document.
///
/// `html` is the rendered HTML, `links` holds wikilinks in document order
/// (deduplicated by target + alias), and `tags` holds tags in document order
/// (deduplicated).
pub struct ParseResult {
  html : String
  links : Array[WikiLink]
  tags : Array[String]
}

///|
/// Placeholder status kept for the Stage 1 bridge smoke test.
pub fn parser_status() -> String {
  "parser: ready"
}

///|
/// Parse Markdown with Obsidian-style `[[wikilinks]]` and `#tags` into HTML,
/// while collecting wikilinks and tags as structured data.
pub fn parse_markdown(input : String) -> ParseResult {
  let links : Array[WikiLink] = []
  let tags : Array[String] = []
  let html = render_document(input, links, tags, true)
  { html: html, links: links, tags: tags }
}

///|
/// Render Markdown as plain CommonMark HTML for conformance testing.
///
/// The same block/inline renderer is used as `parse_markdown`, but the
/// MoonOrbit `[[wikilink]]` and `#tag` extension wrappers are disabled, so
/// `[[target]]` and `#tag` stay literal text. The result follows the
/// CommonMark convention of terminating a non-empty document with a newline.
pub fn render_commonmark(input : String) -> String {
  let links : Array[WikiLink] = []
  let tags : Array[String] = []
  let html = render_document(input, links, tags, false)
  if html.length() > 0 {
    html + "\n"
  } else {
    html
  }
}

// ---------------------------------------------------------------------------
// Character helpers
// ---------------------------------------------------------------------------

///|
/// Read the character at `i`, or NUL when `i` is out of range or lands on a
/// lone surrogate. Markers used by this parser are all ASCII, so guard reads
/// are enough for correctness.
fn char_at(s : String, i : Int32) -> Char {
  s.get_char(i).unwrap_or('\u{0}')
}

///|
fn is_space_char(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\r' || c == '\n'
}

///|
fn trim_space(s : String) -> String {
  let mut start = 0
  let mut end = s.length()
  while start < end && is_space_char(char_at(s, start)) {
    start += 1
  }
  while end > start && is_space_char(char_at(s, end - 1)) {
    end -= 1
  }
  s[start:end].to_owned()
}

///|
fn is_cjk(c : Char) -> Bool {
  let n = c.to_int()
  (n >= 0x4E00 && n <= 0x9FFF) ||
  (n >= 0x3400 && n <= 0x4DBF) ||
  (n >= 0xF900 && n <= 0xFAFF)
}

///|
fn is_tag_start(c : Char) -> Bool {
  c.is_ascii_alphabetic() || c == '_' || is_cjk(c)
}

///|
fn is_tag_char(c : Char) -> Bool {
  c.is_ascii_alphabetic() ||
  c.is_ascii_digit() ||
  c == '_' ||
  c == '-' ||
  c == '/' ||
  is_cjk(c)
}

///|
/// A `#` only starts a tag at the beginning of inline text or after a
/// non-word character. `C#` and `foo#bar` are therefore not tags.
fn is_tag_boundary(s : String, i : Int32) -> Bool {
  if i == 0 {
    true
  } else {
    let prev = char_at(s, i - 1)
    !is_tag_char(prev) &&
    prev != '/' &&
    prev != ':' &&
    prev != '?' &&
    prev != '&' &&
    prev != '='
  }
}

// ---------------------------------------------------------------------------
// Escaping
// ---------------------------------------------------------------------------

///|
fn write_escaped(sb : StringBuilder, c : Char) -> Unit {
  if c == '&' {
    sb.write_string("&amp;")
  } else if c == '<' {
    sb.write_string("&lt;")
  } else if c == '>' {
    sb.write_string("&gt;")
  } else {
    sb.write_char(c)
  }
}

///|
fn escape_html(s : String) -> String {
  let sb = StringBuilder()
  let n = s.length()
  let mut i = 0
  while i < n {
    write_escaped(sb, char_at(s, i))
    i += 1
  }
  sb.to_string()
}

///|
fn escape_attr(s : String) -> String {
  let sb = StringBuilder()
  let n = s.length()
  let mut i = 0
  while i < n {
    let c = char_at(s, i)
    if c == '"' {
      sb.write_string("&quot;")
    } else {
      write_escaped(sb, c)
    }
    i += 1
  }
  sb.to_string()
}

// ---------------------------------------------------------------------------
// Inline scanning helpers
// ---------------------------------------------------------------------------

///|
fn find_char_from(s : String, from : Int32, target : Char) -> Int32? {
  let n = s.length()
  let mut i = from
  while i < n {
    if char_at(s, i) == target {
      return Some(i)
    }
    i += 1
  }
  None
}

///|
fn find_wiki_close(s : String, from : Int32) -> Int32? {
  let n = s.length()
  let mut i = from
  while i + 1 < n {
    if char_at(s, i) == ']' && char_at(s, i + 1) == ']' {
      return Some(i)
    }
    i += 1
  }
  None
}

///|
/// Length of the run of backticks starting at `start`.
fn backtick_run_len(s : String, start : Int32) -> Int32 {
  let n = s.length()
  let mut count = 0
  let mut i = start
  while i < n && char_at(s, i) == '`' {
    count += 1
    i += 1
  }
  count
}

///|
/// Find the next backtick run whose length is exactly `run_len`.
///
/// Longer and shorter runs are skipped, which is how CommonMark 0.31.2 pairs
/// inline code delimiters: a run of N backticks is only closed by another run
/// of exactly N backticks.
fn find_code_span_close(s : String, from : Int32, run_len : Int32) -> Int32? {
  let n = s.length()
  let mut i = from
  while i < n {
    if char_at(s, i) == '`' {
      let run = backtick_run_len(s, i)
      if run == run_len {
        return Some(i)
      }
      i += run
    } else {
      i += 1
    }
  }
  None
}

///|
/// Normalize the content of an inline code span per CommonMark 0.31.2:
/// when the content both begins and ends with a space and is not entirely
/// spaces, remove one space from each end.
fn normalize_code_span(raw : String) -> String {
  let n = raw.length()
  if n >= 2 && char_at(raw, 0) == ' ' && char_at(raw, n - 1) == ' ' {
    let mut all_spaces = true
    let mut i = 0
    while i < n {
      if char_at(raw, i) != ' ' {
        all_spaces = false
        break
      }
      i += 1
    }
    if all_spaces {
      raw
    } else {
      raw[1:n - 1].to_owned()
    }
  } else {
    raw
  }
}

///|
/// Find the closing `**` of a bold span, skipping inline code and wikilinks so
/// markers inside them cannot close the span.
fn find_bold_close(
  s : String,
  from : Int32,
  enable_extensions : Bool,
) -> Int32? {
  let n = s.length()
  let mut i = from
  while i + 1 < n {
    let c = char_at(s, i)
    if c == '`' {
      let run = backtick_run_len(s, i)
      match find_code_span_close(s, i + run, run) {
        Some(close) => i = close + run
        None => i += run
      }
    } else if enable_extensions && c == '[' && char_at(s, i + 1) == '[' {
      match find_wiki_close(s, i + 2) {
        Some(close) => i = close + 2
        None => i += 1
      }
    } else if c == '*' && char_at(s, i + 1) == '*' {
      return Some(i)
    } else {
      i += 1
    }
  }
  None
}

///|
/// Find the closing single `*` of an italic span. Entire `**bold**` spans,
/// inline code and wikilinks are skipped so their markers are not consumed.
fn find_italic_close(
  s : String,
  from : Int32,
  enable_extensions : Bool,
) -> Int32? {
  let n = s.length()
  let mut i = from
  while i < n {
    let c = char_at(s, i)
    if c == '`' {
      let run = backtick_run_len(s, i)
      match find_code_span_close(s, i + run, run) {
        Some(close) => i = close + run
        None => i += run
      }
    } else if enable_extensions && c == '[' && char_at(s, i + 1) == '[' {
      match find_wiki_close(s, i + 2) {
        Some(close) => i = close + 2
        None => i += 1
      }
    } else if c == '*' {
      if char_at(s, i + 1) == '*' {
        match find_bold_close(s, i + 2, enable_extensions) {
          Some(close) => i = close + 2
          None => i += 1
        }
      } else {
        return Some(i)
      }
    } else {
      i += 1
    }
  }
  None
}

// ---------------------------------------------------------------------------
// Wikilinks
// ---------------------------------------------------------------------------

///|
/// Parse `[[target]]` or `[[target|alias]]` starting at `start`.
/// Returns `(target, alias, next_index)` on success.
fn parse_wiki_link(s : String, start : Int32) -> (String, String?, Int32)? {
  match find_wiki_close(s, start + 2) {
    None => None
    Some(close) => {
      let inner = s[start + 2:close].to_owned()
      let mut target_raw = inner
      let mut alias_raw = ""
      let mut has_alias = false
      match inner.find("|") {
        Some(pipe) => {
          has_alias = true
          target_raw = inner[0:pipe].to_owned()
          alias_raw = inner[pipe + 1:inner.length()].to_owned()
        }
        None => ()
      }
      let target = trim_space(target_raw)
      if target.length() == 0 {
        None
      } else {
        let alias_trimmed = trim_space(alias_raw)
        let alias_opt : String? = if has_alias && alias_trimmed.length() > 0 {
          Some(alias_trimmed)
        } else {
          None
        }
        Some((target, alias_opt, close + 2))
      }
    }
  }
}

///|
fn contains_link(
  links : Array[WikiLink],
  target : String,
  alias_opt : String?,
) -> Bool {
  let mut i = 0
  while i < links.length() {
    let link = links[i]
    if link.target == target {
      let same_alias = match (link.alias_text, alias_opt) {
        (None, None) => true
        (Some(a), Some(b)) => a == b
        _ => false
      }
      if same_alias {
        return true
      }
    }
    i += 1
  }
  false
}

///|
fn record_link(
  links : Array[WikiLink],
  target : String,
  alias_opt : String?,
) -> Unit {
  if !contains_link(links, target, alias_opt) {
    links.push({ target: target, alias_text: alias_opt })
  }
}

///|
fn wiki_link_html(target : String, alias_opt : String?) -> String {
  let display = match alias_opt {
    Some(text) => text
    None => target
  }
  "<a class=\"wiki-link\" data-target=\"" +
  escape_attr(target) +
  "\" href=\"#note/" +
  escape_attr(target) +
  "\">" +
  escape_html(display) +
  "</a>"
}

// ---------------------------------------------------------------------------
// Markdown links
// ---------------------------------------------------------------------------

///|
/// Parse `[label](url)` starting at `start`. Returns `(label, url, next_index)`.
fn parse_markdown_link(s : String, start : Int32) -> (String, String, Int32)? {
  match find_char_from(s, start + 1, ']') {
    None => None
    Some(bracket) => {
      if bracket + 1 < s.length() && char_at(s, bracket + 1) == '(' {
        match find_char_from(s, bracket + 2, ')') {
          None => None
          Some(paren) => {
            Some((
              s[start + 1:bracket].to_owned(),
              s[bracket + 2:paren].to_owned(),
              paren + 1,
            ))
          }
        }
      } else {
        None
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Tags
// ---------------------------------------------------------------------------

///|
/// Scan a tag starting at the `#` at `start`. Returns `(tag_without_hash,
/// next_index)`. Trailing `/` characters are not part of the tag.
fn scan_tag(s : String, start : Int32) -> (String, Int32)? {
  let n = s.length()
  let mut j = start + 1
  if j >= n || !is_tag_start(char_at(s, j)) {
    return None
  }
  while j < n && is_tag_char(char_at(s, j)) {
    j += 1
  }
  let mut end = j
  while end > start + 1 && char_at(s, end - 1) == '/' {
    end -= 1
  }
  let tag = s[start + 1:end].to_owned()
  if tag.length() == 0 {
    None
  } else {
    Some((tag, end))
  }
}

///|
fn contains_tag(tags : Array[String], tag : String) -> Bool {
  let mut i = 0
  while i < tags.length() {
    if tags[i] == tag {
      return true
    }
    i += 1
  }
  false
}

// ---------------------------------------------------------------------------
// Inline rendering
// ---------------------------------------------------------------------------

///|
/// Render one line of inline Markdown, collecting wikilinks and tags as a side
/// effect. Inline code is handled first so its contents are neither formatted
/// nor scanned for links/tags.
fn render_inline(
  text : String,
  links : Array[WikiLink],
  tags : Array[String],
  enable_extensions : Bool,
) -> String {
  let sb = StringBuilder()
  let n = text.length()
  let mut i = 0
  while i < n {
    let c = char_at(text, i)
    if c == '`' {
      let run = backtick_run_len(text, i)
      match find_code_span_close(text, i + run, run) {
        Some(close) => {
          sb.write_string("<code>")
          sb.write_string(
            escape_html(normalize_code_span(text[i + run:close].to_owned())),
          )
          sb.write_string("</code>")
          i = close + run
        }
        None => {
          let mut k = 0
          while k < run {
            write_escaped(sb, '`')
            k += 1
          }
          i += run
        }
      }
    } else if enable_extensions && c == '[' && char_at(text, i + 1) == '[' {
      match parse_wiki_link(text, i) {
        Some((target, alias_opt, next)) => {
          record_link(links, target, alias_opt)
          sb.write_string(wiki_link_html(target, alias_opt))
          i = next
        }
        None => {
          write_escaped(sb, c)
          i += 1
        }
      }
    } else if c == '[' {
      match parse_markdown_link(text, i) {
        Some((label, url, next)) => {
          sb.write_string("<a href=\"")
          sb.write_string(escape_attr(url))
          sb.write_string("\">")
          sb.write_string(render_inline(label, links, tags, enable_extensions))
          sb.write_string("</a>")
          i = next
        }
        None => {
          write_escaped(sb, c)
          i += 1
        }
      }
    } else if c == '*' && char_at(text, i + 1) == '*' {
      match find_bold_close(text, i + 2, enable_extensions) {
        Some(close) => {
          if close > i + 2 {
            sb.write_string("<strong>")
            sb.write_string(
              render_inline(
                text[i + 2:close].to_owned(),
                links,
                tags,
                enable_extensions,
              ),
            )
            sb.write_string("</strong>")
            i = close + 2
          } else {
            write_escaped(sb, c)
            i += 1
          }
        }
        None => {
          write_escaped(sb, c)
          i += 1
        }
      }
    } else if c == '*' {
      match find_italic_close(text, i + 1, enable_extensions) {
        Some(close) => {
          if close > i + 1 {
            sb.write_string("<em>")
            sb.write_string(
              render_inline(
                text[i + 1:close].to_owned(),
                links,
                tags,
                enable_extensions,
              ),
            )
            sb.write_string("</em>")
            i = close + 1
          } else {
            write_escaped(sb, c)
            i += 1
          }
        }
        None => {
          write_escaped(sb, c)
          i += 1
        }
      }
    } else if enable_extensions && c == '#' && is_tag_boundary(text, i) {
      match scan_tag(text, i) {
        Some((tag, next)) => {
          sb.write_char('#')
          sb.write_string(escape_html(tag))
          if !contains_tag(tags, tag) {
            tags.push(tag)
          }
          i = next
        }
        None => {
          write_escaped(sb, c)
          i += 1
        }
      }
    } else {
      write_escaped(sb, c)
      i += 1
    }
  }
  sb.to_string()
}

// ---------------------------------------------------------------------------
// Block helpers
// ---------------------------------------------------------------------------

///|
fn split_lines(input : String) -> Array[String] {
  let lines : Array[String] = []
  let n = input.length()
  let mut start = 0
  let mut i = 0
  while i < n {
    if char_at(input, i) == '\n' {
      let mut end = i
      if end > start && char_at(input, end - 1) == '\r' {
        end -= 1
      }
      lines.push(input[start:end].to_owned())
      start = i + 1
    }
    i += 1
  }
  let mut end = n
  if end > start && char_at(input, end - 1) == '\r' {
    end -= 1
  }
  lines.push(input[start:end].to_owned())
  lines
}

///|
fn join_parts(parts : Array[String], sep : String) -> String {
  let sb = StringBuilder()
  let mut i = 0
  while i < parts.length() {
    if i > 0 {
      sb.write_string(sep)
    }
    sb.write_string(parts[i])
    i += 1
  }
  sb.to_string()
}

///|
/// Columns of leading whitespace (a tab advances to the next multiple of
/// four) and the index of the first non-whitespace character.
fn leading_whitespace(s : String) -> (Int32, Int32) {
  let n = s.length()
  let mut col = 0
  let mut i = 0
  while i < n {
    let c = char_at(s, i)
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
fn is_blank_line(s : String) -> Bool {
  trim_space(s).length() == 0
}

///|
/// Remove up to `count` columns of leading whitespace. A tab advances the
/// consumed column count to the next multiple of four.
fn strip_columns(s : String, count : Int32) -> String {
  let n = s.length()
  let mut removed = 0
  let mut i = 0
  while i < n && removed < count {
    let c = char_at(s, i)
    if c == ' ' {
      removed += 1
      i += 1
    } else if c == '\t' {
      removed += 4 - removed % 4
      i += 1
    } else {
      break
    }
  }
  s[i:n].to_owned()
}

///|
/// Parse an opening fenced-code marker.
///
/// Returns `(marker, run_length, indent)` when the line starts a fence:
/// 0–3 columns of indentation, then at least three backticks or tildes.
/// A backtick fence's info string may not contain a backtick
/// (CommonMark 0.31.2).
fn parse_fence_open(s : String) -> (Char, Int32, Int32)? {
  let info = leading_whitespace(s)
  let indent = info.0
  let start = info.1
  if indent > 3 || start >= s.length() {
    return None
  }
  let marker = char_at(s, start)
  if marker != '`' && marker != '~' {
    return None
  }
  let mut run = 0
  let mut i = start
  while i < s.length() && char_at(s, i) == marker {
    run += 1
    i += 1
  }
  if run < 3 {
    return None
  }
  if marker == '`' {
    let mut j = i
    while j < s.length() {
      if char_at(s, j) == '`' {
        return None
      }
      j += 1
    }
  }
  Some((marker, run, indent))
}

///|
fn is_fence_open_line(s : String) -> Bool {
  match parse_fence_open(s) {
    Some(_) => true
    None => false
  }
}

///|
/// A closing fence uses the same marker, is at least as long as the opening
/// fence, and contains nothing except trailing whitespace.
fn is_fence_close(s : String, marker : Char, min_len : Int32) -> Bool {
  let info = leading_whitespace(s)
  let indent = info.0
  let start = info.1
  if indent > 3 || start >= s.length() {
    return false
  }
  if char_at(s, start) != marker {
    return false
  }
  let mut i = start
  let mut run = 0
  while i < s.length() && char_at(s, i) == marker {
    run += 1
    i += 1
  }
  if run < min_len {
    return false
  }
  while i < s.length() {
    let c = char_at(s, i)
    if c != ' ' && c != '\t' && c != '\r' {
      return false
    }
    i += 1
  }
  true
}

///|
fn is_indented_code_start(s : String) -> Bool {
  let info = leading_whitespace(s)
  info.0 >= 4
}

///|
fn heading_hash_count(s : String) -> Int32 {
  let mut count = 0
  while count < s.length() && count < 7 && char_at(s, count) == '#' {
    count += 1
  }
  count
}

///|
/// Length of a valid heading prefix (`#`..`######` plus one space), or 0.
fn heading_prefix_len(s : String) -> Int32 {
  let count = heading_hash_count(s)
  if count == 0 || count > 6 {
    return 0
  }
  if count == s.length() {
    return count
  }
  if char_at(s, count) == ' ' {
    return count + 1
  }
  0
}

///|
/// Parse a list marker at the start of `s`.
///
/// Returns `(kind, marker_width, content_start)` where `kind` is `1` for
/// unordered lists and `2` for ordered lists. Up to three columns of leading
/// indentation are allowed. Additional spaces after the marker are preserved
/// as content indentation, so `-     code` still opens an indented code block.
fn parse_list_marker(s : String) -> (Int, Int32, Int32)? {
  let info = leading_whitespace(s)
  let indent = info.0
  let start = info.1
  if indent > 3 || start >= s.length() {
    return None
  }
  let first = char_at(s, start)
  if first == '-' || first == '*' || first == '+' {
    if start + 1 >= s.length() {
      return None
    }
    let next = char_at(s, start + 1)
    if next != ' ' && next != '\t' {
      return None
    }
    let width = start + 2
    Some((1, width, width))
  } else {
    let mut i = start
    while i < s.length() &&
      char_at(s, i).is_ascii_digit() &&
      i - start < 9 {
      i += 1
    }
    if i == start || i + 1 >= s.length() {
      return None
    }
    let delimiter = char_at(s, i)
    if delimiter != '.' && delimiter != ')' {
      return None
    }
    let next = char_at(s, i + 1)
    if next != ' ' && next != '\t' {
      return None
    }
    let width = i + 2
    Some((2, width, width))
  }
}

///|
fn is_list_line(s : String) -> Bool {
  match parse_list_marker(s) {
    Some(_) => true
    None => false
  }
}

///|
/// Index just after a blockquote marker (`>` plus one optional space), or
/// `None` when the line is not a quote line. Up to three columns of leading
/// indentation are allowed.
fn quote_prefix_end(s : String) -> Int32? {
  let info = leading_whitespace(s)
  let indent = info.0
  let start = info.1
  if indent > 3 || start >= s.length() || char_at(s, start) != '>' {
    return None
  }
  let mut i = start + 1
  if i < s.length() && (char_at(s, i) == ' ' || char_at(s, i) == '\t') {
    i += 1
  }
  Some(i)
}

///|
/// A line that interrupts a paragraph. Indented code deliberately does not
/// interrupt a paragraph (CommonMark 0.31.2), so it is absent here.
fn is_paragraph_interrupt(s : String) -> Bool {
  if is_blank_line(s) {
    return true
  }
  let info = leading_whitespace(s)
  if info.0 >= 4 {
    return false
  }
  if is_fence_open_line(s) {
    return true
  }
  let trimmed = trim_space(s)
  if heading_prefix_len(trimmed) > 0 {
    return true
  }
  match quote_prefix_end(s) {
    Some(_) => true
    None => is_list_line(s)
  }
}

// ---------------------------------------------------------------------------
// Block rendering
// ---------------------------------------------------------------------------

///|
fn render_fence_block(
  lines : Array[String],
  start : Int32,
  marker : Char,
  opening_len : Int32,
  indent : Int32,
  blocks : Array[String],
) -> Int32 {
  let n = lines.length()
  let content : Array[String] = []
  let mut j = start + 1
  while j < n {
    if is_fence_close(lines[j], marker, opening_len) {
      j += 1
      break
    }
    content.push(strip_columns(lines[j], indent))
    j += 1
  }
  blocks.push(
    "<pre><code>" + escape_html(join_parts(content, "\n")) + "</code></pre>",
  )
  j
}

///|
fn render_indented_code_block(
  lines : Array[String],
  start : Int32,
  blocks : Array[String],
) -> Int32 {
  let n = lines.length()
  let content : Array[String] = []
  let mut pending_blank = false
  let mut j = start
  while j < n {
    let raw = lines[j]
    if is_blank_line(raw) {
      pending_blank = true
      j += 1
    } else if is_indented_code_start(raw) {
      if pending_blank && content.length() > 0 {
        content.push("")
      }
      pending_blank = false
      content.push(strip_columns(raw, 4))
      j += 1
    } else {
      break
    }
  }
  blocks.push(
    "<pre><code>" + escape_html(join_parts(content, "\n")) + "</code></pre>",
  )
  j
}

///|
fn render_blockquote_block(
  lines : Array[String],
  start : Int32,
  links : Array[WikiLink],
  tags : Array[String],
  enable_extensions : Bool,
  blocks : Array[String],
) -> Int32 {
  let n = lines.length()
  let inner : Array[String] = []
  let mut has_code = false
  let mut has_blank = false
  let mut j = start
  while j < n {
    match quote_prefix_end(lines[j]) {
      Some(end) => {
        let stripped = lines[j][end:lines[j].length()].to_owned()
        if is_blank_line(stripped) {
          has_blank = true
        } else if is_fence_open_line(stripped) ||
          is_indented_code_start(stripped) {
          has_code = true
        }
        inner.push(stripped)
        j += 1
      }
      None => break
    }
  }
  if has_code || has_blank {
    let rendered = render_blocks(inner, links, tags, enable_extensions)
    blocks.push("<blockquote>" + join_parts(rendered, "\n") + "</blockquote>")
  } else {
    blocks.push(
      "<blockquote>" +
      render_inline(join_parts(inner, " "), links, tags, enable_extensions) +
      "</blockquote>",
    )
  }
  j
}

///|
fn render_list_item(
  item_lines : Array[String],
  links : Array[WikiLink],
  tags : Array[String],
  enable_extensions : Bool,
) -> String {
  let mut has_block_code = false
  let mut has_blank = false
  let mut i = 0
  while i < item_lines.length() {
    let line = item_lines[i]
    if is_blank_line(line) {
      has_blank = true
    } else if is_fence_open_line(line) || is_indented_code_start(line) {
      has_block_code = true
    }
    i += 1
  }
  if has_block_code || has_blank {
    "<li>" +
    join_parts(
      render_blocks(item_lines, links, tags, enable_extensions),
      "\n",
    ) +
    "</li>"
  } else {
    "<li>" +
    render_inline(join_parts(item_lines, " "), links, tags, enable_extensions) +
    "</li>"
  }
}

///|
fn render_list_block(
  lines : Array[String],
  start : Int32,
  kind : Int,
  links : Array[WikiLink],
  tags : Array[String],
  enable_extensions : Bool,
  blocks : Array[String],
) -> Int32 {
  let n = lines.length()
  let items : Array[String] = []
  let mut j = start
  while j < n {
    match parse_list_marker(lines[j]) {
      Some((marker_kind, marker_width, content_start)) => {
        if marker_kind != kind {
          break
        }
        let item_lines : Array[String] = []
        let first_content = lines[j][content_start:lines[j].length()].to_owned()
        let mut in_fence = false
        let mut fence_marker : Char = '\u{0}'
        let mut fence_len : Int32 = 0
        match parse_fence_open(first_content) {
          Some((marker, run, _)) => {
            in_fence = true
            fence_marker = marker
            fence_len = run
          }
          None => ()
        }
        item_lines.push(first_content)
        j += 1
        let mut pending_blank = false
        while j < n {
          let raw = lines[j]
          if in_fence {
            if is_blank_line(raw) {
              item_lines.push("")
              pending_blank = false
              j += 1
            } else {
              let info = leading_whitespace(raw)
              if info.0 < marker_width {
                break
              }
              let stripped = strip_columns(raw, marker_width)
              if pending_blank {
                item_lines.push("")
                pending_blank = false
              }
              if is_fence_close(stripped, fence_marker, fence_len) {
                in_fence = false
              }
              item_lines.push(stripped)
              j += 1
            }
          } else if is_blank_line(raw) {
            let mut look = j + 1
            while look < n && is_blank_line(lines[look]) {
              look += 1
            }
            if look < n &&
              !is_list_line(lines[look]) &&
              leading_whitespace(lines[look]).0 >= marker_width {
              pending_blank = true
              j += 1
            } else {
              break
            }
          } else if !is_list_line(raw) &&
            leading_whitespace(raw).0 >= marker_width {
            let stripped = strip_columns(raw, marker_width)
            if pending_blank {
              item_lines.push("")
              pending_blank = false
            }
            match parse_fence_open(stripped) {
              Some((marker, run, _)) => {
                in_fence = true
                fence_marker = marker
                fence_len = run
              }
              None => ()
            }
            item_lines.push(stripped)
            j += 1
          } else {
            break
          }
        }
        items.push(render_list_item(item_lines, links, tags, enable_extensions))
      }
      None => break
    }
  }
  let wrapper = if kind == 1 {
    "ul"
  } else {
    "ol"
  }
  blocks.push("<" + wrapper + ">" + join_parts(items, "") + "</" + wrapper + ">")
  j
}

///|
fn render_blocks(
  lines : Array[String],
  links : Array[WikiLink],
  tags : Array[String],
  enable_extensions : Bool,
) -> Array[String] {
  let blocks : Array[String] = []
  let n = lines.length()
  let mut i = 0
  while i < n {
    let raw = lines[i]
    if is_blank_line(raw) {
      i += 1
    } else {
      match parse_fence_open(raw) {
        Some((marker, opening_len, indent)) => {
          i = render_fence_block(lines, i, marker, opening_len, indent, blocks)
        }
        None => {
          if is_indented_code_start(raw) {
            i = render_indented_code_block(lines, i, blocks)
          } else {
            let current = trim_space(raw)
            if heading_prefix_len(current) > 0 {
              let prefix = heading_prefix_len(current)
              let level = heading_hash_count(current)
              let text = trim_space(current[prefix:current.length()].to_owned())
              let level_text = level.to_string()
              blocks.push(
                "<h" +
                level_text +
                ">" +
                render_inline(text, links, tags, enable_extensions) +
                "</h" +
                level_text +
                ">",
              )
              i += 1
            } else {
              match quote_prefix_end(raw) {
                Some(_) => {
                  i = render_blockquote_block(
                    lines,
                    i,
                    links,
                    tags,
                    enable_extensions,
                    blocks,
                  )
                }
                None => {
                  match parse_list_marker(raw) {
                    Some((kind, _, _)) => {
                      i = render_list_block(
                        lines,
                        i,
                        kind,
                        links,
                        tags,
                        enable_extensions,
                        blocks,
                      )
                    }
                    None => {
                      let paragraph : Array[String] = []
                      let mut j = i
                      while j < n {
                        let candidate = lines[j]
                        if is_paragraph_interrupt(candidate) {
                          break
                        }
                        paragraph.push(trim_space(candidate))
                        j += 1
                      }
                      blocks.push(
                        "<p>" +
                        render_inline(
                          join_parts(paragraph, " "),
                          links,
                          tags,
                          enable_extensions,
                        ) +
                        "</p>",
                      )
                      i = j
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
  blocks
}

///|
fn render_document(
  input : String,
  links : Array[WikiLink],
  tags : Array[String],
  enable_extensions : Bool,
) -> String {
  join_parts(
    render_blocks(split_lines(input), links, tags, enable_extensions),
    "\n",
  )
}
