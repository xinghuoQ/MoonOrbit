///|
/// Inline nodes produced by the CommonMark 0.31.2 inline parser.
///
/// The tree is rendered either as HTML or, for image descriptions, as plain
/// text. Emphasis markers are resolved into explicit nodes before rendering,
/// so paired markers never leak into the output while unmatched markers stay
/// as literal text.
priv enum CMInline {
  CMInlineText(String)
  CMInlineCode(String)
  CMInlineRawHtml(String)
  CMInlineSoftBreak
  CMInlineHardBreak
  CMInlineEmph(Array[CMInline])
  CMInlineStrong(Array[CMInline])
  CMInlineLink(String, String?, Array[CMInline])
  CMInlineImage(String, String?, Array[CMInline])
}

///|
/// Flat tokens collected while scanning inline source.
///
/// Delimiter runs stay separate until the emphasis pass runs; links and images
/// carry already-built child trees because bracket matching defines a
/// boundary beyond which emphasis cannot pair.
priv enum CMAtom {
  CMTextAtom(String)
  CMCodeAtom(String)
  CMRawHtmlAtom(String)
  CMSoftBreakAtom
  CMHardBreakAtom
  CMDelimAtom(Char, Int32, Bool, Bool)
  CMLinkAtom(String, String?, Array[CMInline])
  CMImageAtom(String, String?, Array[CMInline])
}

///|
/// One open `[` or `![` waiting for its closing bracket.
priv struct CMBracket {
  atom_index : Int32
  source_start : Int32
  is_image : Bool
}

///|
/// Parsed inline link target `(destination "title")`.
priv struct CMTarget {
  destination : String
  title : String?
  next : Int32
}

///|
/// Parsed inline link title.
priv struct CMTitle {
  value : String
  next : Int32
}

// ---------------------------------------------------------------------------
// Unicode classification and small text helpers
// ---------------------------------------------------------------------------

///|
/// CommonMark's "Unicode whitespace" definition: the Unicode Zs category plus
/// tab, line feed, form feed, and carriage return.
fn cm_is_whitespace(c : Char) -> Bool {
  if c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\u{0C}' {
    return true
  }
  let n = c.to_int()
  n == 0xA0 ||
  n == 0x1680 ||
  (n >= 0x2000 && n <= 0x200A) ||
  n == 0x202F ||
  n == 0x205F ||
  n == 0x3000
}

