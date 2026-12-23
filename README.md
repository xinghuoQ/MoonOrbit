# MoonOrbit · 月轨

**由 MoonBit 编写的双链 Markdown 编辑器与局部关系图谱**

**A dual-link Markdown editor and local graph engine written in MoonBit.**

`MoonBit` · `CommonMark 0.31.2 · 652 / 652（100%）` · `251 unit tests` · [原创源码 MIT License](./LICENSE) · [WHATWG 实体表 BSD-3-Clause](./THIRD_PARTY_LICENSES.md) · `Zero npm dependencies`

---

## 项目简介 · Overview

MoonOrbit（月轨）是一套**本地优先、零依赖**的三栏 Markdown 工作台：

- **左栏**：文件夹 + `.md` 文档资源管理器（可折叠文件夹、文档标签徽章、新建/重命名/删除文件夹、多选导入与导出 `.md`）、关键词搜索、标签筛选胶囊栏（点击标签调用 MoonBit `query_notes_json` 筛选文档）、未创建链接（幽灵节点）。
- **中栏**：Markdown 编辑与实时预览，支持分屏对照 / 纯编辑 / 纯预览三种模式；顶部可切换当前文档所属文件夹；点击 `[[双链]]` 即可跳转或一键创建目标笔记；底部展示反向链接。
- **右栏**：2D 轨道式局部图谱，支持 1 跳 / 2 跳、方向箭头、轨道参考圈、悬停聚焦淡化、滚轮缩放（0.5x–2.5x）、拖拽空白平移、单节点自由拖拽，右上角提供 + / − / 重置居中按钮。
- **布局**：左右栏可拖拽调整宽度，也可一键折叠；宽度与折叠状态写入 `localStorage`，下次打开自动恢复。
- **快捷键**：`Ctrl/Cmd + S` 导出当前 `.md`，`Ctrl/Cmd + N` 新建文档，`Ctrl/Cmd + B` / `Ctrl/Cmd + I` 插入粗体 / 斜体。

项目采用 **“重 MoonBit 核心引擎 + 轻 Web 界面”** 架构：Markdown 解析、双链与标签提取、反向链接、未创建节点、局部子图与全部 2D 布局坐标均由 MoonBit 计算并编译为 JavaScript；前端只负责 DOM/SVG 渲染与交互。零 npm、零打包器、零运行时框架。

**English**

MoonOrbit is a local-first, zero-dependency three-pane Markdown workspace. Markdown parsing, wikilink/tag extraction, backlinks, unresolved links, local subgraph traversal and every `(x, y)` layout coordinate are produced by MoonBit compiled to JavaScript. The browser layer only renders DOM/SVG and handles interaction — no npm, no bundler, no frontend framework. The sidebars are resizable, collapsible and persisted in `localStorage`; the right pane renders a 2D orbital local graph with zoom, pan and node dragging.

---

## 核心能力总览 · Core capabilities

| 能力 | 当前实现 |
| --- | --- |
| **CommonMark 0.31.2** | MoonBit 编写的**两阶段解析器**（块级结构 → 行内语法），通过官方 CommonMark 0.31.2 spec 全部 **652 / 652（100%）** 用例，覆盖 Tabs、转义、HTML 实体、主题分隔线、ATX/Setext 标题、缩进/围栏代码块、HTML 块、链接引用定义、引用块、列表、行内代码、强调、链接、图片、自动链接、原始 HTML、硬/软换行等 26 个章节 |
| **GFM 常用扩展** | 删除线（`~~文本~~`，兼容单波浪号 `~文本~`）、任务列表（`[ ]` / `[x]` / `[X]`，支持无序与有序列表）、基础管道表格（`:---` / `:---:` / `---:` 对齐、`\|` 转义、单元格内行内语法与代码隔离） |
| **双链** | `[[目标笔记]]`、`[[目标笔记\|显示别名]]`，预览中可直接点击跳转或创建 |
| **标签** | `#moonbit`、`#工作/计划` 等，展示在笔记列表与图谱节点数据中；`C#`、`foo#bar` 不会被误判 |
| **知识图谱提取** | 从正文提取双链与标签，构建出链、反向链接、未创建（幽灵）节点与 1 / 2 跳局部子图 |
| **代码 / HTML 严格隔离** | 围栏代码块、缩进代码块、行内代码、HTML 块与行内 HTML 中的 `[[...]]` 与 `#标签` 一律不提取，杜绝假节点；`render_commonmark` 始终关闭 GFM 扩展，保持纯 CommonMark 0.31.2 行为 |
| **确定性布局** | 中心固定、内圈 1 跳、外圈 2 跳；节点半径 14 / 9 / 7，标题置于圆点下方并预留防遮挡间距；竖屏时纵向轨道最多拉伸 1.6x |
| **零依赖 Web 三栏编辑器** | 分栏宽度拖拽、左右栏一键折叠、布局记忆、三种视图模式、格式工具栏、`.md` 导入导出、关键词搜索、标签筛选、反向链接、未创建链接一键创建 |
| **局部图谱交互** | 悬停聚焦（无关节点淡化）、滚轮缩放 0.5x–2.5x、拖拽平移、单节点自由拖拽、+ / − / 重置居中 |
| **纯静态部署** | 本地构建生成 `web/bridge.js` 后，`web/` 可直接放到任意静态服务器；仓库不提交该产物 |

