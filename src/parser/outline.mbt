///|
#derive(ToJson)
pub struct HeadingInfo {
  level : Int32
  text : String
  id : String
}

///|
#derive(ToJson)
pub struct DocumentStats {
  words : Int32
  chars : Int32
  heading_count : Int32
  reading_minutes : Int32
}

///|
priv struct Outline {
  headings : Array[HeadingInfo]
  next_suffix : Map[String, Int32]
}

///|
/// Only editor Heading nodes call this. Reserve generated footnote anchors
/// and probe the whole namespace, including literal titles like "Intro 2".
fn Outline::add(self : Outline, level : Int32, text : String) -> String {
  let slug = StringBuilder()
  let mut gap = false
  for c in text.to_lower() {
    if c.is_ascii_alphabetic() || c.is_ascii_digit() || han(c) {
      if gap && !slug.is_empty() {
        slug.write_char('-')
      }
      slug.write_char(c)
      gap = false
    } else {
      gap = true
    }
  }
  let raw = slug.to_string()
  let base = if raw == "" {
    "section"
  } else if raw.has_prefix("fn-") || raw.has_prefix("fnref-") {
    "section-" + raw
  } else {
    raw
  }
  let mut id = base
  let mut suffix = self.next_suffix.get(base).unwrap_or(2)
  while self.next_suffix.contains(id) {
    id = base + "-" + suffix.to_string()
    suffix += 1
  }
  self.next_suffix[id] = 2
  self.next_suffix[base] = suffix
  self.headings.push({ level, text, id, })
  id
}

///|
fn han(c : Char) -> Bool {
  let n = c.to_int()
  is_cjk(c) || (n >= 0x20000 && n <= 0x2FA1F) || (n >= 0x30000 && n <= 0x323AF)
}

///|
/// Project editor tokens to their visible text. Scan tags before decoding
/// entities so literal markup in code spans survives. Skip generated numbering.
fn visible_text(html : String) -> String {
  let out = StringBuilder()
  let mut i = 0
  while i < html.length() {
    let c = char_at(html, i)
    if c == '<' {
      if starts_with_at(html, i, "<a class=\"footnote-backref\"") {
        if html[i:].find("</a>") is Some(offset) {
          i += offset + 4
          continue
        }
      }
      if starts_with_at(html, i, "<sup class=\"footnote-ref\">") {
        if html[i:].find("</sup>") is Some(offset) {
          i += offset + 6
          continue
        }
      }
      if cm_scan_inline_html(html, i) is Some(end) {
        if starts_with_at(html, i, "<section") ||
          starts_with_at(html, i, "</li>") ||
          starts_with_at(html, i, "</td>") ||
          starts_with_at(html, i, "</th>") ||
          starts_with_at(html, i, "</summary>") ||
          starts_with_at(html, i, "</div>") ||
          starts_with_at(html, i, "<br") {
          out.write_char('\n')
        }
        i = end
        continue
      }
    } else if c == '&' {
      if decode_entity_at(html, i) is Some((value, end)) {
        out.write_string(value)
        i = end
        continue
      }
    }
    out.write_char(c)
    i += if c.is_bmp() { 1 } else { 2 }
  }
  out.to_string()
}

///|
fn document_stats(body : String, heading_count : Int32) -> DocumentStats {
  let mut words = 0
  let mut chars = 0
  let mut in_word = false
  for c in visible_text(body).trim() {
    chars += 1
    if han(c) {
      words += 1
      in_word = false
    } else if c.is_ascii_alphabetic() || c.is_ascii_digit() {
      if !in_word {
        words += 1
      }
      in_word = true
    } else {
      in_word = false
    }
  }
  let reading_minutes = if body.is_empty() {
    0
  } else if words == 0 {
    1
  } else {
    (words + 299) / 300
  }
  { words, chars, heading_count, reading_minutes, }
}
