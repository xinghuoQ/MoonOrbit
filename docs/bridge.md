[中文首页](../README.md) · [English](../README.en.md)

# 桥接接口 · Bridge API

The JS bridge accepts raw Markdown for rendering and JSON strings for workspace, search, wikilink suggestion, vault insights and backup I/O requests. Parse the returned JSON and check `ok` before using results.

- `render_markdown_json` returns HTML, headings, stats, links and tags. Workspace links may also carry a resolved `target_id`.
- `compute_workspace_json` defaults to a one-hop local graph. Global mode includes isolated and missing nodes by default. Both modes accept pins in canvas coordinates.
- `query_notes_json` intersects case-insensitive text matches with an optional tag. `matches` preserves input order. `results` ranks by score, breaking ties by ID. Render matched segments with text nodes and `<mark>`.
- `suggest_links_json`, `vault_insights_json`, `export_vault_json` and `import_vault_json` power `[[` autocomplete, knowledge-base analytics and validated vault backup round-trips.

JS 模块导出的 `*_json` 函数返回 JSON 字符串。结构化请求先用 `JSON.stringify` 编码，结果用 `JSON.parse` 读取。请求格式错误时检查 `ok: false` 和 `error`。

| 函数 | 返回内容 |
| --- | --- |
| `get_sample_notes_json()` | 3 个文件夹、6 篇笔记组成的数组，保留「路线图规划」幽灵节点 |
| `render_markdown_json(markdown)` | 编辑器渲染对象，包含 `html`、`links`、`tags`、`headings`、`stats` |
| `render_commonmark(markdown)` | 纯 CommonMark HTML 字符串，保留规范要求的原始 HTML 行为 |
| `compute_workspace_json(request)` | 当前笔记渲染、反向链接、未创建链接和布局 |
| `query_notes_json(request)` | 笔记 ID、排序结果、高亮片段、全库标签与计数 |
| `suggest_links_json(request)` | `[[` 双链自动补全候选列表（标题、别名、幽灵节点及高亮分段） |
| `vault_insights_json(request)` | 整库健康度与图谱统计（枢纽笔记、孤立笔记、未创建链接、高频标签） |
| `export_vault_json(request)` | 版本化（`moonorbit-vault` v1）整库 JSON 备份对象及统计摘要 |
| `import_vault_json(payload)` | 校验并规范化后的笔记数组、合并文件夹、`active_id` 与导入摘要 |
| `related_notes_json(request)` | 基于共享邻居、共享标签与同目录打分的未链接相关笔记推荐 |
| `shortest_path_json(request)` | 任意两篇笔记间的确定性 BFS 最短知识路径及跳数 |
| `rename_note_links_json(request)` | 全库安全替换 `[[旧标题]]` / `[[旧标题\|别名]]`（跳过 Frontmatter、代码块、行内代码） |
| `bridge_status()` | 用于验证模块可调用的状态字符串 |

`headings` 的每项包含 `level`（1–6）、`text` 和与预览标题对应的 `id`。`stats` 包含 `words`、`chars`、`heading_count`、`reading_minutes`。每条双链有 `target`、`alias`，未指定显示文字时 `alias` 为 `null`。工作区的 `active_render` 使用相同结构，已解析的链接还会附带 `target_id`。

## 工作区 · Workspace

```json
{
  "notes": [
    { "id": "guide", "title": "使用指南", "content": "# 使用指南\n[[双链笔记]]", "folder": "入门" },
    { "id": "wiki", "title": "双链笔记", "content": "参见 [[路线图规划]]", "folder": "写作" }
  ],
  "active_id": "guide",
  "folders": ["入门", "写作", "归档"],
  "graph_mode": "global",
  "include_orphans": true,
  "include_unresolved": true,
  "pinned_nodes": [{ "id": "guide", "x": 120.5, "y": 240.0 }],
  "width": 600,
  "height": 400
}
```

| 可选项 | 默认值与行为 |
| --- | --- |
| `graph_mode`、`depth` | 默认 `"local"`、1 跳，可改为 2 跳。`"global"` 展示整库，忽略局部跳数 |
| `include_unresolved` | 默认 `true`。整库设为 `false` 时去掉幽灵节点和关联边 |
| `include_orphans` | 默认 `true`。整库设为 `false` 时移除过滤后入度与出度均为零的节点，包括孤立的当前笔记 |
| `width`、`height` | 默认画布 600 × 400 |
| `pinned_nodes` | 默认无固定点。两种模式均支持 `{id, x, y}` 数组，坐标限制在安全范围内，忽略当前图中不存在的 ID |
| `folders` | 传入时响应追加合并后的文件夹列表，可保留空文件夹 |

