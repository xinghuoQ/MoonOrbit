///|
/// One source line plus the visual column its remaining text starts at.
///
/// `column` follows CommonMark tab-stop semantics (a tab advances to the next
/// multiple of four). Keeping the column with the text lets container markers
/// strip indentation without losing tab-stop alignment, while literal code
/// content keeps its internal tabs untouched.
priv struct SLine {
  text : String
  column : Int32
  line_no : Int32
  lazy_continuation : Bool
}

///|
fn make_line(text : String, column : Int32, line_no : Int32) -> SLine {
  { text, column, line_no, lazy_continuation: false }
}

///|
fn is_blank_line(line : SLine) -> Bool {
  is_blank_text(line.text)
}

///|
fn is_blank_text(text : String) -> Bool {
  let n = text.length()
  let mut i = 0
  while i < n {
    let c = char_at(text, i)
    if c != ' ' && c != '\t' {
      return false
    }
    i += 1
  }
  true
}

// ---------------------------------------------------------------------------
// Source preprocessing
// ---------------------------------------------------------------------------

///|
/// Normalize line endings and NUL characters before block parsing.
fn normalize_source(input : String) -> String {
  let sb = StringBuilder()
  // Iterate Unicode characters, not UTF-16 code units, so astral characters
  // survive the line-ending and NUL normalization pass.
  let chars = input.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if c == '\r' {
      if i + 1 < n && chars[i + 1] == '\n' {
        i += 2
      } else {
        i += 1
      }
      sb.write_char('\n')
    } else if c == '\u{0}' {
      sb.write_char('\u{FFFD}')
      i += 1
    } else {
      sb.write_char(c)
      i += 1
    }
  }
  sb.to_string()
}

///|
fn split_source_lines(source : String) -> Array[String] {
  let lines : Array[String] = []
  let n = source.length()
  let mut start = 0
  let mut i = 0
  while i < n {
    if char_at(source, i) == '\n' {
      lines.push(source[start:i].to_owned())
      start = i + 1
    }
    i += 1
  }
  if start < n {
    lines.push(source[start:n].to_owned())
  }
  lines
}

// ---------------------------------------------------------------------------
// Column-aware indentation helpers
// ---------------------------------------------------------------------------

///|
/// Columns of leading whitespace, index of the first non-whitespace character,
/// and the visual column at that character.
fn leading_info(line : SLine) -> (Int32, Int32, Int32) {
  let text = line.text
  let n = text.length()
  let mut columns = 0
  let mut i = 0
  let mut column = line.column
  while i < n {
    let c = char_at(text, i)
    if c == ' ' {
      columns += 1
      column += 1
      i += 1
    } else if c == '\t' {
      let width = 4 - column % 4
      columns += width
      column += width
      i += 1
    } else {
      break
    }
  }
  (columns, i, column)
}

///|
fn leading_columns(line : SLine) -> Int32 {
  leading_info(line).0
}

///|
/// Remove up to `count` columns of leading whitespace. A partially consumed
/// tab becomes spaces so the remainder keeps the same visual column.
fn strip_up_to_columns(line : SLine, count : Int32) -> SLine {
  let text = line.text
  let n = text.length()
  let mut consumed = 0
  let mut i = 0
  let mut column = line.column
  while i < n && consumed < count {
    let c = char_at(text, i)
    if c == ' ' {
      consumed += 1
      column += 1
      i += 1
    } else if c == '\t' {
      let width = 4 - column % 4
      if consumed + width <= count {
        consumed += width
        column += width
        i += 1
      } else {
        let take = count - consumed
        let remain = width - take
        let rest = String::make(remain, ' ') + text[i + 1:].to_owned()
        return {
          text: rest,
          column: column + take,
          line_no: line.line_no,
          lazy_continuation: line.lazy_continuation,
        }
      }
    } else {
      break
    }
  }
  {
    text: text[i:].to_owned(),
    column,
    line_no: line.line_no,
    lazy_continuation: line.lazy_continuation,
  }
}

///|
/// Remove every leading space/tab.
fn skip_indent(line : SLine) -> SLine {
  let (_, idx, column) = leading_info(line)
  {
    text: line.text[idx:].to_owned(),
    column,
    line_no: line.line_no,
    lazy_continuation: line.lazy_continuation,
  }
}

// ---------------------------------------------------------------------------
// Leaf block detection
// ---------------------------------------------------------------------------

///|
/// Thematic break: up to three spaces of indentation, then at least three
/// identical `*`, `-`, or `_` characters with only spaces/tabs between them.
fn thematic_break_marker(line : SLine) -> Bool {
  let text = line.text
  let (indent, idx, _) = leading_info(line)
  if indent > 3 || idx >= text.length() {
    return false
  }
  let marker = char_at(text, idx)
  if marker != '*' && marker != '-' && marker != '_' {
    return false
  }
  let mut count = 0
  let mut i = idx
  while i < text.length() {
    let c = char_at(text, i)
    if c == marker {
      count += 1
    } else if c != ' ' && c != '\t' {
      return false
    }
    i += 1
  }
  count >= 3
}

///|
fn setext_underline_level(line : SLine) -> Int? {
  let text = line.text
  let (indent, idx, _) = leading_info(line)
  if indent > 3 || idx >= text.length() {
    return None
  }
  let marker = char_at(text, idx)
  if marker != '=' && marker != '-' {
    return None
  }
  let mut i = idx
  while i < text.length() && char_at(text, i) == marker {
    i += 1
  }
  while i < text.length() {
    let c = char_at(text, i)
    if c != ' ' && c != '\t' {
      return None
    }
    i += 1
  }
  if marker == '=' {
    Some(1)
  } else {
    Some(2)
  }
}

///|
priv struct AtxHeading {
  level : Int
  content : String
}

