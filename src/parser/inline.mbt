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
fn trim_right_space(s : String) -> String {
  let mut end = s.length()
  while end > 0 && is_space_char(char_at(s, end - 1)) {
    end -= 1
  }
  s[0:end].to_owned()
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

///|
/// Whether a character can be backslash-escaped in CommonMark.
fn is_ascii_punctuation(c : Char) -> Bool {
  let n = c.to_int()
  (n >= 0x21 && n <= 0x2F) ||
  (n >= 0x3A && n <= 0x40) ||
  (n >= 0x5B && n <= 0x60) ||
  (n >= 0x7B && n <= 0x7E)
}

///|
/// Apply CommonMark backslash escapes: a backslash before ASCII punctuation
/// is removed; a backslash before anything else stays literal.
fn unescape_backslashes(s : String) -> String {
  let sb = StringBuilder()
  let chars = s.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if c == '\\' && i + 1 < n && is_ascii_punctuation(chars[i + 1]) {
      sb.write_char(chars[i + 1])
      i += 2
    } else {
      sb.write_char(c)
      i += 1
    }
  }
  sb.to_string()
}

///|
fn write_escaped_mode(sb : StringBuilder, c : Char, escape_quote : Bool) -> Unit {
  if c == '&' {
    sb.write_string("&amp;")
  } else if c == '<' {
    sb.write_string("&lt;")
  } else if c == '>' {
    sb.write_string("&gt;")
  } else if escape_quote && c == '"' {
    sb.write_string("&quot;")
  } else {
    sb.write_char(c)
  }
}

///|
fn write_escaped(sb : StringBuilder, c : Char) -> Unit {
  write_escaped_mode(sb, c, false)
}

///|
fn escape_html(s : String) -> String {
  let sb = StringBuilder()
  let chars = s.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    write_escaped(sb, chars[i])
    i += 1
  }
  sb.to_string()
}

///|
fn escape_html_commonmark(s : String) -> String {
  let sb = StringBuilder()
  let chars = s.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    write_escaped_mode(sb, chars[i], true)
    i += 1
  }
  sb.to_string()
}

///|
fn escape_attr(s : String) -> String {
  let sb = StringBuilder()
  let chars = s.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    if c == '"' {
      sb.write_string("&quot;")
    } else {
      write_escaped(sb, c)
    }
    i += 1
  }
  sb.to_string()
}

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
  let converted = if raw.contains("\n") {
    let sb = StringBuilder()
    let chars = raw.to_array()
    let k_max = chars.length()
    let mut k = 0
    while k < k_max {
      let c = chars[k]
      if c == '\n' {
        sb.write_char(' ')
      } else {
        sb.write_char(c)
      }
      k += 1
    }
    sb.to_string()
  } else {
    raw
  }
  let raw = converted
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

///|
fn is_word_char(c : Char) -> Bool {
  c.is_ascii_alphabetic() || c.is_ascii_digit() || c.to_int() > 127
}

///|
fn tilde_run_len(text : String, start : Int32) -> Int32 {
  let n = text.length()
  let mut count = 0
  let mut i = start
  while i < n && char_at(text, i) == '~' {
    count += 1
    i += 1
  }
  count
}

///|
/// Find the closing tilde run for GFM strikethrough.
///
/// The closing run must match the opening length and must not be preceded by
/// whitespace. Code spans, wikilinks, raw inline HTML, and backslash-escaped
/// tildes are skipped so a marker inside them cannot close the span.
fn find_del_close(text : String, from : Int32, run : Int32) -> Int32? {
  let n = text.length()
  let mut i = from
  while i < n {
    let c = char_at(text, i)
    if c == '\\' && i + 1 < n {
      let next = char_at(text, i + 1)
      if next == '\\' || next == '~' {
        i += 2
      } else {
        i += 1
      }
    } else if c == '`' {
      let span = backtick_run_len(text, i)
      match find_code_span_close(text, i + span, span) {
        Some(close) => i = close + span
        None => i += span
      }
    } else if c == '[' && i + 1 < n && char_at(text, i + 1) == '[' {
      match find_wiki_close(text, i + 2) {
        Some(close) => i = close + 2
        None => i += 1
      }
    } else if c == '<' {
      match cm_scan_inline_html(text, i) {
        Some(end) => i = end
        None => i += 1
      }
    } else if c == '~' {
      let candidate = tilde_run_len(text, i)
      if candidate == run && i > from && !is_space_char(char_at(text, i - 1)) {
        return Some(i)
      }
      i += candidate
    } else {
      i += 1
    }
  }
  None
}