成功响应包含 `ok`、`error`、`active_render`、`backlinks`、`unresolved_links`、`layout`。`layout` 包含 `mode`、`center_id`、`width`、`height`、`nodes`、`edges`。节点提供 `id`、`title`、`exists`、`folder`、`tags`、`hop`、`degree`、`in_degree`、`out_degree`、`pinned`、`radius`、`x`、`y`。有向边以 `source` 和 `target` 标明方向。

## 全文检索 · Search

```json
{
  "notes": [{ "id": "guide", "title": "MoonOrbit", "content": "探索 moon 的轨道 #图谱" }],
  "query": "moon",
  "tag": "#图谱"
}
```

- `query` 对标题、原始 Markdown、文件夹做不区分大小写的匹配。`tag` 接受带或不带 `#` 的标签。两者均可省略，同时提供时取交集。
- 保留 `ok`、`error`、`matches`、`tags`、`tag_counts`。`matches` 按笔记输入顺序列出 ID，`tags` 和 `tag_counts` 统计全库。
- `results` 按 `score` 降序、同分按 `id` 升序排列。标题权重高于正文和文件夹。每项包含 `id`、`title`、`folder`、`score`、`match_in`（`title`、`content`、`folder`、`tag` 或 `all`）。
- `snippets`、`title_segments`、`excerpt_segments` 分别提供主要命中字段、标题、正文摘要的片段数组。例如标题拆为 `[{"text":"Moon","matched":true},{"text":"Orbit","matched":false}]`。前端将文本节点和 `<mark>` 组合显示，无需重新计算字符偏移。

## 双链补全 · Wikilink Suggestions

```json
{
  "notes": [{ "id": "guide", "title": "使用指南", "content": "---\naliases: [月轨入门]\n---", "folder": "入门" }],
  "query": "月轨",
  "exclude_id": "wiki",
  "limit": 8
}
```

- 按标题精确/前缀/包含、Frontmatter 别名精确/前缀/包含、文件夹/ID 与未创建幽灵节点分级排序，同分按节点度数降序、ID 升序排列。
- 每条候选返回 `id`、`title`、`folder`、`exists`、`insert_text`、`match_in`、`score`、`title_segments`、`alias_segments`；通过别名命中时附带 `matched_alias`。若别名被同名笔记遮蔽，`insert_text` 自动回退为 `标题|别名`。

## 知识库洞察 · Vault Insights

```json
{
  "notes": [{ "id": "guide", "title": "使用指南", "content": "# 指南\n[[双链笔记]] #入门", "folder": "入门" }],
  "top_limit": 5
}
```

- `insights` 包含 `note_count`、`folder_count`、`tag_count`、`link_count`、`resolved_link_count`、`unresolved_count`、`orphan_count`、`total_words`、`total_chars`、`total_headings`、`top_hubs`、`orphans`、`unresolved_targets`、`top_tags`。

## 整库备份与恢复 · Vault Backup I/O

```json
{
  "notes": [{ "id": "guide", "title": "使用指南", "content": "# 指南", "folder": "入门" }],
  "folders": ["入门", "草稿箱"],
  "active_id": "guide"
}
```

- `export_vault_json` 返回 `backup` 对象（`format: "moonorbit-vault"`、`version: 1`、`active_id`、`folders`、`notes`、`stats`）。
- `import_vault_json` 接受 `backup` 对象或原始笔记数组，校验格式与版本号，清理空白文件夹名、自动为缺失或重复 ID 生成唯一值，并返回规范化后的 `notes`、`folders`、`active_id` 与 `summary`（含 `renamed_ids` 计数）。

## 关联发现、最短路径与安全重命名 · Discovery & Safe Refactoring

```json
{ "notes": [...], "active_id": "guide", "limit": 5 }
{ "notes": [...], "from_id": "guide", "to_id": "tags" }
{ "notes": [...], "old_title": "旧标题", "new_title": "新标题" }
```

- `related_notes_json` 返回 `related` 数组，每项包含 `id`、`title`、`folder`、`score`、`shared_neighbors`、`shared_tags`、`same_folder`。
- `shortest_path_json` 返回 `path` 对象，包含 `from_id`、`to_id`、`found`、`hops` 与有序节点数组 `nodes`（`{id, title, folder, exists}`）。
- `rename_note_links_json` 返回 `updated_count`、`total_replacements`、`updated_ids` 与更新后的完整 `notes` 数组，重写时严格保留 Frontmatter、围栏/缩进代码块、行内代码与转义括号。