///|
fn parse_atx_heading(line : SLine) -> AtxHeading? {
  let text = line.text
  let (indent, idx, _) = leading_info(line)
  if indent > 3 || idx >= text.length() {
    return None
  }
  let mut hashes = 0
  let mut i = idx
  while i < text.length() && char_at(text, i) == '#' && hashes < 7 {
    hashes += 1
    i += 1
  }
  if hashes == 0 || hashes > 6 {
    return None
  }
  if i < text.length() {
    let next = char_at(text, i)
    if next != ' ' && next != '\t' {
      return None
    }
  }
  while i < text.length() {
    let c = char_at(text, i)
    if c != ' ' && c != '\t' {
      break
    }
    i += 1
  }
  let mut content = trim_right_space(text[i:].to_owned())
  let mut end = content.length()
  while end > 0 && char_at(content, end - 1) == '#' {
    end -= 1
  }
  if end < content.length() {
    let boundary_ok = end == 0 ||
      char_at(content, end - 1) == ' ' ||
      char_at(content, end - 1) == '\t'
    if boundary_ok {
      content = trim_right_space(content[0:end].to_owned())
    }
  }
  Some({ level: hashes.to_int(), content })
}

///|
priv struct FenceOpen {
  marker : Char
  length : Int32
  indent : Int32
  info : String
}

///|
fn parse_fence_open(line : SLine) -> FenceOpen? {
  let text = line.text
  let (indent, idx, _) = leading_info(line)
  if indent > 3 || idx >= text.length() {
    return None
  }
  let marker = char_at(text, idx)
  if marker != '`' && marker != '~' {
    return None
  }
  let mut i = idx
  let mut run = 0
  while i < text.length() && char_at(text, i) == marker {
    run += 1
    i += 1
  }
  if run < 3 {
    return None
  }
  if marker == '`' {
    let mut j = i
    while j < text.length() {
      if char_at(text, j) == '`' {
        return None
      }
      j += 1
    }
  }
  Some({
    marker,
    length: run,
    indent,
    info: trim_space(text[i:].to_owned()),
  })
}

///|
fn is_fence_close(line : SLine, marker : Char, min_length : Int32) -> Bool {
  let text = line.text
  let (indent, idx, _) = leading_info(line)
  if indent > 3 || idx >= text.length() {
    return false
  }
  if char_at(text, idx) != marker {
    return false
  }
  let mut i = idx
  let mut run = 0
  while i < text.length() && char_at(text, i) == marker {
    run += 1
    i += 1
  }
  if run < min_length {
    return false
  }
  while i < text.length() {
    let c = char_at(text, i)
    if c != ' ' && c != '\t' {
      return false
    }
    i += 1
  }
  true
}

// ---------------------------------------------------------------------------
// Block quote and list markers
// ---------------------------------------------------------------------------

///|
fn strip_quote_marker(line : SLine) -> SLine? {
  let text = line.text
  let (indent, idx, column) = leading_info(line)
  if indent > 3 || idx >= text.length() || char_at(text, idx) != '>' {
    return None
  }
  let after = make_line(text[idx + 1:].to_owned(), column + 1, line.line_no)
  if after.text.length() > 0 {
    let c = char_at(after.text, 0)
    if c == ' ' || c == '\t' {
      return Some(strip_up_to_columns(after, 1))
    }
  }
  Some(after)
}

///|
priv struct ListMarker {
  ordered : Bool
  start : Int
  bullet : Char
  delimiter : Char
  content_indent : Int32
  content : SLine
  blank : Bool
}

///|
fn skip_space_tabs(text : String, from : Int32) -> Int32 {
  let n = text.length()
  let mut i = from
  while i < n {
    let c = char_at(text, i)
    if c != ' ' && c != '\t' {
      break
    }
    i += 1
  }
  i
}

///|
fn parse_list_marker(line : SLine) -> ListMarker? {
  let text = line.text
  let (indent, idx, column) = leading_info(line)
  if indent > 3 || idx >= text.length() {
    return None
  }
  let first = char_at(text, idx)
  let mut marker_width : Int32 = 0
  let mut ordered = false
  let mut start_num = 1
  let mut bullet = '\u{0}'
  let mut delimiter = '\u{0}'
  let mut marker_end = idx
  if first == '-' || first == '+' || first == '*' {
    bullet = first
    marker_width = 1
    marker_end = idx + 1
  } else {
    let mut i = idx
    while i < text.length() && i - idx < 9 && char_at(text, i).is_ascii_digit() {
      i += 1
    }
    if i == idx {
      return None
    }
    let delimiter_char = char_at(text, i)
    if delimiter_char != '.' && delimiter_char != ')' {
      return None
    }
    let digits = text[idx:i].to_owned()
    start_num = 0
    let mut d = 0
    while d < digits.length() {
      start_num = start_num * 10 + (char_at(digits, d).to_int() - 48)
      d += 1
    }
    ordered = true
    delimiter = delimiter_char
    marker_width = i - idx + 1
    marker_end = i + 1
  }
  if marker_end < text.length() {
    let next = char_at(text, marker_end)
    if next != ' ' && next != '\t' {
      return None
    }
  }
  let after_marker = make_line(
    text[marker_end:].to_owned(),
    column + marker_width,
    line.line_no,
  )
  let whitespace = leading_info(after_marker)
  let ws_columns = whitespace.0
  let ws_end = whitespace.1
  let content_base = indent + marker_width
  if ws_end >= after_marker.text.length() {
    let content_indent = content_base + 1
    return Some({
      ordered,
      start: start_num,
      bullet,
      delimiter,
      content_indent,
      content: make_line("", line.column + content_indent, line.line_no),
      blank: true,
    })
  }
  if ws_columns == 0 {
    return None
  }
  if ws_columns > 4 {
    let content_indent = content_base + 1
    return Some({
      ordered,
      start: start_num,
      bullet,
      delimiter,
      content_indent,
      content: strip_up_to_columns(after_marker, 1),
      blank: false,
    })
  }
  let content_indent = content_base + ws_columns
  Some({
    ordered,
    start: start_num,
    bullet,
    delimiter,
    content_indent,
    content: make_line(
      after_marker.text[ws_end:].to_owned(),
      after_marker.column + ws_columns,
      line.line_no,
    ),
    blank: false,
  })
}

