<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./assets/brand/banner-moonlit.svg">
    <img src="./assets/brand/banner-paper.svg" width="100%" alt="MoonOrbit · 月轨">
  </picture>
</h1>

<p align="center"><strong>月轨 v1.1.0 · 用 MoonBit 编写的本地双链 Markdown 编辑器与知识图谱引擎</strong></p>

`CommonMark 0.31.2 · 652 / 652（100%）` · `317 unit tests（JS & Wasm-GC）` · [MIT](./LICENSE) & [BSD-3-Clause](./THIRD_PARTY_LICENSES.md) · `Zero npm dependencies`

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./assets/demo/moonlit.png">
  <img src="./assets/demo/paper.png" width="100%" alt="月轨三栏工作台，左侧为笔记库，中间对照 Markdown 与预览，右侧显示局部图谱">
</picture>

<details>
<summary>看操作演示 · 切换月夜主题、浏览整库星图、快搜并打开笔记</summary>

![从使用指南切换到整库星图，按 Ctrl/Cmd + K 搜索「图谱」，回车打开「局部图谱」](./assets/demo/tour.gif)

[整库星图原图](./assets/demo/vault.png) · [高亮搜索原图](./assets/demo/search.png)

</details>

## 项目简介 · Overview

在 MoonOrbit 里写下 `[[双链笔记]]`，就能从一篇笔记走到另一篇。右侧图谱同步显示它们的关系。切换到整库星图，可以跨文件夹查看连接，拖动节点固定位置，或隐藏还没创建的笔记。

- **写作**　纸白与月夜暗色随时切换。分屏默认双向同步滚动，也可独立阅读或切到纯编辑、纯预览。Frontmatter 管理标签和别名，脚注与 Callouts 收纳补充说明。
- **定位**　点大纲跳到标题，用 `Ctrl/Cmd + K` 快搜并查看高亮摘要。底栏显示字数、标题数、预计阅读时长和实时 MoonBit 耗时，悬停徽章查看图谱模式及节点、边数。
- **保存**　笔记和偏好保存在当前浏览器的 `localStorage`。支持导入、导出 `.md`。更换设备、站点地址或清理浏览器数据前，请先导出重要笔记。

**English** · MoonOrbit is a local-first Markdown editor with wikilinks, frontmatter, footnotes, callouts and a navigable outline. Search highlighted excerpts with Ctrl/Cmd + K, pin nodes in local or vault-wide graphs, and switch between paper and moonlit themes. Both JS and Wasm-GC run the same MoonBit test suite. The web app uses the JS build with native DOM and SVG.

## 快速开始 · Getting started