**关键设计**：编辑器的富语法渲染走 `parse_markdown`（启用 GFM + 双链 / 标签扩展）；官方规范校验走 `render_commonmark`（关闭全部扩展）。两条路径共享同一套块级与行内解析器，但输出互不污染。

---

## 可复现的验证命令 · Reproducible verification

以下命令均在仓库根目录执行，结果来自本仓库当前代码。

### 1. 接口、编译检查与单元测试

```bash
moon info
moon check --deny-warn
moon test
```

本次实测输出：

```text
$ moon info
Finished. moon: ran 5 tasks, now up to date

$ moon check --deny-warn
Finished. moon: ran 5 tasks, now up to date

$ moon test
Total tests: 251, passed: 251, failed: 0.
```

> 任务数（`ran N tasks` / `no work to do`）会随本地缓存状态变化，退出码与检查结果不变。

- `moon info`：生成 / 校验各包的公开接口摘要（`pkg.generated.mbti`）。
- `moon check --deny-warn`：类型检查，**任何警告都会导致非零退出**；当前为 **0 警告**。
- `moon test`：运行全部 **251 项**单元测试，当前 **251 通过 / 0 失败**。

### 2. 官方 CommonMark 0.31.2 规范测试

```bash
node scripts/check-commonmark-spec.mjs --strict
```

本次实测输出（节选）：

```text
$ node scripts/check-commonmark-spec.mjs --strict
Building MoonBit JS bridge (moon build --target js --release)...
...
CommonMark 0.31.2 conformance baseline
Total: 652 / 652 (100.00%)
...
```

脚本行为：

1. 首次运行时自动从 `https://spec.commonmark.org/0.31.2/spec.json` 下载官方 652 条用例，缓存到本地**已忽略目录** `.spec-cache/spec-0.31.2.json`。
2. 自动执行 `moon build --target js --release`，加载 `_build/js/release/build/src/bridge/bridge.js`。
3. 逐条调用 `render_commonmark` 并与官方期望 HTML 做**逐字节精确比较**。
4. `--strict` 模式下，只要有一条不通过就以**退出码 1** 失败；当前为 **652 / 652，退出码 0**。

### 3. 构建并运行前端

Linux / macOS：

```bash
./scripts/build-web.sh
```

Windows PowerShell：

```powershell
.\scripts\build-web.ps1
```

脚本会执行 `moon build --target js --release`，并把产物复制为 `web/bridge.js`。随后启动任意静态服务器：

```bash
python -m http.server 8080 --directory web
```

打开 <http://localhost:8080/>。必须通过 HTTP 访问：`app.js` 使用原生 ES Module `import './bridge.js'`，浏览器会拒绝 `file://` 下的模块加载。

手动等价步骤：

```bash
moon build --target js --release
cp _build/js/release/build/src/bridge/bridge.js web/bridge.js
python -m http.server 8080 --directory web
```

---

## 架构与源码说明 · Architecture and source map

```text
┌──────────────────────────────────────────────────────────────┐
│ Browser                                                      │
│  index.html + style.css + app.js + explorer.js + graph-view  │
│        │                                                     │
│        │  import { ... } from './bridge.js'                  │
│        ▼                                                     │
│  bridge.js  ── MoonBit compiled to an ES Module ──          │
│        │                                                     │
│        ├── parser  Block AST → Inline AST → HTML             │
│        ├── graph   NoteStore, backlinks, unresolved, BFS     │
│        ├── layout  deterministic orbital (x, y) coordinates  │
│        └── bridge  JSON request/response envelopes           │
│                                                              │
│  localStorage: moonorbit.vault.v1 / moonorbit.layout.v1      │
└──────────────────────────────────────────────────────────────┘
```