// ---------------------------------------------------------------------------
// HTML blocks
// ---------------------------------------------------------------------------

///|
fn is_ascii_letter(c : Char) -> Bool {
  (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
}

///|
fn is_tag_name_char(c : Char) -> Bool {
  is_ascii_letter(c) || c.is_ascii_digit() || c == '-'
}

///|
fn is_attr_name_char(c : Char) -> Bool {
  is_ascii_letter(c) ||
  c.is_ascii_digit() ||
  c == '_' ||
  c == '.' ||
  c == ':' ||
  c == '-'
}

///|
fn starts_with_ci_at(text : String, at : Int32, prefix : String) -> Bool {
  if at + prefix.length() > text.length() {
    return false
  }
  let mut i = 0
  while i < prefix.length() {
    if char_at(text, at + i).to_ascii_lowercase() !=
      char_at(prefix, i).to_ascii_lowercase() {
      return false
    }
    i += 1
  }
  true
}

///|
fn contains_ci(text : String, needle : String) -> Bool {
  let n = text.length()
  let mut i = 0
  while i + needle.length() <= n {
    if starts_with_ci_at(text, i, needle) {
      return true
    }
    i += 1
  }
  false
}

///|
fn scan_tag_name(text : String, idx : Int32) -> Int32? {
  let n = text.length()
  if idx >= n || !is_ascii_letter(char_at(text, idx)) {
    return None
  }
  let mut i = idx + 1
  while i < n && is_tag_name_char(char_at(text, i)) {
    i += 1
  }
  Some(i)
}

///|
/// Whitespace inside a raw HTML tag may include line endings.
fn skip_html_whitespace(text : String, from : Int32) -> Int32 {
  let n = text.length()
  let mut i = from
  while i < n {
    let c = char_at(text, i)
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
      i += 1
    } else {
      break
    }
  }
  i
}

///|
fn scan_open_tag(text : String, idx : Int32) -> Int32? {
  let n = text.length()
  if idx >= n || char_at(text, idx) != '<' {
    return None
  }
  let name_end = match scan_tag_name(text, idx + 1) {
    Some(end) => end
    None => return None
  }
  let mut i = name_end
  while true {
    let before_whitespace = i
    i = skip_html_whitespace(text, i)
    let had_whitespace = i > before_whitespace
    if i >= n {
      return None
    }
    let c = char_at(text, i)
    if c == '>' {
      return Some(i + 1)
    }
    if c == '/' && i + 1 < n && char_at(text, i + 1) == '>' {
      return Some(i + 2)
    }
    // Attributes must be separated from the tag name and from each other by
    // whitespace; `<a href='x'title='y'>` is therefore not a raw tag.
    if !had_whitespace {
      return None
    }
    let attr_start = is_ascii_letter(c) || c == '_' || c == ':'
    if !attr_start {
      return None
    }
    i += 1
    while i < n && is_attr_name_char(char_at(text, i)) {
      i += 1
    }
    let equals_position = skip_html_whitespace(text, i)
    if equals_position < n && char_at(text, equals_position) == '=' {
      i = equals_position + 1
      i = skip_html_whitespace(text, i)
      if i >= n {
        return None
      }
      let quote = char_at(text, i)
      if quote == '"' || quote == '\'' {
        i += 1
        let mut closed = false
        while i < n {
          if char_at(text, i) == quote {
            i += 1
            closed = true
            break
          }
          i += 1
        }
        if !closed {
          return None
        }
      } else {
        let value_start = i
        while i < n {
          let v = char_at(text, i)
          if v == ' ' ||
            v == '\t' ||
            v == '\n' ||
            v == '\r' ||
            v == '"' ||
            v == '\'' ||
            v == '=' ||
            v == '<' ||
            v == '>' ||
            v == '`' {
            break
          }
          i += 1
        }
        if i == value_start {
          return None
        }
      }
    }
  }
  None
}

///|
fn scan_closing_tag(text : String, idx : Int32) -> Int32? {
  let n = text.length()
  if idx + 1 >= n || char_at(text, idx) != '<' || char_at(text, idx + 1) != '/' {
    return None
  }
  let name_end = match scan_tag_name(text, idx + 2) {
    Some(end) => end
    None => return None
  }
  let i = skip_html_whitespace(text, name_end)
  if i < n && char_at(text, i) == '>' {
    Some(i + 1)
  } else {
    None
  }
}

///|
fn html_type_1(text : String, idx : Int32) -> Bool {
  let tags : Array[String] = ["<pre", "<script", "<style", "<textarea"]
  let mut t = 0
  while t < tags.length() {
    let prefix = tags[t]
    if starts_with_ci_at(text, idx, prefix) {
      let after = idx + prefix.length()
      if after >= text.length() {
        return true
      }
      let c = char_at(text, after)
      if c == ' ' || c == '\t' || c == '>' {
        return true
      }
    }
    t += 1
  }
  false
}