///|
/// CommonMark's "Unicode punctuation" definition: ASCII punctuation plus the
/// common Unicode punctuation blocks used by prose and CJK text.
///
/// Symbols such as `£` (currency) and `€` (currency) are deliberately not
/// punctuation: they participate in emphasis flanking as ordinary characters.
fn cm_is_punctuation(c : Char) -> Bool {
  if is_ascii_punctuation(c) {
    return true
  }
  let n = c.to_int()
  if n < 0x80 {
    return false
  }
  if n == 0xA1 ||
    n == 0xA7 ||
    n == 0xAB ||
    n == 0xB6 ||
    n == 0xB7 ||
    n == 0xBB ||
    n == 0xBF {
    return true
  }
  // CommonMark 0.31.2 counts both Unicode P (punctuation) and S (symbol)
  // categories as punctuation. Currency and mathematical symbols therefore
  // participate in flanking the same way `$` does.
  if (n >= 0xA2 && n <= 0xA6) ||
    n == 0xA8 ||
    n == 0xA9 ||
    n == 0xAC ||
    n == 0xAE ||
    n == 0xAF ||
    n == 0xB0 ||
    n == 0xB1 ||
    n == 0xB4 ||
    n == 0xB8 ||
    n == 0xD7 ||
    n == 0xF7 {
    return true
  }
  if (n >= 0x20A0 && n <= 0x20CF) ||
    (n >= 0x2100 && n <= 0x214F) ||
    (n >= 0x2190 && n <= 0x23FF) ||
    (n >= 0x2500 && n <= 0x27BF) ||
    (n >= 0x2900 && n <= 0x2BFF) ||
    (n >= 0x1F000 && n <= 0x1FAFF) {
    return true
  }
  if n == 0x37E || n == 0x387 {
    return true
  }
  if n >= 0x2000 && n <= 0x206F {
    if n <= 0x200A || n == 0x2028 || n == 0x2029 || n == 0x202F || n == 0x205F {
      return false
    }
    if (n >= 0x200B && n <= 0x200F) ||
      (n >= 0x202A && n <= 0x202E) ||
      (n >= 0x2060 && n <= 0x2064) ||
      (n >= 0x2066 && n <= 0x206F) {
      return false
    }
    return true
  }
  if n >= 0x3001 && n <= 0x303F {
    return true
  }
  if (n >= 0xFF01 && n <= 0xFF0F) ||
    (n >= 0xFF1A && n <= 0xFF20) ||
    (n >= 0xFF3B && n <= 0xFF40) ||
    (n >= 0xFF5B && n <= 0xFF65) {
    return true
  }
  if (n >= 0x055A && n <= 0x055F) || (n >= 0x0589 && n <= 0x058A) {
    return true
  }
  if n == 0x05BE ||
    n == 0x05C0 ||
    n == 0x05C3 ||
    n == 0x05C6 ||
    (n >= 0x05F3 && n <= 0x05F4) {
    return true
  }
  if (n >= 0x0609 && n <= 0x060A) ||
    (n >= 0x060C && n <= 0x060D) ||
    n == 0x061B ||
    (n >= 0x061D && n <= 0x061F) ||
    (n >= 0x066A && n <= 0x066D) ||
    n == 0x06D4 {
    return true
  }
  if (n >= 0x0964 && n <= 0x0965) || n == 0x0970 {
    return true
  }
  if n == 0x0E4F || (n >= 0x0E5A && n <= 0x0E5B) {
    return true
  }
  false
}

///|
fn cm_char_string(c : Char) -> String {
  let sb = StringBuilder()
  sb.write_char(c)
  sb.to_string()
}

///|
fn cm_marker_run_len(text : String, start : Int32) -> Int32 {
  let n = text.length()
  let marker = char_at(text, start)
  let mut count = 0
  let mut i = start
  while i < n && char_at(text, i) == marker {
    count += 1
    i += 1
  }
  count
}

///|
/// Append a literal text atom.
///
/// Text atoms are deliberately not merged with a preceding text atom: an open
/// bracket is represented by its own text atom, and the bracket index must
/// stay stable so link children can be sliced from the token array.
fn cm_push_text(atoms : Array[CMAtom], value : String) -> Unit {
  if value.length() == 0 {
    return
  }
  atoms.push(CMTextAtom(value))
}

///|
/// Count literal spaces immediately before `end`; line endings ignore them and
/// two or more turn the break into a hard break.
fn cm_count_trailing_spaces(text : String, end : Int32) -> Int32 {
  let mut count = 0
  let mut i = end
  while i > 0 && char_at(text, i - 1) == ' ' {
    count += 1
    i -= 1
  }
  count
}

///|
/// Remove `count` literal spaces from the end of the collected atoms.
fn cm_trim_trailing_spaces(atoms : Array[CMAtom], count : Int32) -> Unit {
  let mut remaining = count
  while remaining > 0 && atoms.length() > 0 {
    let last = atoms.length() - 1
    match atoms[last] {
      CMTextAtom(value) => {
        let mut keep = value.length()
        while keep > 0 && remaining > 0 && char_at(value, keep - 1) == ' ' {
          keep -= 1
          remaining -= 1
        }
        if keep == 0 {
          atoms.pop() |> ignore
        } else {
          atoms[last] = CMTextAtom(value[0:keep].to_owned())
          remaining = 0
        }
      }
      _ => remaining = 0
    }
  }
}