///|
fn underscore_run_len(text : String, start : Int32) -> Int32 {
  let n = text.length()
  let mut count = 0
  let mut i = start
  while i < n && char_at(text, i) == '_' {
    count += 1
    i += 1
  }
  count
}

///|
fn can_open_underscore(text : String, start : Int32, run : Int32) -> Bool {
  let after = start + run
  if after >= text.length() || is_space_char(char_at(text, after)) {
    return false
  }
  if start > 0 && is_word_char(char_at(text, start - 1)) {
    return false
  }
  true
}

///|
fn can_close_underscore(text : String, start : Int32, run : Int32) -> Bool {
  if start == 0 || is_space_char(char_at(text, start - 1)) {
    return false
  }
  let after = start + run
  if after < text.length() && is_word_char(char_at(text, after)) {
    return false
  }
  true
}

///|
fn find_underscore_close(
  text : String,
  from : Int32,
  run : Int32,
) -> Int32? {
  let n = text.length()
  let mut i = from
  while i < n {
    if char_at(text, i) == '_' {
      let candidate = underscore_run_len(text, i)
      if candidate == run && can_close_underscore(text, i, run) {
        return Some(i)
      }
      i += candidate
    } else {
      i += 1
    }
  }
  None
}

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

///|
fn starts_with_at(text : String, at : Int32, needle : String) -> Bool {
  if at + needle.length() > text.length() {
    return false
  }
  let mut i = 0
  while i < needle.length() {
    if char_at(text, at + i) != char_at(needle, i) {
      return false
    }
    i += 1
  }
  true
}

///|
fn find_sequence_from(
  text : String,
  from : Int32,
  needle : String,
) -> Int32? {
  let n = text.length()
  let mut i = from
  while i + needle.length() <= n {
    if starts_with_at(text, i, needle) {
      return Some(i)
    }
    i += 1
  }
  None
}

///|
/// Match a complete raw HTML construct starting at `<`. Returns the index just
/// after it, or `None` when the text is ordinary `<` content.
fn parse_inline_html(text : String, start : Int32) -> Int32? {
  let n = text.length()
  if start >= n || char_at(text, start) != '<' {
    return None
  }
  if starts_with_at(text, start, "<!--") {
    match find_sequence_from(text, start + 4, "-->") {
      Some(end) => return Some(end + 3)
      None => return None
    }
  }
  if starts_with_at(text, start, "<![CDATA[") {
    match find_sequence_from(text, start + 9, "]]>") {
      Some(end) => return Some(end + 3)
      None => return None
    }
  }
  if starts_with_at(text, start, "<?") {
    match find_sequence_from(text, start + 2, "?>") {
      Some(end) => return Some(end + 2)
      None => return None
    }
  }
  if start + 1 < n && char_at(text, start + 1) == '!' {
    match find_char_from(text, start + 2, '>') {
      Some(end) => return Some(end + 1)
      None => return None
    }
  }
  if start + 1 < n && char_at(text, start + 1) == '/' {
    match scan_closing_tag(text, start) {
      Some(end) => return Some(end)
      None => return None
    }
  }
  scan_open_tag(text, start)
}

///|
fn percent_hex(sb : StringBuilder, byte : Int) -> Unit {
  let digits = "0123456789ABCDEF"
  sb.write_char('%')
  sb.write_char(char_at(digits, (byte >> 4) & 0xF))
  sb.write_char(char_at(digits, byte & 0xF))
}