### `src/parser` — Markdown、双链与标签

| 文件 | 职责 |
| --- | --- |
| `ast.mbt` | 块级 AST（段落、标题、代码块、HTML 块、引用、列表、表格）、`ParseOptions`（GFM 开关）、链接引用定义与 `RefMap` |
| `block.mbt` | 两阶段解析的第一阶段：块级状态机，识别 ATX/Setext 标题、主题分隔线、缩进/围栏代码、HTML 块、引用、列表、链接引用定义与段落，并保留行号范围 |
| `table.mbt` | GFM 管道表格识别、对齐解析、转义管道拆分与单元格归一化 |
| `inline.mbt` | 行内解析入口、`[[双链]]` / `#标签` 扫描、代码段边界隔离，以及编辑器使用的紧凑 HTML 渲染 |
| `inline_commonmark.mbt` | CommonMark 行内构造：链接、图片、自动链接、行内 HTML、代码段、硬/软换行等 |
| `inline_emphasis.mbt` | 强调分隔符 run 的长度配对与左右侧翼（flanking）规则 |
| `entities.mbt` | HTML5 命名字符实体表与数字字符引用解码；表数据基于 WHATWG HTML Standard `entities.json` 公开清单生成，采用排序数组 + 二分查找 |
| `render.mbt` | 纯 CommonMark 0.31.2 HTML 渲染器（供官方 spec 校验），同时承担 `parse_markdown` 的 GFM / 双链块级渲染 |
| `parser.mbt` | 两个公开入口：`parse_markdown`（GFM + 双链 / 标签）与 `render_commonmark`（关闭扩展，纯规范行为） |

### `src/graph`、`src/layout`、`src/bridge`

| 目录 | 职责 |
| --- | --- |
| `src/graph/graph.mbt` | `NoteStore`：笔记增删改、文件夹查询与移动、出链 / 标签索引、反向链接、未创建链接、1–2 跳无向 BFS 局部子图；输出按 `(hop, id)` 与 `(source, target)` 稳定排序 |
| `src/layout/layout.mbt` | 确定性 2D 轨道布局：中心固定，1 跳内圈、2 跳外圈，圆点半径 14 / 9 / 7，标签宽度与环间距避让，竖屏纵向拉伸，异常画布回退 `600 × 400` |
| `src/bridge/bridge.mbt` | JSON 边界层，导出 `get_sample_notes_json`、`render_markdown_json`、`render_commonmark`、`compute_workspace_json`、`query_notes_json` 与保留的 `bridge_status`；任何非法输入返回 `{"ok": false, "error": "…"}`，异常不逃逸到 JavaScript |
| `cmd/main/main.mbt` | 极小的命令行冒烟入口 |

### `web/` — 零依赖前端外壳

| 文件 | 职责 |
| --- | --- |
| `web/index.html` | 三栏语义结构、文件夹树、格式工具栏、图例、无障碍标签 |
| `web/style.css` | 明亮纸白主题、衬线阅读栏、可拖拽分隔条、折叠动画、轨道图谱样式 |
| `web/app.js` | `localStorage` 持久化、文件夹模型、`.md` 导入导出、分栏宽高拖拽与折叠、布局记忆、防抖请求与事件编排 |
| `web/explorer.js` | 文件夹 + `.md` 文档树渲染、折叠/展开、标签徽章与文件夹操作回调 |
| `web/graph-view.js` | SVG 图谱渲染、轨道参考圈、悬停聚焦、滚轮缩放、拖拽平移、节点拖拽与激活 |
| `web/bridge.js` | 由 MoonBit 源码生成的 ES Module；**不纳入版本控制**，由 `scripts/build-web.sh` / `scripts/build-web.ps1` 本地生成 |

### 数据流