// ---------------------------------------------------------------------------
// Emphasis flanking rules
// ---------------------------------------------------------------------------

///|
/// Decode the Unicode code point that precedes `index`, treating a surrogate
/// pair as one character.
fn cm_char_before(text : String, index : Int32) -> Char {
  if index <= 0 {
    return ' '
  }
  let units = text.code_units()
  let last = units.unsafe_get(index - 1)
  if last.is_trailing_surrogate() && index >= 2 {
    let first = units.unsafe_get(index - 2)
    if first.is_leading_surrogate() {
      return cm_surrogate_pair(first, last)
    }
  }
  last.to_int().unsafe_to_char()
}

///|
/// Decode the Unicode code point that starts at `index`.
fn cm_char_after(text : String, index : Int32) -> Char {
  let n = text.length()
  if index >= n {
    return ' '
  }
  let units = text.code_units()
  let first = units.unsafe_get(index)
  if first.is_leading_surrogate() && index + 1 < n {
    let last = units.unsafe_get(index + 1)
    if last.is_trailing_surrogate() {
      return cm_surrogate_pair(first, last)
    }
  }
  first.to_int().unsafe_to_char()
}

///|
fn cm_surrogate_pair(first : UInt16, last : UInt16) -> Char {
  let code = 0x10000 +
    ((first.to_int() - 0xD800) << 10) +
    (last.to_int() - 0xDC00)
  code.unsafe_to_char()
}

///|
/// Compute whether a delimiter run can open and/or close emphasis.
///
/// The rules are the CommonMark 0.31.2 left/right-flanking definitions with
/// the additional underscore restrictions that keep intraword underscores
/// literal.
fn cm_delimiter_flanking(
  text : String,
  start : Int32,
  run : Int32,
  marker : Char,
) -> (Bool, Bool) {
  let before = cm_char_before(text, start)
  let after = cm_char_after(text, start + run)
  let before_whitespace = cm_is_whitespace(before)
  let after_whitespace = cm_is_whitespace(after)
  let before_punctuation = cm_is_punctuation(before)
  let after_punctuation = cm_is_punctuation(after)
  let left_flanking = !after_whitespace &&
    (!after_punctuation || before_whitespace || before_punctuation)
  let right_flanking = !before_whitespace &&
    (!before_punctuation || after_whitespace || after_punctuation)
  if marker == '*' {
    (left_flanking, right_flanking)
  } else {
    let can_open = left_flanking && (!right_flanking || before_punctuation)
    let can_close = right_flanking && (!left_flanking || after_punctuation)
    (can_open, can_close)
  }
}

// ---------------------------------------------------------------------------
// Autolinks and raw inline HTML
// ---------------------------------------------------------------------------

///|
/// Scan `<scheme:...>` as an absolute-URI autolink.
fn cm_scan_uri_autolink(text : String, start : Int32) -> (String, Int32)? {
  let n = text.length()
  if start + 1 >= n || !is_ascii_letter(char_at(text, start + 1)) {
    return None
  }
  let mut i = start + 1
  while i < n && cm_is_uri_scheme_char(char_at(text, i)) {
    i += 1
  }
  let scheme_length = i - (start + 1)
  if scheme_length < 2 || scheme_length > 32 {
    return None
  }
  if i >= n || char_at(text, i) != ':' {
    return None
  }
  let content_start = i + 1
  i = content_start
  while i < n {
    let c = char_at(text, i)
    if c == '>' {
      // The link label and href both keep the scheme prefix.
      return Some((text[start + 1:i].to_owned(), i + 1))
    }
    let code = c.to_int()
    if code == 0 {
      // A decoded low-surrogate index reads back as NUL; it is ordinary text.
      i += 1
    } else if c == '<' || code <= 0x20 || code == 0x7F {
      return None
    } else {
      i += 1
    }
  }
  None
}

///|
fn cm_is_ascii_alphanumeric(c : Char) -> Bool {
  c.is_ascii_alphabetic() || c.is_ascii_digit()
}