///|
fn html_type_6(text : String, idx : Int32) -> Bool {
  let n = text.length()
  if idx >= n || char_at(text, idx) != '<' {
    return false
  }
  let mut i = idx + 1
  if i < n && char_at(text, i) == '/' {
    i += 1
  }
  let name_start = i
  if i >= n || !is_ascii_letter(char_at(text, i)) {
    return false
  }
  i += 1
  while i < n && is_tag_name_char(char_at(text, i)) {
    i += 1
  }
  let name = text[name_start:i].to_lower()
  let tags : Array[String] = [
    "address", "article", "aside", "base", "basefont", "blockquote", "body",
    "caption", "center", "col", "colgroup", "dd", "details", "dialog", "dir",
    "div", "dl", "dt", "fieldset", "figcaption", "figure", "footer", "form",
    "frame", "frameset", "h1", "h2", "h3", "h4", "h5", "h6", "head", "header",
    "hr", "html", "iframe", "legend", "li", "link", "main", "menu", "menuitem",
    "nav", "noframes", "ol", "optgroup", "option", "p", "param", "search",
    "section", "summary", "table", "tbody", "td", "tfoot", "th", "thead",
    "title", "tr", "track", "ul",
  ]
  let mut found = false
  let mut t = 0
  while t < tags.length() {
    if name == tags[t] {
      found = true
    }
    t += 1
  }
  if !found {
    return false
  }
  if i >= n {
    return true
  }
  let c = char_at(text, i)
  if c == ' ' || c == '\t' || c == '>' {
    return true
  }
  c == '/' && i + 1 < n && char_at(text, i + 1) == '>'
}

///|
fn html_type_7(text : String, idx : Int32) -> Bool {
  let n = text.length()
  let mut end : Int32 = -1
  let mut open_tag = false
  if idx + 1 < n && char_at(text, idx + 1) == '/' {
    match scan_closing_tag(text, idx) {
      Some(value) => end = value
      None => return false
    }
  } else {
    match scan_open_tag(text, idx) {
      Some(value) => {
        end = value
        open_tag = true
      }
      None => return false
    }
  }
  if open_tag {
    let name_end = match scan_tag_name(text, idx + 1) {
      Some(value) => value
      None => return false
    }
    let name = text[idx + 1:name_end].to_lower()
    if name == "pre" || name == "script" || name == "style" || name == "textarea" {
      return false
    }
  }
  let mut i = end
  while i < n {
    let c = char_at(text, i)
    if c != ' ' && c != '\t' {
      return false
    }
    i += 1
  }
  true
}

///|
fn html_block_start(line : SLine) -> Int? {
  let text = line.text
  let (indent, idx, _) = leading_info(line)
  if indent > 3 || idx >= text.length() {
    return None
  }
  if html_type_1(text, idx) {
    return Some(1)
  }
  if starts_with_ci_at(text, idx, "<!--") {
    return Some(2)
  }
  if starts_with_ci_at(text, idx, "<?") {
    return Some(3)
  }
  if starts_with_ci_at(text, idx, "<![CDATA[") {
    return Some(5)
  }
  if idx + 1 < text.length() &&
    char_at(text, idx) == '<' &&
    char_at(text, idx + 1) == '!' &&
    is_ascii_letter(char_at(text, idx + 2)) {
    return Some(4)
  }
  if html_type_6(text, idx) {
    return Some(6)
  }
  if html_type_7(text, idx) {
    return Some(7)
  }
  None
}

///|
fn html_block_end_condition(text : String, html_type : Int) -> Bool {
  if html_type == 1 {
    contains_ci(text, "</pre>") ||
    contains_ci(text, "</script>") ||
    contains_ci(text, "</style>") ||
    contains_ci(text, "</textarea>")
  } else if html_type == 2 {
    text.contains("-->")
  } else if html_type == 3 {
    text.contains("?>")
  } else if html_type == 4 {
    text.contains(">")
  } else if html_type == 5 {
    text.contains("]]>")
  } else {
    false
  }
}

// ---------------------------------------------------------------------------
// Link reference definitions
// ---------------------------------------------------------------------------

///|
fn fold_unicode_char(c : Char) -> Char {
  let code = c.to_int()
  if code >= 0x41 && code <= 0x5A {
    return (code + 32).unsafe_to_char()
  }
  if code >= 0xC0 && code <= 0xDE && code != 0xD7 {
    return (code + 32).unsafe_to_char()
  }
  if code >= 0x391 && code <= 0x3A9 {
    return (code + 32).unsafe_to_char()
  }
  if code >= 0x400 && code <= 0x40F {
    return (code + 80).unsafe_to_char()
  }
  if code >= 0x410 && code <= 0x42F {
    return (code + 32).unsafe_to_char()
  }
  c
}

///|
fn fold_label(s : String) -> String {
  let sb = StringBuilder()
  let n = s.length()
  let mut i = 0
  while i < n {
    let c = char_at(s, i)
    let code = c.to_int()
    if code == 0xDF || code == 0x1E9E {
      // LATIN SMALL/CAPITAL LETTER SHARP S folds to the two-character "ss".
      sb.write_string("ss")
      i += 1
    } else if code == 0x17F {
      sb.write_char('s')
      i += 1
    } else if code == 0x212A {
      sb.write_char('k')
      i += 1
    } else if code == 0x2126 {
      sb.write_char('\u{3C9}')
      i += 1
    } else if code == 0x212B {
      sb.write_char('\u{E5}')
      i += 1
    } else if code == 0x3C2 {
      sb.write_char('\u{3C3}')
      i += 1
    } else if c.to_int() > 0xFFFF {
      // `char_at` decoded a surrogate pair; copy both code units at once.
      sb.write_string(s[i:i + 2].to_owned())
      i += 2
    } else {
      sb.write_char(fold_unicode_char(c))
      i += 1
    }
  }
  sb.to_string()
}

///|
fn normalize_label(raw : String) -> String {
  let sb = StringBuilder()
  let n = raw.length()
  let mut i = 0
  let mut pending_space = false
  let mut started = false
  while i < n {
    let c = char_at(raw, i)
    if c == ' ' || c == '\t' || c == '\n' || c == '\r' {
      if started {
        pending_space = true
      }
      i += 1
    } else if c.to_int() > 0xFFFF {
      // `char_at` decoded a surrogate pair; copy both code units at once.
      if pending_space {
        sb.write_char(' ')
        pending_space = false
      }
      sb.write_string(raw[i:i + 2].to_owned())
      started = true
      i += 2
    } else {
      if pending_space {
        sb.write_char(' ')
        pending_space = false
      }
      sb.write_char(c)
      started = true
      i += 1
    }
  }
  fold_label(sb.to_string())
}

