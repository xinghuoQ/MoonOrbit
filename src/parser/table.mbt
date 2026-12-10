///|
/// GFM pipe-table helpers.
///
/// Tables are a block-level GFM extension. The block parser only calls these
/// functions when `ParseOptions.gfm` is set, so `render_commonmark` keeps its
/// pure CommonMark 0.31.2 behavior.

///|
/// Replace table-cell pipe escapes with literal pipes.
///
/// GFM allows a pipe inside a table cell to be written as `\|`, including
/// inside other inline spans such as code. The compatibility renderer does not
/// run a general backslash-escape pass, so the table splitter resolves this
/// escape itself before the cell text reaches inline parsing.
fn unescape_table_pipes(raw : String) -> String {
  let sb = StringBuilder()
  let n = raw.length()
  let mut i = 0
  while i < n {
    let c = char_at(raw, i)
    if c == '\\' && i + 1 < n && char_at(raw, i + 1) == '|' {
      sb.write_char('|')
      i += 2
    } else {
      sb.write_char(c)
      i += 1
    }
  }
  sb.to_string()
}

///|
/// Split one table row into trimmed cell contents.
///
/// Pipes inside a closed backtick code span do not split a cell, and `\|`
/// becomes literal cell content. Leading and trailing pipes are optional and
/// do not create empty edge cells. Returns `None` when the line has no pipe
/// outside a code span, which is how the block parser distinguishes a table
/// row from an ordinary paragraph line.
fn split_table_row(text : String) -> Array[String]? {
  let n = text.length()
  let cells : Array[String] = []
  let mut i = 0
  while i < n && (char_at(text, i) == ' ' || char_at(text, i) == '\t') {
    i += 1
  }
  let mut has_pipe = false
  if i < n && char_at(text, i) == '|' {
    has_pipe = true
    i += 1
  }
  let mut segment_start = i
  let mut last_separator_end : Int32 = -1
  while i < n {
    let c = char_at(text, i)
    if c == '\\' && i + 1 < n {
      let next = char_at(text, i + 1)
      if next == '|' || next == '\\' {
        i += 2
      } else {
        i += 1
      }
    } else if c == '`' {
      let run = backtick_run_len(text, i)
      match find_code_span_close(text, i + run, run) {
        Some(close) => i = close + run
        None => i += run
      }
    } else if c == '|' {
      has_pipe = true
      cells.push(
        trim_space(unescape_table_pipes(text[segment_start:i].to_owned())),
      )
      i += 1
      segment_start = i
      last_separator_end = i
    } else {
      i += 1
    }
  }
  if !has_pipe {
    return None
  }
  let tail = trim_space(unescape_table_pipes(text[segment_start:n].to_owned()))
  if last_separator_end < 0 || tail.length() > 0 {
    cells.push(tail)
  }
  Some(cells)
}

///|
/// Parse a GFM delimiter row into per-column alignments.
///
/// Each cell is `:?-+:?` after trimming: at least one hyphen, with an optional
/// leading and/or trailing colon. The row must contain a pipe, which keeps a
/// plain setext underline such as `---` out of table detection.
fn table_delimiter_alignments(text : String) -> Array[TableAlign]? {
  let cells = match split_table_row(text) {
    Some(value) => value
    None => return None
  }
  if cells.length() == 0 {
    return None
  }
  let alignments : Array[TableAlign] = []
  let mut i = 0
  while i < cells.length() {
    let cell = trim_space(cells[i])
    let n = cell.length()
    if n == 0 {
      return None
    }
    let mut pos = 0
    let left = char_at(cell, 0) == ':'
    if left {
      pos += 1
    }
    let dash_start = pos
    while pos < n && char_at(cell, pos) == '-' {
      pos += 1
    }
    if pos == dash_start {
      return None
    }
    let right = pos < n && char_at(cell, pos) == ':'
    if right {
      pos += 1
    }
    if pos != n {
      return None
    }
    let alignment = if left && right {
      TableAlignCenter
    } else if left {
      TableAlignLeft
    } else if right {
      TableAlignRight
    } else {
      TableAlignNone
    }
    alignments.push(alignment)
    i += 1
  }
  Some(alignments)
}

///|
/// A detected table header plus delimiter row.
priv struct TableStart {
  header : Array[String]
  alignments : Array[TableAlign]
  next : Int32
}