安装 [MoonBit 工具链](https://www.moonbitlang.com/)。规范校验与基准脚本需要 Node.js 18+。以下静态服务器示例使用 Python 3。

```bash
git clone https://github.com/xinghuoQ/MoonOrbit.git
cd MoonOrbit
```

在仓库根目录按平台选择一条构建命令，生成本地 `web/bridge.js`。无需安装 npm 包。

| 平台 | Web 应用 | 单独构建 Wasm-GC |
| --- | --- | --- |
| Linux / macOS | `./scripts/build-web.sh` | `./scripts/build-wasm.sh` |
| Windows PowerShell | `.\scripts\build-web.ps1` | `.\scripts\build-wasm.ps1` |

运行 `python -m http.server 8080 --directory web`，访问 <http://localhost:8080/>。部署到静态服务器时使用构建后的 `web/` 目录。

**第一次体验**　没有已保存笔记库时会打开「使用指南」。从大纲跳到「代码里的双链」，确认代码里的假链接没有生成节点。打开「双链笔记」，点「月轨入门」通过别名返回。切换到整库，关闭「幽灵节点」即可看到「路线图规划」消失。

## 核心能力总览 · Core capabilities

| 能力 | 实现与边界 |
| --- | --- |
| 纯规范路径 `render_commonmark` | 使用块级与行内两阶段解析，关闭编辑器扩展，标题不添加 `id`。CommonMark 0.31.2 官方用例全部通过 |
| 编辑器路径 `parse_markdown` | 通过 `ParseOptions` 启用扩展。支持常用 GFM 管道表格、任务列表和删除线，代码区域隔离双链、标签和脚注引用 |
| YAML Frontmatter | 文首 `---` 开始，`---` 或 `...` 闭合。解析轻量键值、`title`、`tags`、`aliases`，支持行内数组与多行列表。预览展示元数据摘要，标签与正文去重合并 |
| 脚注与 Callouts | `[^1]` 按首次引用编号，支持缩进续行、双链与回跳。NOTE、TIP、IMPORTANT、WARNING、CAUTION 支持自定义标题，`[!TIP]+` 默认展开，`[!NOTE]-` 默认折叠 |
| 大纲与统计 | 提取多级标题纯文本，重复锚点追加序号。排除 Frontmatter 后统计字符、中文单字和英文数字词组，按约 300 字词/分钟估算阅读时间 |
| 双链与标签 | `[[目标]]` 或 `[[目标\|显示文字]]`，按标题、ID、元数据别名依次解析。支持反向链接、创建缺失笔记、`#工作/计划` 等层级标签 |
| 全文检索 | 标题、正文、文件夹匹配与标签取交集。左栏和快搜共享 MoonBit 高亮片段。快搜用 ↑ / ↓ 选择，Enter 打开，Esc 关闭 |
| 局部与整库图谱 | 局部显示 1 / 2 跳邻居。整库按文件夹和连接度排布，可过滤孤立节点与幽灵节点。支持方向箭头、悬停聚焦、缩放和平移 |
| 节点固定 | 拖动释放后固定，Shift + 单击解除固定。两种模式分别保存坐标，MoonBit 重新布局时保留固定点并处理避让 |
| 三栏工作台 | 文件夹管理、侧栏调宽与折叠、布局记忆、格式工具栏、纸白 / 月夜主题、分屏同步开关、文档统计和实时耗时 |
| 快捷键 | `Ctrl/Cmd + K` 快搜，`Ctrl/Cmd + S` 导出，`Ctrl/Cmd + N` 新建，`Ctrl/Cmd + B / I` 粗体或斜体 |

## 可复现验证与性能基准 · Verification and benchmarks

### 终审记录 · Release checks

在仓库根目录依次执行下列命令。默认目标由 `moon.mod` 的 `preferred_target = "js"` 指定。

| 命令 | 本次结果 |
| --- | --- |
| `moon info` | 通过，公开接口已是最新 |
| `moon check --deny-warn` | 通过，0 警告 |
| `moon test` | JS 317 / 317，失败 0 |
| `moon test --target wasm-gc` | Wasm-GC 317 / 317，失败 0 |
| `node scripts/check-commonmark-spec.mjs --strict` | `Total: 652 / 652 (100.00%)`，退出码 0 |
| `node scripts/bench.mjs` | 两个后端构建成功，四组 JS 负载通过结果校验 |
| `node scripts/bench.mjs --json` | JSON 解析成功，包含 4 组负载与 2 个桥接产物 |

规范脚本首次下载 [CommonMark 0.31.2 官方用例](https://spec.commonmark.org/0.31.2/spec.json)，缓存至 `.spec-cache/spec-0.31.2.json`。脚本加载 JS release 桥接模块，逐条比较 `render_commonmark` 的输出和期望 HTML。严格模式遇到任何不一致都会返回非零退出码。

`./scripts/build-wasm.sh` 与 `.\scripts\build-wasm.ps1` 在本次 Windows 环境分别通过 Git Bash、PowerShell 执行。两者均在 `_build/wasm-gc/release/` 下报告 `main.wasm` 0.54 KB 和 `bridge.wasm` 336.74 KB。

### JS 性能 · JS release benchmarks

本次环境为 Windows x64（10.0.26200），Intel Core i7-13620H，Node.js v24.18.0，moon 0.1.20261207。下表取自一次 `node scripts/bench.mjs` 文本输出。`--json` 独立运行，仅用于核验结构。不同机器和系统负载会影响耗时。

每组使用内存生成的固定输入，预热 10 次，计时 40 次。p50 为中位数，p95 为第 95 百分位耗时。吞吐量用 UTF-8 输入大小除以平均耗时计算，1 KB = 1024 字节。

| 负载 | 输入 KB | 平均 ms | p50 ms | p95 ms | KB/s |
| --- | ---: | ---: | ---: | ---: | ---: |
| CommonMark 长文档 | 29.99 | 4.047 | 4.072 | 4.643 | 7410.2 |
| Rich Markdown 富语法文档 | 18.76 | 3.844 | 3.743 | 4.767 | 4881.7 |
| Workspace local · 局部 2 跳 | 14.62 | 2.131 | 2.086 | 2.525 | 6862.5 |
| Workspace global · 整库星图 | 14.62 | 2.944 | 2.859 | 3.910 | 4967.6 |

前两组分别调用 `render_commonmark` 和 `render_markdown_json`。工作区两组使用相同的 50 篇互链笔记、5 个文件夹和 960 × 720 画布，计入解析、索引、布局及响应 JSON 序列化。计时不含构建、输入生成或浏览器绘制。

### 桥接产物体积 · Release bridge sizes

| 后端 | 文件 | 原始 KB | gzip KB（级别 9） |
| --- | --- | ---: | ---: |
| JS | `bridge.js` | 838.35 | 122.91 |
| Wasm-GC | `bridge.wasm` | 336.74 | 130.46 |

本次 Wasm-GC 原始文件较小，gzip 后 JS 文件较小。这里只比较桥接模块，不含页面、样式或其他资源。

**Wasm-GC 字符串边界**　Node 成功实例化模块，并把 `bridge_status` 返回的 Wasm 字符串直接交给 `render_commonmark`。这种调用只传递模块内部的字符串引用。要从 JS 传入任意文本并读取结果，还需要适配双方的字符串传递约定（ABI）。本次只报告 Wasm-GC 的测试、基本调用验证与体积，未测量其解析吞吐量。

## 架构与源码映射 · Architecture and source map

`web/app.js` 将当前笔记库和视图参数传入桥接模块。MoonBit 每次按请求重建索引，计算渲染内容、搜索片段和图谱坐标。前端负责本地保存、事件处理、DOM 与 SVG 绘制。拖动节点后，前端把用户指定的位置传回 MoonBit，下一轮布局沿用这些固定点。

| 位置 | 职责 |
| --- | --- |
| `src/parser/ast.mbt`、`block.mbt`、`table.mbt` | 定义语法树与解析开关，识别块结构、引用定义和表格 |
| `src/parser/inline.mbt`、`inline_commonmark.mbt`、`inline_emphasis.mbt`、`entities.mbt` | 行内解析、强调配对、实体解码、双链和标签提取 |
| `src/parser/frontmatter.mbt`、`footnotes.mbt`、`callout.mbt` | 文首元数据、脚注定义与回跳、提示块识别 |
| `src/parser/outline.mbt`、`render.mbt`、`parser.mbt` | 标题纯文本、唯一锚点、统计、HTML 渲染和两条解析入口 |
| `src/graph/graph.mbt`、`search.mbt`、`global.mbt` | NoteStore 索引、反向链接与局部遍历，检索评分和高亮，整库有向边去重、过滤与度数 |
| `src/layout/layout.mbt`、`global.mbt` | 局部同心轨道，整库按文件夹、度数降序和 ID 升序初始化，再做固定轮次的引力与斥力调整 |
| `src/layout/scene.mbt`、`clearance.mbt` | 统一布局输出、固定坐标及画布边界，减少节点和标签重叠 |
| `src/bridge/bridge.mbt`、`graph_options.mbt` | 桥接函数、请求与响应、示例库、图谱选项和固定点校验 |
| `web/index.html`、`style.css`、`app.js` | 三栏界面、双主题、笔记与偏好存储、导入导出、大纲、滚动联动与调用计时 |
| `web/explorer.js`、`search.js` | 文件夹树、笔记列表、快搜面板与高亮文本节点 |
| `web/graph-controls.js`、`graph-view.js` | 模式、过滤和固定偏好，SVG 绘制、缩放、平移、拖动与节点激活 |
| `scripts/build-web.sh`、`build-web.ps1`、`build-wasm.sh`、`build-wasm.ps1` | 构建 JS 或 Wasm-GC，只有 Web 构建脚本复制 JS 模块到前端目录 |
| `scripts/check-commonmark-spec.mjs`、`bench.mjs` | 官方规范逐例验证、双后端体积对比与 JS 基准 |

## 桥接接口 · Bridge API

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

### 工作区 · Workspace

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

### 全文检索 · Search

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

## 项目结构 · Project layout

主要源码和脚本如下，省略包配置、测试文件与 `moon info` 维护的公开接口声明 `pkg.generated.mbti`。

```text
MoonOrbit/
├── moon.mod                     # version 1.1.0
├── README.md
├── PRD.md
├── LICENSE                      # MIT License
├── THIRD_PARTY_LICENSES.md       # WHATWG BSD-3-Clause notice
├── cmd/main/main.mbt            # CLI smoke test
├── src/
│   ├── parser/
│   │   ├── ast.mbt, block.mbt, table.mbt
│   │   ├── inline.mbt, inline_commonmark.mbt, inline_emphasis.mbt
│   │   ├── entities.mbt
│   │   ├── frontmatter.mbt, footnotes.mbt, callout.mbt, outline.mbt
│   │   └── parser.mbt, render.mbt
│   ├── graph/
│   │   └── graph.mbt, search.mbt, global.mbt
│   ├── layout/
│   │   └── layout.mbt, global.mbt, scene.mbt, clearance.mbt
│   └── bridge/
│       └── bridge.mbt, graph_options.mbt
├── scripts/
│   ├── build-web.sh, build-web.ps1
│   ├── build-wasm.sh, build-wasm.ps1
│   └── check-commonmark-spec.mjs, bench.mjs
└── web/
    ├── index.html, style.css, app.js
    ├── explorer.js, search.js
    └── graph-controls.js, graph-view.js
```

## 原创声明与标准致谢 · Originality and standards

- **原创实现**　本项目的 Markdown 解析器、双链 / 标签提取、笔记图谱模型、局部与整库图谱、全文检索、2D 布局算法与前端交互，均为原创 MoonBit / JavaScript 代码；**没有移植、复制或改写任何第三方 Markdown 解析器源码**。
- **规范参照**　语法与输出行为参照公开标准 **CommonMark 0.31.2** 与 **GitHub Flavored Markdown（GFM）** 规范；规范仅用于定义输入 / 输出契约，实现代码独立编写。
- **实体表数据来源**　[src/parser/entities.mbt](./src/parser/entities.mbt) 中的 HTML5 命名字符实体表由 WHATWG HTML Standard 的 [entities.json](https://html.spec.whatwg.org/entities.json) 生成，表数据遵循[上游 BSD-3-Clause 许可](https://github.com/whatwg/html/blob/main/LICENSE)。查找与解码逻辑由 MoonOrbit 独立编写，遵循 MIT License。文件头与 [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md) 均完整保留了上游版权声明、三条许可条件和免责声明。
- **灵感致谢（非代码来源）**　[MarkText](https://github.com/marktext/marktext) 的实时预览排版体验、[Obsidian](https://obsidian.md/) 的双链与局部图谱交互。
- **语言与工具链**　[MoonBit](https://www.moonbitlang.com/) 语言、标准库与 JS、Wasm-GC 后端。

---

## 纯净源码仓库 · Zero build artifacts

仓库遵循**零构建产物**策略。以下路径均已由 `.gitignore` 排除，本次终审核对 `git ls-files`，匹配文件数为 0。

| 路径 / 模式 | 说明 |
| --- | --- |
| `web/bridge.js` | MoonBit 编译产物，内联标准库代码；按需本地构建 |
| `_build/` | `moon build` 输出目录 |
| `target/` | 其他构建目标输出 |
| `.spec-cache/` | 官方 CommonMark spec 的本地下载缓存 |
| `*.wasm` | WebAssembly 构建产物 |
| `*.log` | 运行日志 |

Web 构建脚本在本地生成 `web/bridge.js`，该文件包含编译后的引擎与标准库代码。Wasm-GC 产物留在 `_build/`。提交前可用 `git ls-files -ci --exclude-standard` 检查是否误跟踪了被忽略的文件。

## 路线图 · Roadmap

### v1.1.0 已完成

- [x] YAML Frontmatter、标签合并和别名跳转
- [x] 脚注、返回锚点与五种可折叠 Callouts
- [x] 全文搜索排序、高亮快搜、标题大纲与文档统计
- [x] 整库图谱、孤立与幽灵节点过滤、局部与整库节点固定
- [x] JS 与 Wasm-GC 双后端验证、性能基准与实时耗时徽章
- [x] 纸白与月夜暗色双主题、分屏双向同步滚动和新版示例库

### v1.0.0 已完成

- [x] CommonMark 0.31.2 完整兼容（官方 spec 652 / 652），并接入本地规范测试脚本
- [x] GFM 常用扩展：删除线、任务列表、基础管道表格
- [x] 双链、标签、反向链接、未创建链接与 1 / 2 跳局部图谱
- [x] 文件夹树与 `.md` 导入导出
- [x] 标签筛选胶囊栏
- [x] 左右栏拖拽调宽、一键折叠与布局记忆
- [x] 图谱节点自由拖拽

## 开源协议 · License

MoonOrbit 原创源码采用 [MIT License](./LICENSE)。分发软件副本或其重要部分时，须随附版权声明和许可声明。[src/parser/entities.mbt](./src/parser/entities.mbt) 中的 WHATWG 实体表数据遵循 **BSD 3-Clause License**，MIT License 不免除该表的声明保留义务。再分发含该表的源码时，须保留版权声明、三条许可条件和免责声明。以二进制形式再分发时，须在随附文档或其他材料中提供这些内容。完整声明见文件头和 [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md)。

MoonOrbit’s original code is licensed under the [MIT License](./LICENSE). The WHATWG entity table data in [src/parser/entities.mbt](./src/parser/entities.mbt) is covered by **BSD 3-Clause License**. Its notice requirements still apply. The file header and [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md) both include the full copyright notice, conditions and disclaimer.

---

**MoonOrbit · 月轨** — 让笔记沿着轨道彼此相连。
**MoonOrbit** — notes in orbit around each other.