///|
priv struct RefDefResult {
  label : String
  destination : String
  title : String?
  next : Int32
}

///|
priv struct DestResult {
  value : String
  next : Int32
}

///|
fn parse_destination(text : String, from : Int32) -> DestResult? {
  let n = text.length()
  if from >= n {
    return None
  }
  let first = char_at(text, from)
  if first == '<' {
    let mut i = from + 1
    while i < n {
      let c = char_at(text, i)
      if c == '\\' && i + 1 < n {
        i += 2
      } else if c == '\n' || c == '<' {
        return None
      } else if c == '>' {
        return Some({
          value: decode_backslash_and_entities(text[from + 1:i].to_owned()),
          next: i + 1,
        })
      } else {
        i += 1
      }
    }
    None
  } else {
    let mut i = from
    let mut depth = 0
    while i < n {
      let c = char_at(text, i)
      if c == ' ' || c == '\t' || c == '\n' {
        break
      }
      if c == '\\' && i + 1 < n {
        i += 2
      } else {
        if c == '(' {
          depth += 1
        } else if c == ')' {
          if depth == 0 {
            return None
          }
          depth -= 1
        } else if (c.to_int() < 32 && c.to_int() != 0) ||
          c.to_int() == 127 {
          return None
        }
        i += 1
      }
    }
    if i == from || depth != 0 {
      return None
    }
    Some({
      value: decode_backslash_and_entities(text[from:i].to_owned()),
      next: i,
    })
  }
}

///|
priv struct TitleResult {
  value : String
  next : Int32
}

///|
fn parse_title(text : String, from : Int32) -> TitleResult? {
  let n = text.length()
  if from >= n {
    return None
  }
  let opener = char_at(text, from)
  if opener != '"' && opener != '\'' && opener != '(' {
    return None
  }
  let closer = if opener == '(' { ')' } else { opener }
  let mut i = from + 1
  while i < n {
    let c = char_at(text, i)
    if c == '\\' && i + 1 < n {
      i += 2
    } else if c == closer {
      let value = decode_backslash_and_entities(text[from + 1:i].to_owned())
      let mut next = skip_space_tabs(text, i + 1)
      if next < n && char_at(text, next) != '\n' {
        return None
      }
      if next < n {
        next += 1
      }
      return Some({ value, next })
    } else if opener == '(' && c == '(' {
      return None
    } else {
      i += 1
    }
  }
  None
}

///|
fn parse_ref_definition(text : String, pos : Int32) -> RefDefResult? {
  let n = text.length()
  if pos >= n || char_at(text, pos) != '[' {
    return None
  }
  let mut i = pos + 1
  let mut label_end : Int32 = -1
  let mut label_chars = 0
  while i < n {
    let c = char_at(text, i)
    if c == '\\' && i + 1 < n {
      label_chars += 2
      i += 2
    } else if c == '[' {
      return None
    } else if c == ']' {
      label_end = i
      i += 1
      break
    } else {
      label_chars += 1
      i += 1
    }
  }
  if label_end < 0 || label_chars > 999 {
    return None
  }
  if i >= n || char_at(text, i) != ':' {
    return None
  }
  i += 1
  i = skip_space_tabs(text, i)
  if i < n && char_at(text, i) == '\n' {
    i += 1
    i = skip_space_tabs(text, i)
  }
  let destination = match parse_destination(text, i) {
    Some(value) => value
    None => return None
  }
  let after_dest = destination.next
  let mut title_pos = skip_space_tabs(text, after_dest)
  let mut saw_space = title_pos > after_dest
  if title_pos < n && char_at(text, title_pos) == '\n' {
    saw_space = true
    title_pos += 1
    title_pos = skip_space_tabs(text, title_pos)
  }
  let mut title : String? = None
  let mut next : Int32 = -1
  if saw_space && title_pos < n {
    let opener = char_at(text, title_pos)
    if opener == '"' || opener == '\'' || opener == '(' {
      match parse_title(text, title_pos) {
        Some(value) => {
          title = Some(value.value)
          next = value.next
        }
        None => ()
      }
    }
  }
  // Reference labels match on the raw text between the brackets: backslash
  // escapes and entity references are not resolved before comparison.
  let label = normalize_label(text[pos + 1:label_end].to_owned())
  if label.length() == 0 {
    return None
  }
  if next >= 0 {
    Some({ label, destination: destination.value, title, next })
  } else {
    let mut fallback = skip_space_tabs(text, after_dest)
    if fallback < n && char_at(text, fallback) == '\n' {
      fallback += 1
    } else if fallback < n {
      return None
    }
    Some({
      label,
      destination: destination.value,
      title: None,
      next: fallback,
    })
  }
}

///|
/// Consume one or more link reference definitions from the start of paragraph
/// text. Returns how many paragraph lines were consumed and the remainder.
fn extract_definitions(text : String, refs : RefMap) -> (Int32, String) {
  let n = text.length()
  let mut pos = 0
  while pos < n {
    match parse_ref_definition(text, pos) {
      Some(definition) => {
        if definition.next <= pos {
          break
        }
        refs.add_definition(
          definition.label,
          definition.destination,
          definition.title,
        )
        pos = definition.next
      }
      None => break
    }
  }
  if pos == 0 {
    return (0, text)
  }
  let mut newlines = 0
  let mut i = 0
  while i < pos {
    if char_at(text, i) == '\n' {
      newlines += 1
    }
    i += 1
  }
  let consumed = if pos == n && char_at(text, pos - 1) != '\n' {
    newlines + 1
  } else {
    newlines
  }
  (consumed, text[pos:n].to_owned())
}

// ---------------------------------------------------------------------------
// Continuation tip tracking
// ---------------------------------------------------------------------------