///|
/// Detect a table starting at `index`: a header row with at least one pipe,
/// followed by a delimiter row with the same number of cells.
fn table_start(lines : Array[SLine], index : Int32) -> TableStart? {
  let line = lines[index]
  if line.lazy_continuation {
    return None
  }
  let (indent, idx, _) = leading_info(line)
  if indent > 3 {
    return None
  }
  let header = match split_table_row(line.text[idx:].to_owned()) {
    Some(value) => value
    None => return None
  }
  if header.length() == 0 {
    return None
  }
  let next_index = index + 1
  if next_index >= lines.length() {
    return None
  }
  let delimiter = lines[next_index]
  if delimiter.lazy_continuation {
    return None
  }
  let (delimiter_indent, delimiter_idx, _) = leading_info(delimiter)
  if delimiter_indent > 3 {
    return None
  }
  let alignments = match
    table_delimiter_alignments(delimiter.text[delimiter_idx:].to_owned()) {
    Some(value) => value
    None => return None
  }
  if alignments.length() != header.length() {
    return None
  }
  Some({ header, alignments, next: next_index + 1 })
}

///|
/// Pad or truncate a body row to the header width.
fn normalize_table_row(cells : Array[String], width : Int) -> Array[String] {
  let row : Array[String] = []
  let mut i = 0
  while i < width {
    if i < cells.length() {
      row.push(cells[i])
    } else {
      row.push("")
    }
    i += 1
  }
  row
}

///|
/// Collect one table block: the header and delimiter rows already detected,
/// plus consecutive body rows. A blank line, an indented code line, another
/// block-level construct, or a line without a top-level pipe ends the table.
fn parse_table(
  lines : Array[SLine],
  start : Int32,
  table : TableStart,
) -> (BlockNode, Int32) {
  let rows : Array[Array[String]] = []
  let n = lines.length()
  let mut j = table.next
  let mut end_line = lines[start + 1].line_no
  while j < n {
    let line = lines[j]
    if line.lazy_continuation || is_blank_line(line) {
      break
    }
    let (indent, idx, _) = leading_info(line)
    if indent > 3 || interrupts_paragraph(line) {
      break
    }
    let cells = match split_table_row(line.text[idx:].to_owned()) {
      Some(value) => value
      None => break
    }
    rows.push(normalize_table_row(cells, table.header.length()))
    end_line = line.line_no
    j += 1
  }
  (
    {
      block: TableBlock({
        header: table.header,
        alignments: table.alignments,
        rows,
      }),
      start_line: lines[start].line_no,
      end_line,
    },
    j,
  )
}

///|
/// HTML attribute for one column alignment, or an empty string when the
/// delimiter row leaves the column unaligned.
fn table_align_attr(alignment : TableAlign) -> String {
  match alignment {
    TableAlignLeft => " align=\"left\""
    TableAlignCenter => " align=\"center\""
    TableAlignRight => " align=\"right\""
    TableAlignNone => ""
  }
}

///|
/// Render a table for the Obsidian-style renderer, extracting wikilinks and
/// tags from cell inline text.
fn render_compat_table(
  table : TableData,
  links : Array[WikiLink],
  tags : Array[String],
) -> String {
  let sb = StringBuilder()
  sb.write_string("<table><thead><tr>")
  let mut c = 0
  while c < table.header.length() {
    sb.write_string("<th" + table_align_attr(table.alignments[c]) + ">")
    sb.write_string(render_inline(table.header[c], links, tags, true))
    sb.write_string("</th>")
    c += 1
  }
  sb.write_string("</tr></thead><tbody>")
  let mut r = 0
  while r < table.rows.length() {
    let row = table.rows[r]
    sb.write_string("<tr>")
    let mut c = 0
    while c < row.length() {
      sb.write_string("<td" + table_align_attr(table.alignments[c]) + ">")
      sb.write_string(render_inline(row[c], links, tags, true))
      sb.write_string("</td>")
      c += 1
    }
    sb.write_string("</tr>")
    r += 1
  }
  sb.write_string("</tbody></table>")
  sb.to_string()
}

///|
/// Render a table for the CommonMark renderer. `render_commonmark` never
/// enables GFM, so this path is defensive; it still keeps table-cell inline
/// parsing isolated per cell.
fn render_commonmark_table(table : TableData, refs : RefMap) -> String {
  let sb = StringBuilder()
  sb.write_string("<table><thead><tr>")
  let mut c = 0
  while c < table.header.length() {
    sb.write_string("<th" + table_align_attr(table.alignments[c]) + ">")
    sb.write_string(render_inline_commonmark(table.header[c], refs))
    sb.write_string("</th>")
    c += 1
  }
  sb.write_string("</tr></thead><tbody>")
  let mut r = 0
  while r < table.rows.length() {
    let row = table.rows[r]
    sb.write_string("<tr>")
    let mut c = 0
    while c < row.length() {
      sb.write_string("<td" + table_align_attr(table.alignments[c]) + ">")
      sb.write_string(render_inline_commonmark(row[c], refs))
      sb.write_string("</td>")
      c += 1
    }
    sb.write_string("</tr>")
    r += 1
  }
  sb.write_string("</tbody></table>")
  sb.to_string()
}