1. `app.js` 把全部笔记（含 `folder`）、空文件夹列表、当前笔记 id、深度与画布尺寸序列化为 JSON，调用 `compute_workspace_json`。
2. MoonBit 在**单次请求内**重建无状态 `NoteStore`，解析全部正文、解析双链目标、执行无向 BFS、计算布局，并返回 JSON。
3. 前端只把返回的 `html` 放进预览、把 `(x, y)` 画成 SVG 节点与连线；不重复实现任何图算法。
4. 笔记库与界面布局分别持久化在浏览器 `localStorage`（`moonorbit.vault.v1`、`moonorbit.layout.v1`）；MoonBit 引擎无全局状态，便于测试与多实例调用。

---

## 桥接 API · Bridge API

| 函数 | 作用 |
| --- | --- |
| `get_sample_notes_json()` | 返回 6 篇互链示例笔记（3 个文件夹），其中「路线图规划」故意未创建，用于展示幽灵节点 |
| `render_markdown_json(markdown)` | 返回 `{html, links, tags}`；启用 GFM 与双链 / 标签扩展 |
| `render_commonmark(markdown)` | 返回纯 CommonMark 0.31.2 HTML，用于官方 spec 校验 |
| `compute_workspace_json(request)` | 返回当前笔记渲染结果、反向链接、未创建链接与带坐标的局部图布局 |
| `query_notes_json(request)` | 按关键词 / 标签筛选笔记，返回匹配 id、全库标签与每个标签的文档数量 |
| `bridge_status()` | 阶段 1 保留的冒烟测试入口 |

`compute_workspace_json` 请求示例：

```json
{
  "notes": [{ "id": "guide", "title": "使用指南", "content": "# 使用指南\n[[双链笔记]]", "folder": "01-快速开始" }],
  "folders": ["01-快速开始", "02-双链与标签", "03-技术架构"],
  "active_id": "guide",
  "depth": 2,
  "width": 420,
  "height": 760
}
```

响应包含 `ok`、`error`、`active_render`、`backlinks`、`unresolved_links`、`layout` 与可选的 `folders`。`folders` 是可选字段：请求不携带时保持旧的 6 键信封；携带（包括空数组）时响应追加合并后的文件夹列表，空文件夹也会保留。

标签筛选请求示例：

```json
{ "notes": ["…同上的笔记数组…"], "query": "moon", "tag": "#图谱" }
```

响应为 `{ "ok": true, "error": null, "matches": ["…id…"], "tags": ["…全部标签…"], "tag_counts": [{ "tag": "…", "count": 1 }] }`。`query` 对标题、正文、文件夹做不区分大小写的匹配；`tag` 接受 `work` 或 `#work`；两者用 AND 组合。

---

## 测试 · Testing

当前 **251 个单元测试全部通过**，覆盖四个包：

- **`src/parser`**：CommonMark 0.31.2 块级与行内语法、HTML 实体与数字字符引用、强调分隔符、链接引用定义、HTML 块、自动链接、硬/软换行；GFM 删除线、任务列表、管道表格；双链别名、标签边界、CRLF；代码块 / 行内代码 / HTML 内的双链与标签隔离；`render_commonmark` 不含任何 GFM 扩展。
- **`src/graph`**：笔记增删改、反向链接、幽灵节点、深度截断、BFS 跳数、排序稳定性、文件夹存储 / 移动 / 筛选、全文搜索与标签筛选；代码块隔离后的图谱可信性（假节点 / 幽灵节点不泄漏、真实边恢复）。
- **`src/layout`**：中心固定、14 / 9 / 7 半径、内外圈半径、节点不重叠、标签宽度估算、竖屏拉伸、异常画布回退、确定性。
- **`src/bridge`**：JSON 往返、`folder` / `folders` 往返、`query_notes_json` 关键词 / 标签 / 交集查询与标签计数、错误信封、示例库完整性。

```bash
moon check --deny-warn   # 0 警告
moon test                # Total tests: 251, passed: 251, failed: 0.
```

---

## 快速开始 · Getting started

### 环境要求 · Requirements

- **MoonBit 1.0 工具链**（本仓库验证于 `moon 0.1.20261207`）。安装说明见 <https://www.moonbitlang.com/>。
- Node.js 18+（仅用于运行 CommonMark 规范校验脚本）。
- 任意静态 HTTP 服务器：Python 3、Node.js、Caddy、Nginx 均可。

### 1. 克隆并构建 · Clone and build

```bash
git clone https://github.com/xinghuoQ/MoonOrbit.git
cd MoonOrbit
```

