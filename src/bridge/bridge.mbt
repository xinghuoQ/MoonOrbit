///|
/// Stage 1 smoke-test entry point, kept so the early bridge test and any
/// existing caller keep working after the JSON layer was added.
#export_name("bridge_status")
pub fn bridge_status() -> String {
  @parser.parser_status() +
  " | " +
  @graph.graph_status() +
  " | " +
  @layout.layout_status()
}

// ---------------------------------------------------------------------------
// JSON conversion helpers
// ---------------------------------------------------------------------------

///|
/// Copy a string array into a JSON array of strings.
fn strings_to_json(values : Array[String]) -> Json {
  let items : Array[Json] = []
  let mut i = 0
  while i < values.length() {
    items.push(Json::string(values[i]))
    i += 1
  }
  Json::array(items)
}

///|
/// Convert parsed wikilinks into the `links` array used by the web front end.
///
/// A link without an alias keeps an explicit `"alias": null` so the JavaScript
/// caller can read the field unconditionally.
fn links_to_json(
  links : Array[@parser.WikiLink],
  store : @graph.NoteStore?,
) -> Json {
  let items : Array[Json] = []
  let mut i = 0
  while i < links.length() {
    let link = links[i]
    let display_json : Json = match link.alias_text {
      Some(display) => Json::string(display)
      None => @json.null
    }
    let item : Json = match store {
      Some(vault) =>
        match vault.resolve_target(link.target) {
          Some(id) =>
            { "target": link.target, "alias": display_json, "target_id": id }
          None => { "target": link.target, "alias": display_json }
        }
      None => { "target": link.target, "alias": display_json }
    }
    items.push(item)
    i += 1
  }
  Json::array(items)
}

///|
/// Convert one Markdown parse result into the `active_render` object.
fn render_result_to_json(
  result : @parser.ParseResult,
  store : @graph.NoteStore?,
) -> Json {
  {
    "html": result.html,
    "headings": @json.ToJson::to_json(result.headings),
    "stats": @json.ToJson::to_json(result.stats),
    "links": links_to_json(result.links, store),
    "tags": strings_to_json(result.tags),
  }
}

///|
/// Convert a backlink note into the compact `{id, title, folder}` form the
/// front end needs for the backlink list.
fn note_summaries_to_json(notes : Array[@graph.Note]) -> Json {
  let items : Array[Json] = []
  let mut i = 0
  while i < notes.length() {
    let note = notes[i]
    let item : Json = {
      "id": note.id,
      "title": note.title,
      "folder": note.folder,
    }
    items.push(item)
    i += 1
  }
  Json::array(items)
}

///|
/// The error envelope returned when the request cannot be processed.
fn failure_response(message : String) -> Json {
  { "ok": false, "error": message }
}

// ---------------------------------------------------------------------------
// Request decoding
// ---------------------------------------------------------------------------

///|
/// Read a required string field from a request object.
fn required_string(
  obj : Map[String, Json],
  key : String,
) -> Result[String, String] {
  match obj.get(key) {
    Some(String(value)) => Ok(value)
    Some(_) => Err("field \"" + key + "\" must be a string")
    None => Err("missing required field \"" + key + "\"")
  }
}

///|
/// Read an optional numeric field, falling back to `default_value` when the
/// field is absent. A present but non-numeric value is an error rather than a
/// silent fallback, so the front end can surface a real problem.
fn optional_number(
  obj : Map[String, Json],
  key : String,
  default_value : Double,
) -> Result[Double, String] {
  match obj.get(key) {
    Some(Number(value, ..)) => Ok(value)
    Some(_) => Err("field \"" + key + "\" must be a number")
    None => Ok(default_value)
  }
}

///|
/// Read an optional string field, falling back to `default_value` when the
/// field is absent. A present but non-string value is reported as an error.
fn optional_string(
  obj : Map[String, Json],
  key : String,
  default_value : String,
) -> Result[String, String] {
  match obj.get(key) {
    Some(String(value)) => Ok(value)
    Some(_) => Err("field \"" + key + "\" must be a string")
    None => Ok(default_value)
  }
}