///|
fn uri_char_allowed(c : Char) -> Bool {
  c.is_ascii_alphabetic() ||
  c.is_ascii_digit() ||
  c == '-' ||
  c == '.' ||
  c == '_' ||
  c == '~' ||
  c == ':' ||
  c == '/' ||
  c == '?' ||
  c == '#' ||
  c == '@' ||
  c == '!' ||
  c == '$' ||
  c == '&' ||
  c == '\'' ||
  c == '(' ||
  c == ')' ||
  c == '*' ||
  c == '+' ||
  c == ',' ||
  c == ';' ||
  c == '=' ||
  c == '%'
}

///|
/// Percent-encode a link destination for an HTML `href` attribute.
fn encode_uri(uri : String) -> String {
  let sb = StringBuilder()
  let chars = uri.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    let c = chars[i]
    let code = c.to_int()
    if code <= 0x7F {
      if uri_char_allowed(c) {
        sb.write_char(c)
      } else {
        percent_hex(sb, code)
      }
    } else if code <= 0x7FF {
      percent_hex(sb, 0xC0 | (code >> 6))
      percent_hex(sb, 0x80 | (code & 0x3F))
    } else if code <= 0xFFFF {
      percent_hex(sb, 0xE0 | (code >> 12))
      percent_hex(sb, 0x80 | ((code >> 6) & 0x3F))
      percent_hex(sb, 0x80 | (code & 0x3F))
    } else {
      percent_hex(sb, 0xF0 | (code >> 18))
      percent_hex(sb, 0x80 | ((code >> 12) & 0x3F))
      percent_hex(sb, 0x80 | ((code >> 6) & 0x3F))
      percent_hex(sb, 0x80 | (code & 0x3F))
    }
    i += 1
  }
  sb.to_string()
}

///|
/// Each editor inline block starts outside any preceding raw HTML element.
fn render_inline(
  text : String,
  ctx : EditorContext,
  enable_extensions : Bool,
) -> String {
  ctx.html_tags.clear()
  render_inline_mode(text, ctx, enable_extensions, None, false)
}

///|
/// Render inline text for CommonMark output, resolving reference links,
/// processing backslash escapes and hard breaks, and passing raw inline HTML
/// through unchanged.
fn render_inline_commonmark(text : String, refs : RefMap) -> String {
  render_cm_inlines(parse_cm_inline(text, refs))
}