///|
priv enum Tip {
  TipBlank
  TipParagraph
  TipOther
  TipFence(Char, Int32)
  TipHtml(Int32)
  TipCode
}

///|
fn tip_is_paragraph(tip : Tip) -> Bool {
  match tip {
    TipParagraph => true
    TipBlank => false
    TipOther => false
    TipCode => false
    TipFence(_, _) => false
    TipHtml(_) => false
  }
}

///|
fn update_tip(tip : Tip, line : SLine) -> Tip {
  match tip {
    TipFence(marker, length) =>
      if is_fence_close(line, marker, length) {
        TipOther
      } else {
        TipFence(marker, length)
      }
    TipHtml(html_type) =>
      if html_type <= 5 {
        if html_block_end_condition(line.text, html_type) {
          TipOther
        } else {
          TipHtml(html_type)
        }
      } else if is_blank_line(line) {
        TipOther
      } else {
        TipHtml(html_type)
      }
    _ => {
      if is_blank_line(line) {
        return TipBlank
      }
      let indent = leading_columns(line)
      if indent >= 4 {
        if tip_is_paragraph(tip) {
          return TipParagraph
        }
        return TipCode
      }
      match parse_fence_open(line) {
        Some(fence) => return TipFence(fence.marker, fence.length)
        None => ()
      }
      match html_block_start(line) {
        Some(html_type) =>
          if html_type == 7 && tip_is_paragraph(tip) {
            return TipParagraph
          } else {
            return TipHtml(html_type)
          }
        None => ()
      }
      if (parse_atx_heading(line) is Some(_)) || thematic_break_marker(line) {
        return TipOther
      }
      if tip_is_paragraph(tip) && (setext_underline_level(line) is Some(_)) {
        return TipOther
      }
      match strip_quote_marker(line) {
        Some(inner) => return update_tip(TipBlank, inner)
        None => ()
      }
      match parse_list_marker(line) {
        Some(marker) => return update_tip(TipBlank, marker.content)
        None => ()
      }
      TipParagraph
    }
  }
}

// ---------------------------------------------------------------------------
// Paragraph interruption
// ---------------------------------------------------------------------------

///|
fn interrupts_paragraph(line : SLine) -> Bool {
  if is_blank_line(line) {
    return true
  }
  let indent = leading_columns(line)
  if indent > 3 {
    return false
  }
  if (parse_fence_open(line) is Some(_)) ||
    (parse_atx_heading(line) is Some(_)) ||
    thematic_break_marker(line) {
    return true
  }
  if strip_quote_marker(line) is Some(_) {
    return true
  }
  match html_block_start(line) {
    Some(html_type) =>
      if html_type != 7 {
        return true
      }
    None => ()
  }
  match parse_list_marker(line) {
    Some(marker) =>
      if !marker.blank && (!marker.ordered || marker.start == 1) {
        return true
      }
    None => ()
  }
  false
}

// ---------------------------------------------------------------------------
// Leaf block parsers
// ---------------------------------------------------------------------------

///|
fn parse_indented_code(
  lines : Array[SLine],
  start : Int32,
  refs : RefMap,
) -> (BlockNode, Int32) {
  let n = lines.length()
  let content : Array[String] = []
  let blank_flags : Array[Bool] = []
  let mut j = start
  let mut last_content_line = lines[start].line_no
  while j < n {
    let line = lines[j]
    if is_blank_line(line) {
      content.push(strip_up_to_columns(line, 4).text)
      blank_flags.push(true)
      j += 1
    } else if leading_columns(line) >= 4 {
      content.push(strip_up_to_columns(line, 4).text)
      blank_flags.push(false)
      last_content_line = line.line_no
      j += 1
    } else {
      break
    }
  }
  while content.length() > 0 && blank_flags[blank_flags.length() - 1] {
    content.pop() |> ignore
    blank_flags.pop() |> ignore
  }
  let literal = if content.length() == 0 {
    ""
  } else {
    join_strings(content, "\n") + "\n"
  }
  let _ = refs
  (
    {
      block: CodeBlock(None, literal),
      start_line: lines[start].line_no,
      end_line: last_content_line,
    },
    j,
  )
}

///|
fn join_strings(parts : Array[String], separator : String) -> String {
  let sb = StringBuilder()
  let mut i = 0
  while i < parts.length() {
    if i > 0 {
      sb.write_string(separator)
    }
    sb.write_string(parts[i])
    i += 1
  }
  sb.to_string()
}

///|
fn parse_fenced_code(
  lines : Array[SLine],
  start : Int32,
  fence : FenceOpen,
  refs : RefMap,
) -> (BlockNode, Int32) {
  let n = lines.length()
  let content : Array[String] = []
  let mut j = start + 1
  let mut end_line = lines[start].line_no
  while j < n {
    let line = lines[j]
    if is_fence_close(line, fence.marker, fence.length) {
      end_line = line.line_no
      j += 1
      break
    }
    content.push(strip_up_to_columns(line, fence.indent).text)
    end_line = line.line_no
    j += 1
  }
  let literal = if content.length() == 0 {
    ""
  } else {
    join_strings(content, "\n") + "\n"
  }
  let info = if fence.info.length() == 0 {
    None
  } else {
    Some(fence.info)
  }
  let _ = refs
  (
    {
      block: CodeBlock(info, literal),
      start_line: lines[start].line_no,
      end_line,
    },
    j,
  )
}

///|
fn parse_html_block(
  lines : Array[SLine],
  start : Int32,
  html_type : Int,
  refs : RefMap,
) -> (BlockNode, Int32) {
  let n = lines.length()
  let raw : Array[String] = []
  let mut j = start
  let mut end_line = lines[start].line_no
  while j < n {
    let line = lines[j]
    if html_type >= 6 && is_blank_line(line) {
      break
    }
    raw.push(line.text)
    end_line = line.line_no
    j += 1
    if html_type <= 5 && html_block_end_condition(line.text, html_type) {
      break
    }
  }
  let _ = refs
  (
    {
      block: HtmlBlock(join_strings(raw, "\n")),
      start_line: lines[start].line_no,
      end_line,
    },
    j,
  )
}