///|
/// Decode the optional top-level `folders` array.
///
/// Empty names are ignored because the vault root is rendered as a dedicated
/// row rather than a named folder. Duplicate names collapse into one entry so
/// the response stays deterministic.
fn decode_folders(value : Json?) -> Result[Array[String], String] {
  match value {
    None => Ok([])
    Some(Array(items)) => {
      let folders : Array[String] = []
      let mut i = 0
      while i < items.length() {
        match items[i] {
          String(name) =>
            if name != "" && !contains_string(folders, name) {
              folders.push(name)
            }
          _ => return Err("\"folders\"[" + i.to_string() + "] must be a string")
        }
        i += 1
      }
      Ok(folders)
    }
    Some(_) => Err("field \"folders\" must be an array")
  }
}

///|
fn contains_string(items : Array[String], value : String) -> Bool {
  let mut i = 0
  while i < items.length() {
    if items[i] == value {
      return true
    }
    i += 1
  }
  false
}

///|
/// Compare two strings by code unit, returning -1, 0 or 1.
fn compare_string(a : String, b : String) -> Int32 {
  let length_a = a.length()
  let length_b = b.length()
  let mut i = 0
  while i < length_a && i < length_b {
    let ca = a.get_char(i).unwrap_or('\u{0}').to_int()
    let cb = b.get_char(i).unwrap_or('\u{0}').to_int()
    if ca < cb {
      return -1
    }
    if ca > cb {
      return 1
    }
    i += 1
  }
  if length_a < length_b {
    -1
  } else if length_a > length_b {
    1
  } else {
    0
  }
}

///|
fn sort_strings(items : Array[String]) -> Unit {
  let mut i = 1
  while i < items.length() {
    let key = items[i]
    let mut j = i - 1
    while j >= 0 && compare_string(items[j], key) > 0 {
      items[j + 1] = items[j]
      j -= 1
    }
    items[j + 1] = key
    i += 1
  }
}

///|
/// Merge the folders observed in `notes` with folders supplied by the caller
/// (which may include empty folders) into one sorted, deduplicated list.
fn merged_folders(
  notes : Array[@graph.Note],
  extra : Array[String],
) -> Array[String] {
  let folders : Array[String] = []
  let mut i = 0
  while i < notes.length() {
    let folder = notes[i].folder
    if folder != "" && !contains_string(folders, folder) {
      folders.push(folder)
    }
    i += 1
  }
  let mut j = 0
  while j < extra.length() {
    if extra[j] != "" && !contains_string(folders, extra[j]) {
      folders.push(extra[j])
    }
    j += 1
  }
  sort_strings(folders)
  folders
}

///|
/// Decode the `notes` array into graph notes. Every note must be an object
/// with string `id`, `title` and `content` fields. `folder` is optional and
/// defaults to the vault root (`""`).
fn decode_notes(items : Array[Json]) -> Result[Array[@graph.Note], String] {
  let notes : Array[@graph.Note] = []
  let mut i = 0
  while i < items.length() {
    let path = "\"notes\"[" + i.to_string() + "]"
    let note_obj = match items[i] {
      Object(obj) => obj
      _ => return Err(path + " must be an object")
    }
    let id = match required_string(note_obj, "id") {
      Ok(value) => value
      Err(message) => return Err(path + " " + message)
    }
    let title = match required_string(note_obj, "title") {
      Ok(value) => value
      Err(message) => return Err(path + " " + message)
    }
    let content = match required_string(note_obj, "content") {
      Ok(value) => value
      Err(message) => return Err(path + " " + message)
    }
    let folder = match optional_string(note_obj, "folder", "") {
      Ok(value) => value
      Err(message) => return Err(path + " " + message)
    }
    notes.push(@graph.Note::with_folder(id, title, content, folder))
    i += 1
  }
  Ok(notes)
}