///|
fn render_inline_mode(
  text : String,
  ctx : EditorContext,
  enable_extensions : Bool,
  refs : RefMap?,
  commonmark : Bool,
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
          let code = normalize_code_span(text[i + run:close].to_owned())
          sb.write_string("<code>")
          if commonmark {
            sb.write_string(escape_html_commonmark(code))
          } else {
            sb.write_string(escape_html(code))
          }
          sb.write_string("</code>")
          i = close + run
        }
        None => {
          let mut k = 0
          while k < run {
            write_escaped_mode(sb, '`', commonmark)
            k += 1
          }
          i += run
        }
      }
    } else if commonmark &&
      c == '\\' &&
      i + 1 < n &&
      char_at(text, i + 1) == '\n' {
      sb.write_string("<br />\n")
      i += 2
    } else if commonmark && c == '\\' && i + 1 < n &&
      is_ascii_punctuation(char_at(text, i + 1)) {
      write_escaped_mode(sb, char_at(text, i + 1), commonmark)
      i += 2
    } else if commonmark && c == ' ' {
      let mut run = 0
      while i + run < n && char_at(text, i + run) == ' ' {
        run += 1
      }
      let after = i + run
      if after < n && char_at(text, after) == '\n' {
        if run >= 2 {
          sb.write_string("<br />\n")
        } else {
          sb.write_string("\n")
        }
        i = after + 1
      } else {
        let mut k = 0
        while k < run {
          sb.write_char(' ')
          k += 1
        }
        i = after
      }
    } else if commonmark && c == '<' {
      match parse_inline_html(text, i) {
        Some(end) => {
          sb.write_string(text[i:end].to_owned())
          i = end
        }
        None => {
          write_escaped_mode(sb, c, commonmark)
          i += 1
        }
      }
    } else if !commonmark && c == '<' {
      // Raw inline HTML in the Obsidian-style renderer passes through
      // untouched, so wikilinks or tags written inside a tag, comment, or
      // processing instruction are never extracted as note metadata.
      match cm_scan_inline_html(text, i) {
        Some(end) => {
          track_html_element(ctx, text, i, end)
          sb.write_string(text[i:end].to_owned())
          i = end
        }
        None => {
          write_escaped_mode(sb, c, commonmark)
          i += 1
        }
      }
    } else if enable_extensions &&
      c == '[' &&
      char_at(text, i + 1) == '^' &&
      ctx.html_tags.is_empty() &&
      !ctx.definitions.is_empty() {
      match footnote_label(text, i) {
        Some((label, next)) if ctx.definitions.contains(label) => {
          sb.write_string(render_footnote_ref(ctx, label))
          i = next
        }
        _ => {
          sb.write_char(c)
          i += 1
        }
      }
    } else if enable_extensions && c == '[' && char_at(text, i + 1) == '[' {
      match parse_wiki_link(text, i) {
        Some((target, alias_opt, next)) => {
          record_link(ctx.links, target, alias_opt)
          sb.write_string(wiki_link_html(target, alias_opt))
          i = next
        }
        None => {
          write_escaped_mode(sb, c, commonmark)
          i += 1
        }
      }
    } else if c == '[' {
      match parse_markdown_link(text, i) {
        Some((label, url, next)) => {
          let href = if commonmark { encode_uri(url) } else { url }
          sb.write_string("<a href=\"")
          sb.write_string(escape_attr(href))
          sb.write_string("\">")
          sb.write_string(
            render_inline_mode(label, ctx, enable_extensions, refs, commonmark),
          )
          sb.write_string("</a>")
          i = next
        }
        None => {
          match render_reference_link(text, i, refs, commonmark) {
            Some((
              label,
              destination,
              title,
              next,
            )) => {
              sb.write_string("<a href=\"")
              sb.write_string(escape_attr(destination))
              sb.write_string("\"")
              match title {
                Some(value) => {
                  sb.write_string(" title=\"")
                  sb.write_string(escape_attr(value))
                  sb.write_string("\"")
                }
                None => ()
              }
              sb.write_string(">")
              sb.write_string(
                render_inline_mode(
                  label, ctx, enable_extensions, refs, commonmark,
                ),
              )
              sb.write_string("</a>")
              i = next
            }
            None => {
              write_escaped(sb, c)
              i += 1
        }
            }
          }
      }
    } else if c == '*' && char_at(text, i + 1) == '*' {
      match find_bold_close(text, i + 2, enable_extensions) {
        Some(close) => {
          if close > i + 2 {
            sb.write_string("<strong>")
            sb.write_string(
              render_inline_mode(
                text[i + 2:close].to_owned(),
                ctx,
                enable_extensions,
                refs,
                commonmark,
              ),
            )
            sb.write_string("</strong>")
            i = close + 2
          } else {
            write_escaped_mode(sb, c, commonmark)
            i += 1
        }
          }
        None => {
          write_escaped_mode(sb, c, commonmark)
          i += 1
        }
      }
    } else if c == '*' {
      match find_italic_close(text, i + 1, enable_extensions) {
        Some(close) => {
          if close > i + 1 {
            sb.write_string("<em>")
            sb.write_string(
              render_inline_mode(
                text[i + 1:close].to_owned(),
                ctx,
                enable_extensions,
                refs,
                commonmark,
              ),
            )
            sb.write_string("</em>")
            i = close + 1
          } else {
            write_escaped_mode(sb, c, commonmark)
            i += 1
          }
        }
        None => {
          write_escaped_mode(sb, c, commonmark)
          i += 1
        }
      }
    } else if commonmark && c == '_' {
      let run = underscore_run_len(text, i)
      let use_run = if run >= 2 { 2 } else { 1 }
      if can_open_underscore(text, i, use_run) {
        match find_underscore_close(text, i + use_run, use_run) {
          Some(close) =>
            if close > i + use_run {
              let tag = if use_run == 2 { "strong" } else { "em" }
              sb.write_string("<" + tag + ">")
              sb.write_string(
                render_inline_mode(
                  text[i + use_run:close].to_owned(),
                  ctx,
                  enable_extensions,
                  refs,
                  commonmark,
                ),
              )
              sb.write_string("</" + tag + ">")
              i = close + use_run
            } else {
              write_escaped_mode(sb, c, commonmark)
              i += 1
            }
          None => {
            write_escaped_mode(sb, c, commonmark)
            i += 1
          }
        }
      } else {
        write_escaped_mode(sb, c, commonmark)
        i += 1
      }
    } else if enable_extensions && !commonmark && c == '~' {
      let run = tilde_run_len(text, i)
      let delimiter = if run >= 2 { 2 } else { 1 }
      let content_start = i + delimiter
      if content_start < n && !is_space_char(char_at(text, content_start)) {
        match find_del_close(text, content_start, delimiter) {
          Some(close) => {
            sb.write_string("<del>")
            sb.write_string(
              render_inline_mode(
                text[content_start:close].to_owned(),
                ctx,
                enable_extensions,
                refs,
                commonmark,
              ),
            )
            sb.write_string("</del>")
            i = close + delimiter
          }
          None => {
            write_escaped_mode(sb, c, commonmark)
            i += 1
          }
        }
      } else {
        write_escaped_mode(sb, c, commonmark)
        i += 1
      }
    } else if enable_extensions && c == '#' && is_tag_boundary(text, i) {
      match scan_tag(text, i) {
        Some((tag, next)) => {
          sb.write_char('#')
          sb.write_string(escape_html(tag))
          if !contains_tag(ctx.tags, tag) {
            ctx.tags.push(tag)
          }
          i = next
        }
        None => {
          write_escaped_mode(sb, c, commonmark)
          i += 1
        }
      }
    } else if c.to_int() > 0xFFFF {
      // `char_at` decodes a surrogate pair into one code point; advance past
      // both UTF-16 code units so the low surrogate is not visited again.
      write_escaped_mode(sb, c, commonmark)
      i += 2
    } else {
      write_escaped_mode(sb, c, commonmark)
      i += 1
    }
  }
  sb.to_string()
}

