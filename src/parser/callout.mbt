///|
priv struct CalloutHeader {
  kind : String
  title : String
  expanded : Bool?
}

///|
fn callout_header(line : SLine) -> CalloutHeader? {
  if leading_columns(line) >= 4 {
    return None
  }
  let text = trim_space(line.text)
  if !text.has_prefix("[!") {
    return None
  }
  guard find_char_from(text, 2, ']') is Some(end) else { return None }
  let kind = text[2:end].to_owned().to_lower()
  let fallback = match kind {
    "note" => "Note"
    "tip" => "Tip"
    "important" => "Important"
    "warning" => "Warning"
    "caution" => "Caution"
    _ => return None
  }
  let expanded = match char_at(text, end + 1) {
    '+' => Some(true)
    '-' => Some(false)
    _ => None
  }
  let start = if expanded is Some(_) { end + 2 } else { end + 1 }
  let title = trim_space(text[start:].to_owned())
  Some({ kind, expanded, title: if title == "" { fallback } else { title }, })
}

///|
fn render_callout(h : CalloutHeader, body : String) -> String {
  let attr = " class=\"callout callout-" + h.kind + "\""
  let title = " class=\"callout-title\">" + escape_attr(h.title)
  match h.expanded {
    None => "<div" + attr + "><div" + title + "</div>" + body + "</div>"
    Some(open) => {
      let flag = if open { " open" } else { "" }
      "<details" +
      attr +
      flag +
      "><summary" +
      title +
      "</summary>" +
      body +
      "</details>"
    }
  }
}
