///|
/// Result of parsing one Markdown document.
///
/// `html` is the rendered HTML, `links` holds wikilinks in document order
/// (deduplicated by target + alias), and `tags` holds tags in document order
/// (deduplicated). Metadata supplies aliases and contributes tags before the body.
pub struct ParseResult {
  html : String
  links : Array[WikiLink]
  tags : Array[String]
  aliases : Array[String]
  headings : Array[HeadingInfo]
  stats : DocumentStats
}

///|
/// Placeholder status kept for the Stage 1 bridge smoke test.
pub fn parser_status() -> String {
  "parser: ready"
}

///|
/// Parse Markdown with Obsidian-style `[[wikilinks]]` and `#tags` into HTML,
/// while collecting wikilinks and tags as structured data.
///
/// Block structure comes from the two-phase parser. The compatibility renderer
/// keeps the editor's compact HTML shape (no inter-block whitespace, inline
/// paragraph text) while wikilink and tag collection continues to happen only
/// from inline text, never from code or HTML blocks.
pub fn parse_markdown(input : String) -> ParseResult {
  let options = {
    gfm: true,
    frontmatter: true,
    footnotes: true,
    callouts: true,
    outline: true,
  }
  let (blocks, refs, meta) = parse_document_blocks(input, options)
  let headings = []
  let outline = if options.outline {
    Some({ headings, next_suffix: {}, })
  } else {
    None
  }
  let ctx = EditorContext::new(refs.footnotes, meta.tags, outline)
  let body = render_compat_blocks(blocks, ctx)
  let content = body + render_footnotes(ctx)
  let html = meta.html + content
  let stats = document_stats(content, headings.length())
  {
    html,
    headings,
    stats,
    links: ctx.links,
    tags: ctx.tags,
    aliases: meta.aliases,
  }
}

///|
/// Render Markdown as plain CommonMark 0.31.2 HTML for conformance testing.
///
/// The MoonOrbit `[[wikilink]]` and `#tag` extension wrappers are disabled, so
/// `[[target]]` and `#tag` stay literal text. The result follows the
/// CommonMark convention of terminating a non-empty document with a newline.
pub fn render_commonmark(input : String) -> String {
  let options = {
    gfm: false,
    frontmatter: false,
    footnotes: false,
    callouts: false,
    outline: false,
  }
  let (blocks, refs, _) = parse_document_blocks(input, options)
  let html = render_commonmark_blocks(blocks, refs)
  if html.length() > 0 {
    html + "\n"
  } else {
    html
  }
}