///|
/// Find the next unescaped `]`, treating a backslash-escaped bracket as
/// literal label text.
fn find_closing_bracket(text : String, from : Int32) -> Int32? {
  let n = text.length()
  let mut i = from
  while i < n {
    let c = char_at(text, i)
    if c == '\\' && i + 1 < n {
      i += 2
    } else if c == ']' {
      return Some(i)
    } else {
      i += 1
    }
  }
  None
}

///|
/// Try to resolve `[text]`, `[text][]`, or `[text][label]` against the
/// document's link reference definitions.
fn render_reference_link(
  text : String,
  start : Int32,
  refs : RefMap?,
  commonmark : Bool,
) -> (String, String, String?, Int32)? {
  if !commonmark {
    return None
  }
  let definitions = match refs {
    Some(value) => value
    None => return None
  }
  let n = text.length()
  let bracket = match find_closing_bracket(text, start + 1) {
    Some(value) => value
    None => return None
  }
  let label = text[start + 1:bracket].to_owned()
  let mut reference = label
  let mut next = bracket + 1
  if next < n && char_at(text, next) == '[' {
    let second = match find_closing_bracket(text, next + 1) {
      Some(value) => value
      None => return None
    }
    let inner = text[next + 1:second].to_owned()
    if inner.length() > 0 {
      reference = inner
    }
    next = second + 1
  }
  let key = normalize_label(unescape_backslashes(reference))
  match definitions.defs.get(key) {
    Some(definition) =>
      Some((
        label,
        encode_uri(definition.destination),
        definition.title,
        next,
      ))
    None => None
  }
}