仓库**不包含** `web/bridge.js`：该文件内联了 MoonBit 标准库代码，为满足开源许可合规要求而排除在版本控制之外。克隆后请**先构建**生成 `web/bridge.js`，再启动本地服务器。

```bash
./scripts/build-web.sh          # Linux / macOS
.\scripts\build-web.ps1         # Windows PowerShell
```

### 2. 检查与测试（可选） · Check and test (optional)

```bash
moon info
moon check --deny-warn
moon test
node scripts/check-commonmark-spec.mjs --strict
```

### 3. 启动本地静态服务器 · Serve the web shell

```bash
python -m http.server 8080 --directory web
```

然后打开 <http://localhost:8080/>。

**为什么必须用 HTTP 而不是双击 `index.html`？** `app.js` 使用原生 ES Module `import './bridge.js'`。浏览器对 `file://` 协议下的模块导入执行严格的同源 / CORS 限制，会直接拒绝加载；通过 `http://localhost` 提供文件即可正常工作。

---

## 项目结构 · Project layout

```text
MoonOrbit/
├── moon.mod                     # MoonBit module manifest (version 1.0.0)
├── PRD.md                       # product requirements
├── README.md                    # this document
├── LICENSE                      # original code (MIT License)
├── THIRD_PARTY_LICENSES.md       # full WHATWG entity table notice (BSD-3-Clause)
├── cmd/main/                    # tiny CLI smoke entry
├── src/
│   ├── parser/                  # two-phase CommonMark + GFM + wikilinks/tags
│   │   ├── ast.mbt              # block AST, GFM switch, link definitions
│   │   ├── block.mbt            # block-level parser (phase 1)
│   │   ├── table.mbt            # GFM pipe tables
│   │   ├── inline.mbt           # wikilink/tag scanning + compat inline render
│   │   ├── inline_commonmark.mbt# CommonMark inline constructs
│   │   ├── inline_emphasis.mbt  # emphasis delimiter resolution
│   │   ├── entities.mbt         # WHATWG table (BSD-3-Clause) + decoder (MIT License)
│   │   ├── render.mbt           # CommonMark spec + GFM/wikilink rendering
│   │   └── parser.mbt           # parse_markdown / render_commonmark
│   ├── graph/                   # NoteStore, backlinks, local BFS
│   ├── layout/                  # deterministic 2D orbital layout
│   └── bridge/                  # JSON API compiled to JS
├── scripts/
│   ├── build-web.sh             # build web/bridge.js on Linux/macOS
│   ├── build-web.ps1            # build web/bridge.js on Windows PowerShell
│   └── check-commonmark-spec.mjs# official 0.31.2 conformance harness
├── web/
│   ├── index.html               # three-pane shell + folder tree + graph tools
│   ├── style.css                # light-paper design system + splitters
│   ├── app.js                   # vault model, layout memory, import/export
│   ├── explorer.js              # folder + .md document tree
│   ├── graph-view.js            # SVG orbital graph, zoom/pan/hover/drag
│   └── bridge.js                # generated by scripts/build-web.* (git-ignored)
├── _build/                      # generated by moon (git-ignored)
└── .spec-cache/                 # downloaded CommonMark spec (git-ignored)
```

> `pkg.generated.mbti` 是 `moon info` 生成的公开接口声明，属于源码清单的一部分并随源码提交；它们不是可执行构建产物。

---

## 原创声明与标准致谢 · Originality and standards