// ---------------------------------------------------------------------------
// Paragraph parser
// ---------------------------------------------------------------------------

///|
fn parse_paragraph(
  lines : Array[SLine],
  start : Int32,
  refs : RefMap,
  options : ParseOptions,
) -> (Array[BlockNode], Int32) {
  let n = lines.length()
  let content : Array[String] = []
  let content_lines : Array[SLine] = []
  let mut j = start
  let mut underline_level : Int? = None
  while j < n {
    let line = lines[j]
    if !line.lazy_continuation {
      if is_blank_line(line) {
        break
      }
      if j > start {
        match setext_underline_level(line) {
          Some(level) => {
            underline_level = Some(level)
            break
          }
          None => ()
        }
        if interrupts_paragraph(line) ||
          (options.footnotes && footnote_definition(line) is Some(_)) {
          break
        }
      }
    }
    let stripped = skip_indent(line)
    content.push(stripped.text)
    content_lines.push(stripped)
    j += 1
  }
  let text = join_strings(content, "\n")
  let (consumed, remaining) = extract_definitions(text, refs)
  if trim_space(remaining).length() == 0 {
    return ([], j)
  }
  let block_text = trim_right_space(remaining)
  let consumed_lines = consumed.to_int()
  let start_index = if consumed_lines < content_lines.length() {
    consumed_lines
  } else {
    content_lines.length() - 1
  }
  let start_line = content_lines[start_index].line_no
  let end_line = content_lines[content_lines.length() - 1].line_no
  match underline_level {
    Some(level) => {
      let node = {
        block: Heading(level, block_text),
        start_line,
        end_line: lines[j].line_no,
      }
      ([node], j + 1)
    }
    None => {
      let node = { block: Paragraph(block_text), start_line, end_line }
      ([node], j)
    }
  }
}

// ---------------------------------------------------------------------------
// Container parsers
// ---------------------------------------------------------------------------

///|
fn parse_block_quote(
  lines : Array[SLine],
  start : Int32,
  refs : RefMap,
  options : ParseOptions,
) -> (BlockNode, Int32) {
  let n = lines.length()
  let inner : Array[SLine] = []
  let mut j = start
  let mut tip = TipBlank
  while j < n {
    let line = lines[j]
    match strip_quote_marker(line) {
      Some(stripped) => {
        inner.push(stripped)
        tip = update_tip(tip, stripped)
        j += 1
      }
      None => {
        if is_blank_line(line) {
          break
        }
        if tip_is_paragraph(tip) &&
          (line.lazy_continuation || !interrupts_paragraph(line)) {
          let lazy_line = {
            text: line.text,
            column: line.column,
            line_no: line.line_no,
            lazy_continuation: true,
          }
          inner.push(lazy_line)
          j += 1
        } else {
          break
        }
      }
    }
  }
  let header = if options.callouts { callout_header(inner[0]) } else { None }
  let body = if header is Some(_) { inner[1:].to_owned() } else { inner }
  let (children, _) = parse_blocks(body, refs, options)
  let end_line = if j > start {
    lines[j - 1].line_no
  } else {
    lines[start].line_no
  }
  (
    {
      block: match header {
        Some(h) => Callout(h, children)
        None => BlockQuote(children)
      },
      start_line: lines[start].line_no,
      end_line,
    },
    j,
  )
}

///|
priv struct ItemCollect {
  lines : Array[SLine]
  next : Int32
  end_line : Int32
}

///|
fn collect_list_item(
  lines : Array[SLine],
  marker_index : Int32,
  marker : ListMarker,
) -> ItemCollect {
  let n = lines.length()
  let item_lines : Array[SLine] = [marker.content]
  let mut tip = update_tip(TipBlank, marker.content)
  let mut has_content = !is_blank_text(marker.content.text)
  let mut end_line = lines[marker_index].line_no
  let mut j = marker_index + 1
  while j < n {
    let line = lines[j]
    if is_blank_line(line) {
      let mut k = j
      while k < n && is_blank_line(lines[k]) {
        k += 1
      }
      if !has_content {
        return { lines: item_lines, next: k, end_line }
      }
      if k >= n {
        return { lines: item_lines, next: k, end_line }
      }
      let next_line = lines[k]
      let next_indent = leading_columns(next_line)
      if next_indent < marker.content_indent {
        return { lines: item_lines, next: k, end_line }
      }
      while j < k {
        let blank = lines[j]
        item_lines.push({
          text: "",
          column: blank.column,
          line_no: blank.line_no,
          lazy_continuation: false,
        })
        tip = TipBlank
        j += 1
      }
      let stripped = strip_up_to_columns(next_line, marker.content_indent)
      item_lines.push(stripped)
      tip = update_tip(tip, stripped)
      has_content = true
      end_line = next_line.line_no
      j = k + 1
    } else {
      let indent = leading_columns(line)
      if indent >= marker.content_indent {
        let stripped = strip_up_to_columns(line, marker.content_indent)
        item_lines.push(stripped)
        tip = update_tip(tip, stripped)
        has_content = true
        end_line = line.line_no
        j += 1
      } else {
        let is_thematic = indent <= 3 && thematic_break_marker(line)
        let is_marker = indent <= 3 && (parse_list_marker(line) is Some(_))
        if is_thematic || is_marker {
          return { lines: item_lines, next: j, end_line }
        }
        if tip_is_paragraph(tip) &&
          (line.lazy_continuation || !interrupts_paragraph(line)) {
          item_lines.push({
            text: line.text,
            column: line.column,
            line_no: line.line_no,
            lazy_continuation: true,
          })
          end_line = line.line_no
          j += 1
        } else {
          return { lines: item_lines, next: j, end_line }
        }
      }
    }
  }
  { lines: item_lines, next: j, end_line }
}