///|
fn cm_is_uri_scheme_char(c : Char) -> Bool {
  c.is_ascii_alphabetic() ||
  c.is_ascii_digit() ||
  c == '+' ||
  c == '.' ||
  c == '-'
}

///|
fn cm_is_email_local_char(c : Char) -> Bool {
  c.is_ascii_alphabetic() ||
  c.is_ascii_digit() ||
  c == '.' ||
  c == '!' ||
  c == '#' ||
  c == '$' ||
  c == '%' ||
  c == '&' ||
  c == '\'' ||
  c == '*' ||
  c == '+' ||
  c == '/' ||
  c == '=' ||
  c == '?' ||
  c == '^' ||
  c == '_' ||
  c == '`' ||
  c == '{' ||
  c == '|' ||
  c == '}' ||
  c == '~' ||
  c == '-'
}

///|
/// Scan `<local@domain>` as an email autolink.
fn cm_scan_email_autolink(text : String, start : Int32) -> (String, Int32)? {
  let n = text.length()
  let mut i = start + 1
  let local_start = i
  while i < n && cm_is_email_local_char(char_at(text, i)) {
    i += 1
  }
  if i == local_start || i >= n || char_at(text, i) != '@' {
    return None
  }
  i += 1
  let mut labels = 0
  while true {
    let label_start = i
    while i < n &&
          (
            cm_is_ascii_alphanumeric(char_at(text, i)) ||
            char_at(text, i) == '-'
          ) {
      i += 1
    }
    let length = i - label_start
    if length == 0 || length > 63 {
      return None
    }
    if !cm_is_ascii_alphanumeric(char_at(text, label_start)) ||
      !cm_is_ascii_alphanumeric(char_at(text, i - 1)) {
      return None
    }
    labels += 1
    if i < n && char_at(text, i) == '.' {
      i += 1
    } else {
      break
    }
  }
  if labels == 0 || i >= n || char_at(text, i) != '>' {
    return None
  }
  Some((text[start + 1:i].to_owned(), i + 1))
}

///|
/// Scan an HTML comment per CommonMark 0.31.2: the short forms `<!-->` and
/// `<!--->` are complete comments, and the long form is `<!--` followed by
/// any text that does not contain `-->`, then `-->`.
fn cm_scan_html_comment(text : String, start : Int32) -> Int32? {
  if starts_with_at(text, start, "<!--->") {
    return Some(start + 6)
  }
  if starts_with_at(text, start, "<!-->") {
    return Some(start + 5)
  }
  if !starts_with_at(text, start, "<!--") {
    return None
  }
  match find_sequence_from(text, start + 4, "-->") {
    Some(end) => Some(end + 3)
    None => None
  }
}