- **100% 原创实现**：本项目的 Markdown 解析器、双链 / 标签提取、笔记图谱模型、局部子图遍历、2D 布局算法与前端交互，均为原创 MoonBit / JavaScript 代码；**没有移植、复制或改写任何第三方 Markdown 解析器源码**。
- **规范参照**：语法与输出行为参照公开标准 **CommonMark 0.31.2** 与 **GitHub Flavored Markdown（GFM）** 规范；规范仅用于定义输入 / 输出契约，实现代码独立编写。
- **实体表数据来源**：[src/parser/entities.mbt](./src/parser/entities.mbt) 中的 HTML5 命名字符实体表由 WHATWG HTML Standard 的 [entities.json](https://html.spec.whatwg.org/entities.json) 生成，表数据遵循[上游 BSD-3-Clause 许可](https://github.com/whatwg/html/blob/main/LICENSE)。查找与解码逻辑由 MoonOrbit 独立编写，遵循 MIT License。文件头与 [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md) 均完整保留了上游版权声明、三条许可条件和免责声明。
- **灵感致谢（非代码来源）**：[MarkText](https://github.com/marktext/marktext) 的实时预览排版体验、[Obsidian](https://obsidian.md/) 的双链与局部图谱交互。
- **语言与工具链**：[MoonBit](https://www.moonbitlang.com/) 语言、标准库与 JS 后端。

---

## 纯净源码仓库 · Zero build artifacts

仓库严格遵循**零构建产物**策略，`git ls-files` 中只包含 MoonBit 源码、`web/` 前端源码、脚本与文档。以下内容均已由 `.gitignore` 排除，不会入库：

| 路径 / 模式 | 说明 |
| --- | --- |
| `web/bridge.js` | MoonBit 编译产物，内联标准库代码；按需本地构建 |
| `_build/` | `moon build` 输出目录 |
| `target/` | 其他构建目标输出 |
| `.spec-cache/` | 官方 CommonMark spec 的本地下载缓存 |
| `*.wasm` | WebAssembly 构建产物 |
| `*.log` | 运行日志 |

`web/bridge.js` 特别说明：它内联了 MoonBit 标准库代码，直接分发会带来开源许可合规风险，因此仓库只保留 MoonBit 源码，源码是唯一事实来源。首次克隆后运行 `scripts/build-web.sh` 或 `scripts/build-web.ps1` 在本地生成即可。

---

## 设计取舍 · Design notes

1. **为什么布局放在 MoonBit？** 布局是纯函数、边界条件多（小画布、单环、双环、节点拥挤），放在强类型语言里最容易测试。前端只消费坐标，避免两套几何逻辑漂移。
2. **为什么规范校验与编辑器渲染分两条路径？** `render_commonmark` 关闭 GFM 与双链 / 标签扩展，保证 652 条官方用例的纯净对照；`parse_markdown` 启用扩展，服务编辑器体验。两者共享解析器内核，但输出互不污染。
3. **为什么引擎无状态？** 每次请求重建索引，换来可重入、易测试、无隐藏状态的桥接层；笔记库很小，重建成本可忽略。
4. **为什么不提交 `web/bridge.js`？** 该产物内联了 MoonBit 标准库代码，直接托管会带来开源许可合规风险。仓库只保留 MoonBit 源码，用 `scripts/build-web.*` 在本地生成。
5. **安全边界**：所有 Markdown 文本与属性值先 HTML 转义再拼接；前端用 `textContent` 构建笔记列表、图例与提示，避免注入。
6. **确定性**：节点与边排序、角度分配都基于 id，图谱不会因输入顺序不同而跳动。

---

## 路线图 · Roadmap

### v1.0.0 已完成

- [x] CommonMark 0.31.2 完整兼容（官方 spec 652 / 652），并接入本地规范测试脚本
- [x] GFM 常用扩展：删除线、任务列表、基础管道表格
- [x] 双链、标签、反向链接、未创建链接与 1 / 2 跳局部图谱
- [x] 文件夹树与 `.md` 导入导出
- [x] 标签筛选胶囊栏
- [x] 左右栏拖拽调宽、一键折叠与布局记忆
- [x] 图谱节点自由拖拽

### 后续演进方向（v1.1+）

- 脚注与更多 GFM / Obsidian 扩展语法
- 全文搜索高亮
- 节点固定与整库图谱
- WebAssembly 目标与性能对比

---

## 开源协议 · License

MoonOrbit 原创源码采用 [MIT License](./LICENSE)。分发软件副本或其重要部分时，须随附版权声明和许可声明。[src/parser/entities.mbt](./src/parser/entities.mbt) 中的 WHATWG 实体表数据遵循 **BSD-3-Clause**，MIT License 不免除该表的声明保留义务。再分发含该表的源码时，须保留版权声明、三条许可条件和免责声明。以二进制形式再分发时，须在随附文档或其他材料中提供这些内容。完整声明见文件头和 [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md)。

MoonOrbit’s original code is licensed under the [MIT License](./LICENSE). The WHATWG entity table data in [src/parser/entities.mbt](./src/parser/entities.mbt) is covered by **BSD-3-Clause**. Its notice requirements still apply. The file header and [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md) both include the full copyright notice, conditions and disclaimer.

---

**MoonOrbit · 月轨** — 让笔记沿着轨道彼此相连。
**MoonOrbit** — notes in orbit around each other.
