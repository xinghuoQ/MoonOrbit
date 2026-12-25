///|
/// Block-level syntax tree for one Markdown document.
///
/// The tree is produced by the first parsing phase. Paragraph and heading
/// payloads are still raw inline text; the second phase turns them into HTML.
/// Code blocks and HTML blocks carry literal text so no inline grouping or
/// wikilink/tag extraction ever reaches their contents.
priv enum Block {
  Paragraph(String)
  Heading(Int32, String)
  ThematicBreak
  CodeBlock(String?, String)
  HtmlBlock(String)
  Callout(CalloutHeader, Array[BlockNode])
  BlockQuote(Array[BlockNode])
  ListBlock(ListInfo, Array[BlockNode])
  ListItemBlock(Array[BlockNode])
  TableBlock(TableData)
}

///|
/// Column alignment read from a GFM table delimiter row.
priv enum TableAlign {
  TableAlignNone
  TableAlignLeft
  TableAlignCenter
  TableAlignRight
}

///|
/// A GFM pipe table: header cells, per-column alignment, and normalized body
/// rows. Cell strings are raw inline Markdown, parsed by the active renderer so
/// code spans and wikilinks keep their normal isolation rules.
priv struct TableData {
  header : Array[String]
  alignments : Array[TableAlign]
  rows : Array[Array[String]]
}

///|
/// Parser feature switches.
///
/// The editor enables each extension explicitly. CommonMark disables all of them.
priv struct ParseOptions {
  gfm : Bool
  frontmatter : Bool
  footnotes : Bool
  callouts : Bool
  outline : Bool
}

///|
/// Properties shared by every item of one list.
priv struct ListInfo {
  ordered : Bool
  start : Int32
  tight : Bool
}

///|
/// A block plus the source line range it came from.
///
/// Line ranges let the list parser distinguish a blank line between two
/// blocks (which makes a list loose) from lines that merely belong to the
/// same code block.
priv struct BlockNode {
  block : Block
  start_line : Int32
  end_line : Int32
}

///|
/// One resolved link reference definition.
priv struct LinkDefinition {
  destination : String
  title : String?
}

///|
/// Link reference definitions collected while parsing blocks. First definition
/// wins, matching CommonMark's precedence rule.
priv struct RefMap {
  footnotes : Map[String, String]
  defs : Map[String, LinkDefinition]
}

///|
fn RefMap::new() -> RefMap {
  { footnotes: {}, defs: Map::Map([]), }
}

///|
fn RefMap::add_definition(
  self : RefMap,
  label : String,
  destination : String,
  title : String?,
) -> Unit {
  if !self.defs.contains(label) {
    self.defs.set(label, { destination, title, })
  }
}