///|
fn list_is_tight(items : Array[BlockNode], has_internal_blank : Bool) -> Bool {
  let mut tight = if has_internal_blank { false } else { true }
  let mut i = 0
  while i < items.length() {
    let item = items[i]
    match item.block {
      ListItemBlock(children) => {
        let mut c = 1
        while c < children.length() {
          if children[c - 1].end_line + 1 < children[c].start_line {
            tight = false
          }
          c += 1
        }
      }
      _ => ()
    }
    if i > 0 && items[i - 1].end_line + 1 < item.start_line {
      tight = false
    }
    i += 1
  }
  tight
}

///|
fn parse_list(
  lines : Array[SLine],
  start : Int32,
  first_marker : ListMarker,
  refs : RefMap,
  options : ParseOptions,
) -> (BlockNode, Int32) {
  let n = lines.length()
  let items : Array[BlockNode] = []
  let mut j = start
  let mut list_end = lines[start].line_no
  let mut has_internal_blank = false
  while j < n {
    let line = lines[j]
    let indent = leading_columns(line)
    if indent <= 3 && thematic_break_marker(line) {
      break
    }
    let marker = match parse_list_marker(line) {
      Some(value) => value
      None => break
    }
    let same_list = marker.ordered == first_marker.ordered &&
      (if marker.ordered {
        marker.delimiter == first_marker.delimiter
      } else {
        marker.bullet == first_marker.bullet
      })
    if !same_list {
      break
    }
    let collected = collect_list_item(lines, j, marker)
    let (children, item_blank) = parse_blocks(collected.lines, refs, options)
    if item_blank {
      has_internal_blank = true
    }
    items.push({
      block: ListItemBlock(children),
      start_line: line.line_no,
      end_line: collected.end_line,
    })
    list_end = collected.end_line
    j = collected.next
  }
  let info : ListInfo = {
    ordered: first_marker.ordered,
    start: first_marker.start,
    tight: list_is_tight(items, has_internal_blank),
  }
  (
    {
      block: ListBlock(info, items),
      start_line: lines[start].line_no,
      end_line: list_end,
    },
    j,
  )
}

// ---------------------------------------------------------------------------
// Block dispatch
// ---------------------------------------------------------------------------

///|
fn parse_blocks(
  lines : Array[SLine],
  refs : RefMap,
  options : ParseOptions,
) -> (Array[BlockNode], Bool) {
  let blocks : Array[BlockNode] = []
  let n = lines.length()
  let mut i = 0
  let mut pending_blank = false
  let mut seen_content = false
  let mut direct_blank = false
  while i < n {
    let line = lines[i]
    if !line.lazy_continuation && is_blank_line(line) {
      pending_blank = true
      i += 1
    } else {
      if pending_blank && seen_content {
        direct_blank = true
      }
      pending_blank = false
      seen_content = true
      if !line.lazy_continuation && thematic_break_marker(line) {
        blocks.push({
          block: ThematicBreak,
          start_line: line.line_no,
          end_line: line.line_no,
        })
        i += 1
      } else if !line.lazy_continuation && (parse_atx_heading(line) is Some(_)) {
        let heading = parse_atx_heading(line).unwrap()
        blocks.push({
          block: Heading(heading.level, heading.content),
          start_line: line.line_no,
          end_line: line.line_no,
        })
        i += 1
      } else if !line.lazy_continuation && (parse_fence_open(line) is Some(_)) {
        let fence = parse_fence_open(line).unwrap()
        let (node, next) = parse_fenced_code(lines, i, fence, refs)
        blocks.push(node)
        i = next
      } else if !line.lazy_continuation && (html_block_start(line) is Some(_)) {
        let html_type = html_block_start(line).unwrap()
        let (node, next) = parse_html_block(lines, i, html_type, refs)
        blocks.push(node)
        i = next
      } else if !line.lazy_continuation && leading_columns(line) >= 4 {
        let (node, next) = parse_indented_code(lines, i, refs)
        blocks.push(node)
        i = next
      } else if !line.lazy_continuation && (strip_quote_marker(line) is Some(_)) {
        let (node, next) = parse_block_quote(lines, i, refs, options)
        blocks.push(node)
        i = next
      } else if !line.lazy_continuation && (parse_list_marker(line) is Some(_)) {
        let marker = parse_list_marker(line).unwrap()
        let (node, next) = parse_list(lines, i, marker, refs, options)
        blocks.push(node)
        i = next
      } else if options.footnotes &&
        !line.lazy_continuation &&
        footnote_definition(line) is Some(_) {
        i = collect_footnote(lines, i, refs)
      } else if options.gfm &&
        !line.lazy_continuation &&
        (table_start(lines, i) is Some(_)) {
        let table = table_start(lines, i).unwrap()
        let (node, next) = parse_table(lines, i, table)
        blocks.push(node)
        i = next
      } else {
        let (nodes, next) = parse_paragraph(lines, i, refs, options)
        let mut k = 0
        while k < nodes.length() {
          blocks.push(nodes[k])
          k += 1
        }
        i = next
      }
    }
  }
  (blocks, direct_blank)
}

///|
/// Preprocess the source and build its block tree.
fn parse_document_blocks(
  input : String,
  options : ParseOptions,
) -> (Array[BlockNode], RefMap, Metadata) {
  let normalized = normalize_source(input)
  let raw_lines = split_source_lines(normalized)
  let lines : Array[SLine] = []
  let meta = read_metadata(raw_lines, options.frontmatter)
  let mut i = meta.end_line
  while i < raw_lines.length() {
    lines.push(make_line(raw_lines[i], 0, i))
    i += 1
  }
  let refs = RefMap::new()
  let (blocks, _) = parse_blocks(lines, refs, options)
  (blocks, refs, meta)
}