///|
/// Scan one raw inline HTML construct starting at `<`.
fn cm_scan_inline_html(text : String, start : Int32) -> Int32? {
  let n = text.length()
  if start >= n || char_at(text, start) != '<' {
    return None
  }
  if starts_with_at(text, start, "<!--") {
    return cm_scan_html_comment(text, start)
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
  if start + 2 < n &&
    char_at(text, start + 1) == '!' &&
    is_ascii_letter(char_at(text, start + 2)) {
    match find_char_from(text, start + 2, '>') {
      Some(end) => return Some(end + 1)
      None => return None
    }
  }
  if start + 1 < n && char_at(text, start + 1) == '/' {
    return scan_closing_tag(text, start)
  }
  scan_open_tag(text, start)
}

// ---------------------------------------------------------------------------
// Link destinations, titles, and reference labels
// ---------------------------------------------------------------------------

///|
/// Skip spaces and tabs, optionally crossing one line ending.
fn cm_skip_spnl(text : String, from : Int32) -> Int32 {
  let n = text.length()
  let mut i = from
  while i < n && (char_at(text, i) == ' ' || char_at(text, i) == '\t') {
    i += 1
  }
  if i < n && char_at(text, i) == '\n' {
    i += 1
    while i < n && (char_at(text, i) == ' ' || char_at(text, i) == '\t') {
      i += 1
    }
  }
  i
}

///|
fn cm_scan_angle_destination(text : String, start : Int32) -> (String, Int32)? {
  let n = text.length()
  let mut i = start + 1
  while i < n {
    let c = char_at(text, i)
    if c == '\\' && i + 1 < n && is_ascii_punctuation(char_at(text, i + 1)) {
      i += 2
    } else if c == '\n' || c == '<' {
      return None
    } else if c == '>' {
      return Some((text[start + 1:i].to_owned(), i + 1))
    } else {
      i += 1
    }
  }
  None
}

///|
fn cm_scan_title(text : String, start : Int32) -> CMTitle? {
  let n = text.length()
  if start >= n {
    return None
  }
  let opener = char_at(text, start)
  if opener != '"' && opener != '\'' && opener != '(' {
    return None
  }
  let closer = if opener == '(' { ')' } else { opener }
  let mut i = start + 1
  while i < n {
    let c = char_at(text, i)
    if c == '\\' && i + 1 < n && is_ascii_punctuation(char_at(text, i + 1)) {
      i += 2
    } else if c == closer {
      return Some({ value: text[start + 1:i].to_owned(), next: i + 1, })
    } else if opener == '(' && c == '(' {
      return None
    } else {
      i += 1
    }
  }
  None
}

///|
/// Parse an inline link destination and optional title after `(`.
fn cm_parse_inline_target(text : String, open_paren : Int32) -> CMTarget? {
  let n = text.length()
  let mut i = cm_skip_spnl(text, open_paren + 1)
  let mut destination_raw = ""
  if i < n && char_at(text, i) == '<' {
    match cm_scan_angle_destination(text, i) {
      Some(result) => {
        destination_raw = result.0
        i = result.1
      }
      None => return None
    }
  } else {
    let start = i
    let mut depth = 0
    while i < n {
      let c = char_at(text, i)
      if c == '\\' && i + 1 < n && is_ascii_punctuation(char_at(text, i + 1)) {
        i += 2
      } else if c == '(' {
        depth += 1
        i += 1
      } else if c == ')' {
        if depth == 0 {
          break
        }
        depth -= 1
        i += 1
      } else if c.to_int() == 0 {
        // A decoded low-surrogate index reads back as NUL; keep scanning.
        i += 1
      } else if c.to_int() <= 0x20 || c.to_int() == 0x7F {
        break
      } else {
        i += 1
      }
    }
    if depth != 0 {
      return None
    }
    destination_raw = text[start:i].to_owned()
  }
  let mut after_destination = cm_skip_spnl(text, i)
  let mut title_raw : String? = None
  if after_destination < n &&
    (
      char_at(text, after_destination) == '"' ||
      char_at(text, after_destination) == '\'' ||
      char_at(text, after_destination) == '('
    ) {
    match cm_scan_title(text, after_destination) {
      Some(parsed) => {
        title_raw = Some(parsed.value)
        after_destination = cm_skip_spnl(text, parsed.next)
      }
      None => ()
    }
  }
  if after_destination >= n || char_at(text, after_destination) != ')' {
    return None
  }
  Some({
    destination: decode_backslash_and_entities(destination_raw),
    title: match title_raw {
      Some(value) => Some(decode_backslash_and_entities(value))
      None => None
    },
    next: after_destination + 1,
  })
}

///|
/// Scan a reference label beginning after `[`. Returns the index of the
/// closing `]`, or `None` when the label contains an unescaped opening bracket
/// or never closes.
fn cm_parse_reference_label(text : String, start : Int32) -> Int32? {
  let n = text.length()
  let mut i = start
  while i < n {
    let c = char_at(text, i)
    if c == '\\' && i + 1 < n && is_ascii_punctuation(char_at(text, i + 1)) {
      i += 2
    } else if c == '[' {
      return None
    } else if c == ']' {
      return Some(i)
    } else {
      i += 1
    }
  }
  None
}

///|
/// A reference label must contain at least one non-whitespace character and
/// no more than 999 characters.
fn cm_label_is_valid(label : String) -> Bool {
  if label.length() > 999 {
    return false
  }
  let mut i = 0
  while i < label.length() {
    let c = char_at(label, i)
    if c != ' ' && c != '\t' && c != '\n' && c != '\r' {
      return true
    }
    i += 1
  }
  false
}

// ---------------------------------------------------------------------------
// Inline scanner
// ---------------------------------------------------------------------------

///|
fn cm_is_special_inline_char(c : Char) -> Bool {
  c == '\\' ||
  c == '`' ||
  c == '&' ||
  c == '<' ||
  c == '[' ||
  c == ']' ||
  c == '!' ||
  c == '*' ||
  c == '_' ||
  c == '\n'
}

///|
/// Copy a range of atoms into a fresh array.
fn cm_copy_atoms(
  atoms : Array[CMAtom],
  start : Int32,
  end : Int32,
) -> Array[CMAtom] {
  let result : Array[CMAtom] = []
  let mut i = start
  while i < end {
    result.push(atoms[i])
    i += 1
  }
  result
}

///|
/// Turn a matched bracket pair into a link or image atom, build its child
/// tree, and apply the rule that links may not contain other links.
fn cm_finish_bracket(
  atoms : Array[CMAtom],
  brackets : Array[CMBracket],
  bracket_active : Array[Bool],
  opener : CMBracket,
  destination : String,
  title : String?,
) -> Unit {
  let children_atoms = cm_copy_atoms(
    atoms,
    opener.atom_index + 1,
    atoms.length(),
  )
  let children = build_cm_inline(children_atoms)
  atoms.truncate(opener.atom_index)
  if opener.is_image {
    atoms.push(CMImageAtom(destination, title, children))
  } else {
    atoms.push(CMLinkAtom(destination, title, children))
    // Links may not contain links: deactivate every earlier link opener while
    // leaving image openers active, because image descriptions may contain
    // links.
    let mut i = 0
    while i < bracket_active.length() {
      if !brackets[i].is_image {
        bracket_active[i] = false
      }
      i += 1
    }
  }
}

///|
/// Handle `]` at `pos`: return the next source index after the bracket and
/// append either a literal `]` or a completed link/image atom.
fn cm_handle_close_bracket(
  text : String,
  pos : Int32,
  atoms : Array[CMAtom],
  brackets : Array[CMBracket],
  bracket_active : Array[Bool],
  refs : RefMap,
) -> Int32 {
  let n = text.length()
  if brackets.length() == 0 {
    cm_push_text(atoms, "]")
    return pos + 1
  }
  let last = brackets.length() - 1
  let opener = brackets[last]
  let was_active = bracket_active[last]
  brackets.pop() |> ignore
  bracket_active.pop() |> ignore
  if !was_active {
    cm_push_text(atoms, "]")
    return pos + 1
  }
  if pos + 1 < n && char_at(text, pos + 1) == '(' {
    match cm_parse_inline_target(text, pos + 1) {
      Some(target) => {
        cm_finish_bracket(
          atoms,
          brackets,
          bracket_active,
          opener,
          target.destination,
          target.title,
        )
        return target.next
      }
      None => ()
    }
  }
  let raw_text = text[opener.source_start:pos].to_owned()
  let mut reference = raw_text
  let mut next = pos + 1
  if pos + 1 < n && char_at(text, pos + 1) == '[' {
    match cm_parse_reference_label(text, pos + 2) {
      Some(close) => {
        let inner = text[pos + 2:close].to_owned()
        if inner.length() > 0 {
          reference = inner
        }
        next = close + 1
      }
      None => ()
    }
  }
  if cm_label_is_valid(reference) {
    let key = normalize_label(reference)
    match refs.defs.get(key) {
      Some(definition) => {
        cm_finish_bracket(
          atoms,
          brackets,
          bracket_active,
          opener,
          definition.destination,
          definition.title,
        )
        return next
      }
      None => ()
    }
  }
  cm_push_text(atoms, "]")
  pos + 1
}

///|
/// Scan inline source into flat atoms, resolving links and images as brackets
/// close.
fn scan_cm_atoms(text : String, refs : RefMap) -> Array[CMAtom] {
  let atoms : Array[CMAtom] = []
  let brackets : Array[CMBracket] = []
  let bracket_active : Array[Bool] = []
  let n = text.length()
  let mut i = 0
  while i < n {
    let c = char_at(text, i)
    if c == '\\' {
      if i + 1 < n && char_at(text, i + 1) == '\n' {
        atoms.push(CMHardBreakAtom)
        i += 2
      } else if i + 1 < n && is_ascii_punctuation(char_at(text, i + 1)) {
        cm_push_text(atoms, cm_char_string(char_at(text, i + 1)))
        i += 2
      } else {
        cm_push_text(atoms, "\\")
        i += 1
      }
    } else if c == '`' {
      let run = backtick_run_len(text, i)
      match find_code_span_close(text, i + run, run) {
        Some(close) => {
          atoms.push(
            CMCodeAtom(normalize_code_span(text[i + run:close].to_owned())),
          )
          i = close + run
        }
        None => {
          cm_push_text(atoms, text[i:i + run].to_owned())
          i += run
        }
      }
    } else if c == '&' {
      match decode_entity_at(text, i) {
        Some(result) => {
          cm_push_text(atoms, result.0)
          i = result.1
        }
        None => {
          cm_push_text(atoms, "&")
          i += 1
        }
      }
    } else if c == '<' {
      match cm_scan_uri_autolink(text, i) {
        Some(result) => {
          atoms.push(CMLinkAtom(result.0, None, [CMInlineText(result.0)]))
          i = result.1
        }
        None =>
          match cm_scan_email_autolink(text, i) {
            Some(result) => {
              atoms.push(
                CMLinkAtom("mailto:" + result.0, None, [CMInlineText(result.0)]),
              )
              i = result.1
            }
            None =>
              match cm_scan_inline_html(text, i) {
                Some(end) => {
                  atoms.push(CMRawHtmlAtom(text[i:end].to_owned()))
                  i = end
                }
                None => {
                  cm_push_text(atoms, "<")
                  i += 1
                }
              }
          }
      }
    } else if c == '!' {
      if i + 1 < n && char_at(text, i + 1) == '[' {
        let atom_index = atoms.length()
        atoms.push(CMTextAtom("!["))
        brackets.push({ atom_index, source_start: i + 2, is_image: true, })
        bracket_active.push(true)
        i += 2
      } else {
        cm_push_text(atoms, "!")
        i += 1
      }
    } else if c == '[' {
      let atom_index = atoms.length()
      atoms.push(CMTextAtom("["))
      brackets.push({ atom_index, source_start: i + 1, is_image: false, })
      bracket_active.push(true)
      i += 1
    } else if c == ']' {
      i = cm_handle_close_bracket(
        text, i, atoms, brackets, bracket_active, refs,
      )
    } else if c == '*' || c == '_' {
      let run = cm_marker_run_len(text, i)
      let flanking = cm_delimiter_flanking(text, i, run, c)
      atoms.push(CMDelimAtom(c, run, flanking.0, flanking.1))
      i += run
    } else if c == '\n' {
      let spaces = cm_count_trailing_spaces(text, i)
      cm_trim_trailing_spaces(atoms, spaces)
      if spaces >= 2 {
        atoms.push(CMHardBreakAtom)
      } else {
        atoms.push(CMSoftBreakAtom)
      }
      i += 1
    } else {
      let start = i
      while i < n && !cm_is_special_inline_char(char_at(text, i)) {
        i += 1
      }
      cm_push_text(atoms, text[start:i].to_owned())
    }
  }
  atoms
}

///|
/// Parse one run of inline Markdown into a renderable CommonMark tree.
fn parse_cm_inline(text : String, refs : RefMap) -> Array[CMInline] {
  build_cm_inline(scan_cm_atoms(text, refs))
}

// ---------------------------------------------------------------------------
// Rendering
// ---------------------------------------------------------------------------

///|
/// Render an inline tree as CommonMark-compatible HTML.
fn render_cm_inlines(nodes : Array[CMInline]) -> String {
  let sb = StringBuilder()
  render_cm_inlines_into(sb, nodes)
  sb.to_string()
}

///|
fn render_cm_inlines_into(sb : StringBuilder, nodes : Array[CMInline]) -> Unit {
  let mut i = 0
  while i < nodes.length() {
    match nodes[i] {
      CMInlineText(value) => sb.write_string(escape_html_commonmark(value))
      CMInlineCode(value) => {
        sb.write_string("<code>")
        sb.write_string(escape_html_commonmark(value))
        sb.write_string("</code>")
      }
      CMInlineRawHtml(value) => sb.write_string(value)
      CMInlineSoftBreak => sb.write_string("\n")
      CMInlineHardBreak => sb.write_string("<br />\n")
      CMInlineEmph(children) => {
        sb.write_string("<em>")
        render_cm_inlines_into(sb, children)
        sb.write_string("</em>")
      }
      CMInlineStrong(children) => {
        sb.write_string("<strong>")
        render_cm_inlines_into(sb, children)
        sb.write_string("</strong>")
      }
      CMInlineLink(destination, title, children) => {
        sb.write_string("<a href=\"")
        sb.write_string(escape_attr(encode_uri(destination)))
        sb.write_string("\"")
        render_cm_title_attribute(sb, title)
        sb.write_string(">")
        render_cm_inlines_into(sb, children)
        sb.write_string("</a>")
      }
      CMInlineImage(destination, title, children) => {
        sb.write_string("<img src=\"")
        sb.write_string(escape_attr(encode_uri(destination)))
        sb.write_string("\" alt=\"")
        sb.write_string(escape_attr(plain_cm_text(children)))
        sb.write_string("\"")
        render_cm_title_attribute(sb, title)
        sb.write_string(" />")
      }
    }
    i += 1
  }
}

///|
fn render_cm_title_attribute(sb : StringBuilder, title : String?) -> Unit {
  match title {
    Some(value) => {
      sb.write_string(" title=\"")
      sb.write_string(escape_attr(value))
      sb.write_string("\"")
    }
    None => ()
  }
}

///|
/// Flatten an image description to plain text: emphasis markup disappears,
/// code keeps its content, raw HTML contributes no text, and nested links or
/// images contribute only their descriptions.
fn plain_cm_text(nodes : Array[CMInline]) -> String {
  let sb = StringBuilder()
  plain_cm_text_into(sb, nodes)
  sb.to_string()
}

///|
fn plain_cm_text_into(sb : StringBuilder, nodes : Array[CMInline]) -> Unit {
  let mut i = 0
  while i < nodes.length() {
    match nodes[i] {
      CMInlineText(value) => sb.write_string(value)
      CMInlineCode(value) => sb.write_string(value)
      CMInlineRawHtml(_) => ()
      CMInlineSoftBreak => sb.write_string("\n")
      CMInlineHardBreak => sb.write_string("\n")
      CMInlineEmph(children) => plain_cm_text_into(sb, children)
      CMInlineStrong(children) => plain_cm_text_into(sb, children)
      CMInlineLink(_, _, children) => plain_cm_text_into(sb, children)
      CMInlineImage(_, _, children) => plain_cm_text_into(sb, children)
    }
    i += 1
  }
}