///|
/// Decode and execute one full workspace computation. Global filters only
/// affect the graph. Pins are interpreted in the selected SVG coordinate space.
fn compute_workspace(request_json : String) -> Result[Json, String] {
  let root = @json.parse(request_json) catch {
    (error : @json.ParseError) =>
      return Err("invalid JSON: " + error.to_string())
  }
  let request = match root {
    Object(obj) => obj
    _ => return Err("request must be a JSON object")
  }
  let note_items = match request.get("notes") {
    Some(Array(items)) => items
    Some(_) => return Err("field \"notes\" must be an array")
    None => return Err("missing required field \"notes\"")
  }
  let active_id = match required_string(request, "active_id") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let depth_value = match optional_number(request, "depth", 1.0) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let width = match optional_number(request, "width", 600.0) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let height = match optional_number(request, "height", 400.0) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let notes = match decode_notes(note_items) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  // `folders` is optional. When present it may list empty folders that have no
  // notes yet; the response then echoes the merged folder tree. Omitting the
  // field keeps the stage 1–6 six-key response envelope unchanged.
  let folders_value = request.get("folders")
  let include_folders = folders_value is Some(_)
  let extra_folders = match decode_folders(folders_value) {
    Ok(value) => value
    Err(message) => return Err(message)
  }

  let options = match graph_options(request) {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  // Use the same deterministic alias priority for navigation and global edges.
  let store = @graph.NoteStore::from_notes(
    notes,
    canonical_order=options.global,
  )

  let active_note = match store.get_note(active_id) {
    Some(note) => note
    None => return Err("active note not found: " + active_id)
  }

  let parsed = @parser.parse_markdown(active_note.content)
  let layout = if options.global {
    let graph = store.get_global_graph(
      active_id,
      include_orphans=options.include_orphans,
      include_unresolved=options.include_unresolved,
    )
    let pins = match decode_pins(request, graph.nodes.map(n => n.id)) {
      Ok(value) => value
      Err(message) => return Err(message)
    }
    @layout.global_scene(graph, width, height, pinned_nodes=pins)
  } else {
    let graph = store.get_local_graph(active_id, depth_value.to_int())
    let pins = match decode_pins(request, graph.nodes.map(n => n.id)) {
      Ok(value) => value
      Err(message) => return Err(message)
    }
    @layout.local_scene(store, graph, width, height, pinned_nodes=pins)
  }
  let backlinks = store.get_backlinks(active_id)
  let unresolved = store.get_unresolved_links()
  let layout_json = @json.ToJson::to_json(layout)
  if include_folders {
    let folder_names = merged_folders(notes, extra_folders)
    Ok({
      "ok": true,
      "error": @json.null,
      "active_render": render_result_to_json(parsed, Some(store)),
      "backlinks": note_summaries_to_json(backlinks),
      "unresolved_links": strings_to_json(unresolved),
      "layout": layout_json,
      "folders": strings_to_json(folder_names),
    })
  } else {
    Ok({
      "ok": true,
      "error": @json.null,
      "active_render": render_result_to_json(parsed, Some(store)),
      "backlinks": note_summaries_to_json(backlinks),
      "unresolved_links": strings_to_json(unresolved),
      "layout": layout_json,
    })
  }
}

// ---------------------------------------------------------------------------
// Web-facing JSON API
// ---------------------------------------------------------------------------

///|
/// Render Markdown to HTML and return the wikilinks and tags as JSON:
/// `{"html":"...","links":[{"target":"...","alias":null}],"tags":["..."]}`.
///
/// The output is always a valid JSON document; the renderer itself escapes
/// HTML entities and the JSON encoder escapes string characters.
#export_name("render_markdown_json")
pub fn render_markdown_json(markdown : String) -> String {
  render_result_to_json(@parser.parse_markdown(markdown), None).stringify()
}

///|
/// Render Markdown to plain CommonMark HTML, without the MoonOrbit
/// `[[wikilink]]` and `#tag` extension wrappers. Used by the local conformance
/// harness to compare against the official CommonMark 0.31.2 examples.
#export_name("render_commonmark")
pub fn render_commonmark(markdown : String) -> String {
  @parser.render_commonmark(markdown)
}

///|
/// Stateless workspace computation for the web front end.
///
/// The request is
/// `{"notes":[...],"active_id":"...","depth":1,"width":600,"height":400}`;
/// `depth`, `width` and `height` are optional. On success the response carries
/// the rendered active note, its backlinks, every unresolved link title and the
/// positioned local graph. On any malformed input the response is
/// `{"ok":false,"error":"..."}` and no exception escapes.
#export_name("compute_workspace_json")
pub fn compute_workspace_json(request_json : String) -> String {
  match compute_workspace(request_json) {
    Ok(payload) => payload.stringify()
    Err(message) => failure_response(message).stringify()
  }
}

// ---------------------------------------------------------------------------
// Vault query API (search + tag filter)
// ---------------------------------------------------------------------------

///|
/// Convert matched notes into the compact id array the shell needs for
/// filtering its folder tree.
fn note_ids_to_json(notes : Array[@graph.Note]) -> Json {
  let ids : Array[String] = []
  let mut i = 0
  while i < notes.length() {
    ids.push(notes[i].id)
    i += 1
  }
  strings_to_json(ids)
}

///|
fn notes_contain_id(notes : Array[@graph.Note], id : String) -> Bool {
  let mut i = 0
  while i < notes.length() {
    if notes[i].id == id {
      return true
    }
    i += 1
  }
  false
}

///|
/// Build `[{tag,count}, ...]` for every vault tag, preserving the sorted tag
/// order returned by the graph store. The web shell uses these counts as small
/// badges inside the filter capsules.
fn tag_counts_to_json(store : @graph.NoteStore, tags : Array[String]) -> Json {
  let items : Array[Json] = []
  let mut i = 0
  while i < tags.length() {
    let tag = tags[i]
    let item : Json = {
      "tag": tag,
      "count": store.get_notes_by_tag(tag).length(),
    }
    items.push(item)
    i += 1
  }
  Json::array(items)
}

///|
/// Decode and execute one vault query.
///
/// `query` and `tag` are optional and combine with AND. An empty query keeps
/// every note, so a tag-only filter is just the tag result in insertion order.
fn query_notes(request_json : String) -> Result[Json, String] {
  let root = @json.parse(request_json) catch {
    (error : @json.ParseError) =>
      return Err("invalid JSON: " + error.to_string())
  }
  let request = match root {
    Object(obj) => obj
    _ => return Err("request must be a JSON object")
  }
  let note_items = match request.get("notes") {
    Some(Array(items)) => items
    Some(_) => return Err("field \"notes\" must be an array")
    None => return Err("missing required field \"notes\"")
  }
  let query_text = match optional_string(request, "query", "") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let tag_text = match optional_string(request, "tag", "") {
    Ok(value) => value
    Err(message) => return Err(message)
  }
  let notes = match decode_notes(note_items) {
    Ok(value) => value
    Err(message) => return Err(message)
  }

  let store = @graph.NoteStore::from_notes(notes)

  let searched = store.search_notes(query_text)
  let matches : Array[@graph.Note] = if tag_text.trim().to_owned() == "" {
    searched
  } else {
    let tagged = store.get_notes_by_tag(tag_text)
    let filtered : Array[@graph.Note] = []
    let mut j = 0
    while j < searched.length() {
      if notes_contain_id(tagged, searched[j].id) {
        filtered.push(searched[j])
      }
      j += 1
    }
    filtered
  }

  let tags = store.list_tags()
  Ok({
    "ok": true,
    "error": @json.null,
    "matches": note_ids_to_json(matches),
    "results": @json.ToJson::to_json(
      @graph.rank_matches(matches, query_text, tag_text),
    ),
    "tags": strings_to_json(tags),
    "tag_counts": tag_counts_to_json(store, tags),
  })
}

///|
/// Filter the vault by keyword and/or tag.
///
/// The request is `{"notes":[...],"query":"...","tag":"..."}`; both filters
/// are optional and combine with AND. `query` matches title, raw Markdown and
/// folder name case-insensitively, while `tag` accepts the raw name or a
/// `#tag` spelling.
///
/// The response is
/// `{"ok":true,"error":null,"matches":["id",...],"tags":["tag",...],
/// "tag_counts":[{"tag":"...","count":1},...],"results":[...]}`, where `matches` preserves
/// vault insertion order and `tags` lists every distinct tag in the vault,
/// sorted. Ranked results include highlighted segments for the best field,
/// title and body excerpt. `tag_counts` reports how many notes carry each tag.
/// Malformed input returns the standard failure envelope and never panics.
#export_name("query_notes_json")
pub fn query_notes_json(request_json : String) -> String {
  match query_notes(request_json) {
    Ok(payload) => payload.stringify()
    Err(message) => failure_response(message).stringify()
  }
}

// ---------------------------------------------------------------------------
// Built-in sample vault
// ---------------------------------------------------------------------------

///|
fn sample_guide_content() -> String {
  let content =
    #|---
    #|title: MoonOrbit 使用指南
    #|tags: [指南, moonorbit]
    #|aliases: [月轨入门]
    #|---
    #|# MoonOrbit 使用指南
    #|
    #|从 [[Markdown 语法]]、[[双链笔记]] 与 [[局部图谱]] 开始探索。
    #|想看引擎怎样处理文字和连线？读读 [[MoonBit 语言特性|MoonBit 1.0 特性]]。[^1]
    #|
    #|> [!NOTE] 先试试分屏
    #|> 点标题旁的「月夜」切换配色。滚动编辑区，看看预览如何跟随。
    #|> 想对照两处内容时，点「同步滚动」就能让两栏独立移动。
    #|
    #|## 第一次探索
    #|
    #|### 从大纲到快搜
    #|
    #|| 想做什么 | 试一试 |
    #|| :--- | :--- |
    #|| 直达示例 | 打开「大纲」，选「代码里的双链」 |
    #|| 查找笔记 | 按 Ctrl / Cmd + K，输入「图谱」 |
    #|| 按标签筛选 | 点左侧的「指南」，它来自文档顶部的元数据 |
    #|
    #|### 一份可编辑的清单
    #|
    #|- [x] ~~逐个翻找文件夹~~ 用快搜定位笔记
    #|- [ ] 在编辑区把这一行的空格换成 x
    #|- [ ] 打开「双链笔记」，点「月轨入门」回到这里
    #|
    #|> [!TIP]+ 为什么能用另一个名字回来？
    #|> 这篇笔记在顶部的 `aliases` 中声明了「月轨入门」。
    #|> 点提示标题可以折叠这段说明，再点一次展开。
    #|
    #|## 从笔记到星图
    #|
    #|1. 在右侧从 1 跳切到 2 跳，找到经「双链笔记」连过来的「标签系统」。
    #|2. 切到整库，拖动节点固定位置，再按住 Shift 单击解除固定。
    #|3. 关掉「幽灵节点」，观察尚未创建的 [[路线图规划]] 如何从图中消失。
    #|
    #|### 代码里的双链
    #|
    #|下面两项只是代码示例。图中不会出现对应节点，左侧也不会新增标签。
    #|
    #|```markdown
    #|[[假链接]] #假标签
    #|```
    #|
    #|[^1]: 看看 [[MoonBit 语言特性]]，再把鼠标停在底栏的 MoonBit 徽章上，查看本次计算耗时和图谱规模。
  content
}

///|
fn sample_markdown_content() -> String {
  let content =
    #|# Markdown 语法
    #|
    #|支持 **粗体**、*斜体*、`行内代码` 与代码块。
    #|
    #|```moonbit
    #|let orbit = "MoonOrbit"
    #|```
    #|
    #|- 标题
    #|- 列表
    #|- 引用
    #|
    #|## GFM 扩展
    #|
    #|- [x] 删除线
    #|- [ ] 更多任务
    #|
    #|| 能力 | 状态 |
    #|| :--- | :---: |
    #|| 双链 | 已完成 |
    #|| 表格 | 新增 |
    #|
    #|相关笔记：[[双链笔记]]、[[标签系统]]、[[路线图规划]]。
    #|
    #|#markdown #语法
  content
}

///|
fn sample_wikilinks_content() -> String {
  let content =
    #|# 双链笔记
    #|
    #|使用 `[[...]]` 创建链接，使用 `[[目标|别名]]` 显示不同文字。
    #|
    #|例如 [[MoonBit 语言特性|MoonBit 1.0 特性]] 与 [[标签系统|标签分类]]。
    #|点击别名 [[月轨入门]] 返回使用指南，也可以继续探索 [[局部图谱]]。
    #|
    #|#双链 #知识管理
  content
}

///|
fn sample_tags_content() -> String {
  let content =
    #|# 标签系统
    #|
    #|在任意位置输入 #标签 即可分类，支持层级写法 #工作/计划。
    #|
    #|点击左栏标签，再输入关键词，就能在同一分类中查找笔记。
    #|相关：[[双链笔记]]、[[局部图谱]]。
    #|
    #|#标签 #分类
  content
}

///|
fn sample_graph_content() -> String {
  let content =
    #|# 局部图谱
    #|
    #|局部图谱以当前笔记为中心，展示 1 跳与 2 跳邻居。
    #|
    #|- 1 跳：直接互相链接的笔记
    #|- 2 跳：邻居的邻居
    #|
    #|从 [[使用指南]] 出发，经过 [[双链笔记]] 就能看到 2 跳节点。
    #|切换到整库可查看所有文件夹。拖动节点固定位置，Shift 单击解除固定。
    #|未来计划见 [[路线图规划]]。
    #|
    #|#图谱 #可视化
  content
}

///|
fn sample_moonbit_content() -> String {
  let content =
    #|# MoonBit 1.0 特性
    #|
    #|MoonBit 1.0 提供：
    #|
    #|- 强类型与模式匹配
    #|- 零成本泛型
    #|- 可编译到 **JavaScript**、WebAssembly 与原生平台
    #|- 内置 JSON 与字符串处理
    #|
    #|返回 [[使用指南]]，了解 [[局部图谱]] 的实现。
    #|
    #|#moonbit #语言
  content
}

///|
fn sample_notes_json() -> Json {
  let notes : Array[Json] = [
    {
      "id": "guide",
      "title": "使用指南",
      "content": sample_guide_content(),
      "folder": "01-快速开始",
    },
    {
      "id": "markdown-syntax",
      "title": "Markdown 语法",
      "content": sample_markdown_content(),
      "folder": "01-快速开始",
    },
    {
      "id": "wikilinks",
      "title": "双链笔记",
      "content": sample_wikilinks_content(),
      "folder": "02-双链与标签",
    },
    {
      "id": "tags",
      "title": "标签系统",
      "content": sample_tags_content(),
      "folder": "02-双链与标签",
    },
    {
      "id": "local-graph",
      "title": "局部图谱",
      "content": sample_graph_content(),
      "folder": "03-技术架构",
    },
    {
      "id": "moonbit",
      "title": "MoonBit 语言特性",
      "content": sample_moonbit_content(),
      "folder": "03-技术架构",
    },
  ]
  Json::array(notes)
}

///|
/// Return six interlinked sample notes as a JSON array
/// `[{"id":"...","title":"...","content":"...","folder":"..."}, ...]`.
///
/// The vault is built for the first page load across three folders:
/// `01-快速开始` (使用指南, Markdown 语法), `02-双链与标签` (双链笔记, 标签系统)
/// and `03-技术架构` (局部图谱, MoonBit 语言特性). `使用指南` is linked from
/// three notes, `双链笔记` bridges the second hop, aliases appear in several
/// notes and `[[路线图规划]]` is deliberately never created so unresolved links
/// and a ghost graph node are visible immediately.
#export_name("get_sample_notes_json")
pub fn get_sample_notes_json() -> String {
  sample_notes_json().stringify()
}
