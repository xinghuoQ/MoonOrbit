[中文首页](../README.md) · [English](../README.en.md)

# 桥接接口 · Bridge API

The JS bridge accepts raw Markdown for rendering and JSON strings for workspace and search requests. Parse the returned JSON and check `ok` before using workspace or search results. The two request examples below are ready to use.

- `render_markdown_json` returns HTML, headings, stats, links and tags. Workspace links may also carry a resolved `target_id`.
- `compute_workspace_json` defaults to a one-hop local graph. Global mode includes isolated and missing nodes by default. Both modes accept pins in canvas coordinates.
- `query_notes_json` intersects case-insensitive text matches with an optional tag. `matches` preserves input order. `results` ranks by score, breaking ties by ID. Render matched segments with text nodes and `<mark>`.

JS 模块导出的 `*_json` 函数返回 JSON 字符串。工作区和检索请求先用 `JSON.stringify` 编码，结果用 `JSON.parse` 读取。请求格式错误时检查 `ok: false` 和 `error`。

| 函数 | 返回内容 |
| --- | --- |
| `get_sample_notes_json()` | 3 个文件夹、6 篇笔记组成的数组，保留「路线图规划」幽灵节点 |
| `render_markdown_json(markdown)` | 编辑器渲染对象，包含 `html`、`links`、`tags`、`headings`、`stats` |
| `render_commonmark(markdown)` | 纯 CommonMark HTML 字符串，保留规范要求的原始 HTML 行为 |
| `compute_workspace_json(request)` | 当前笔记渲染、反向链接、未创建链接和布局 |
| `query_notes_json(request)` | 笔记 ID、排序结果、高亮片段、全库标签与计数 |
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
