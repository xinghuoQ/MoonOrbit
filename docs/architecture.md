[中文首页](../README.md) · [English](../README.en.md)

# 架构与源码映射 · Architecture and source map

The web app sends notes and view settings to the JS bridge. MoonBit parses the active note, indexes links, ranks search and autocomplete results, computes vault insights, validates backups and calculates node positions. The browser renders the returned HTML, text segments and SVG coordinates. The pure CommonMark path leaves editor extensions disabled.

`web/app.js` 将当前笔记库和视图参数传入桥接模块。MoonBit 每次按请求重建索引，计算渲染内容、搜索与双链补全片段、整库洞察指标、备份校验和图谱坐标。前端负责本地保存、事件处理、DOM 与 SVG 绘制。拖动节点后，前端把用户指定的位置传回 MoonBit，下一轮布局沿用这些固定点。

| 位置 | 职责 |
| --- | --- |
| `moon.pkg`、`moon_orbit.mbt`、`moon_orbit_test.mbt`、`moon_orbit_bench_test.mbt` | 根包 `xinghuoQ/moon_orbit` 统一门面（`pub using` 类型再导出）、外部视角黑盒测试与 JS/Wasm-GC 原生 `moon bench` 基准 |
| `src/parser/ast.mbt`、`block.mbt`、`table.mbt` | 定义语法树与解析开关，识别块结构、引用定义和表格 |
| `src/parser/inline.mbt`、`inline_commonmark.mbt`、`inline_emphasis.mbt`、`entities.mbt` | 行内解析、强调配对、实体解码、双链和标签提取 |
| `src/parser/frontmatter.mbt`、`footnotes.mbt`、`callout.mbt` | 文首元数据、脚注定义与回跳、提示块识别 |
| `src/parser/outline.mbt`、`render.mbt`、`refactor.mbt`、`parser.mbt` | 标题纯文本、唯一锚点、统计、HTML 渲染、安全双链重命名重构和两条解析入口 |
| `src/graph/graph.mbt`、`search.mbt`、`global.mbt`、`insights.mbt`、`discovery.mbt` | NoteStore 索引、反向链接与局部遍历、检索评分和高亮、整库图谱、双链补全、整库洞察、相关笔记推荐与 BFS 最短知识路径 |
| `src/layout/layout.mbt`、`global.mbt` | 局部同心轨道，整库按文件夹、度数降序和 ID 升序初始化，再做固定轮次的引力与斥力调整 |
| `src/layout/scene.mbt`、`clearance.mbt` | 统一布局输出、固定坐标及画布边界，减少节点和标签重叠 |
| `src/bridge/bridge.mbt`、`graph_options.mbt`、`vault_io.mbt`、`discover_refactor.mbt` | 桥接函数、示例库、图谱选项、固定点校验、双链补全、洞察、版本化备份、相关推荐、最短路径与安全双链重命名 |
| `cmd/main/main.mbt` | 纯 MoonBit CLI 演示入口，在 JS 与 Wasm-GC 双端演示解析、洞察、补全、检索、布局、推荐、路径与重命名 |
| `web/index.html`、`style.css`、`app.js` | 三栏界面、双主题、笔记与偏好存储、导入导出、大纲、滚动联动、标题改名双链同步与调用计时 |
| `web/explorer.js`、`search.js`、`wikilink-suggest.js`、`vault-insights.js`、`discovery-panel.js` | 文件夹树、快搜弹窗、`[[` 双链补全、整库备份与洞察弹窗、可能相关推荐与最短路径探索 |
| `web/graph-controls.js`、`graph-view.js` | 模式、过滤和固定偏好，SVG 绘制、缩放、平移、拖动与节点激活 |
| `scripts/build-web.*`、`build-wasm.*`、`check-commonmark-spec.mjs`、`test-bridge.mjs`、`bench.mjs` | 双端构建、CommonMark 规范验证、端到端桥接测试与性能基准 |
| `.github/workflows/ci.yml`、`pages.yml` | GitHub Actions 持续验证与 GitHub Pages 自动构建发布 |

## 核心能力总览 · Core capabilities

| 能力 | 实现与边界 |
| --- | --- |
| 纯规范路径 `render_commonmark` | 使用块级与行内两阶段解析，关闭编辑器扩展，标题不添加 `id`。CommonMark 0.31.2 官方用例全部通过 |
| 编辑器路径 `parse_markdown` | 通过 `ParseOptions` 启用扩展。支持常用 GFM 管道表格、任务列表和删除线，代码区域隔离双链、标签和脚注引用 |
| YAML Frontmatter | 文首 `---` 开始，`---` 或 `...` 闭合。解析轻量键值、`title`、`tags`、`aliases`，支持行内数组与多行列表。预览展示元数据摘要，标签与正文去重合并 |
| 脚注与 Callouts | `[^1]` 按首次引用编号，支持缩进续行、双链与回跳。NOTE、TIP、IMPORTANT、WARNING、CAUTION 支持自定义标题，`[!TIP]+` 默认展开，`[!NOTE]-` 默认折叠 |
| 大纲与统计 | 提取多级标题纯文本，重复锚点追加序号。排除 Frontmatter 后统计字符、中文单字和英文数字词组，按约 300 字词/分钟估算阅读时间 |
| 双链、补全与标签 | `[[目标]]` 或 `[[目标\|显示文字]]`，按标题、ID、元数据别名依次解析；编辑区输入 `[[` 触发 MoonBit 排序补全。支持反向链接、创建缺失笔记、`#工作/计划` 等层级标签 |
| 全文检索 | 标题、正文、文件夹匹配与标签取交集。左栏和快搜共享 MoonBit 高亮片段。快搜用 ↑ / ↓ 选择，Enter 打开，Esc 关闭 |
| 知识库洞察与整库备份 | MoonBit 计算核心枢纽笔记、孤立笔记、未创建链接、高频标签与总字数；支持版本化 JSON 整库备份导出与校验恢复 |
| 关联发现与安全重构 | 共享邻居/共享标签/同目录相关推荐一键插链；BFS 最短知识路径与 SVG 链路高亮；改名同步全库 `[[双链]]` 并严格跳过代码块与行内代码 |
| 局部与整库图谱 | 局部显示 1 / 2 跳邻居。整库按文件夹和连接度排布，可过滤孤立节点与幽灵节点。支持方向箭头、悬停聚焦、缩放和平移 |
| 节点固定 | 拖动释放后固定，Shift + 单击解除固定。两种模式分别保存坐标，MoonBit 重新布局时保留固定点并处理避让 |
| 三栏工作台 | 文件夹管理、侧栏调宽与折叠、布局记忆、格式工具栏、纸白 / 月夜主题、分屏同步开关、文档统计和实时耗时 |
| 快捷键 | `Ctrl/Cmd + K` 快搜，`Ctrl/Cmd + S` 导出，`Ctrl/Cmd + N` 新建，`Ctrl/Cmd + B / I` 粗体或斜体 |

## 项目结构 · Project layout

主要源码和脚本如下，省略包配置、测试文件与 `moon info` 维护的公开接口声明 `pkg.generated.mbti`。

```text
MoonOrbit/
├── moon.mod                     # xinghuoQ/moon_orbit@0.2.0 (mooncakes.io)
├── moon.pkg, moon_orbit.mbt     # root library facade & type re-exports
├── moon_orbit_test.mbt          # black-box public API tests
├── moon_orbit_bench_test.mbt    # native MoonBit JS & Wasm-GC benchmarks
├── .moonignore                  # package exclusions for moon publish
├── README.md / README.en.md
├── CHANGELOG.md
├── PRD.md
├── LICENSE                      # MIT License
├── THIRD_PARTY_LICENSES.md      # WHATWG BSD-3-Clause notice
├── .github/workflows/
│   ├── ci.yml                   # format, check, JS & Wasm-GC tests, bench, spec, bridge E2E
│   └── pages.yml                # build web/bridge.js & deploy GitHub Pages
├── cmd/main/main.mbt            # pure MoonBit CLI engine showcase
├── src/
│   ├── parser/
│   │   ├── ast.mbt, block.mbt, table.mbt
│   │   ├── inline.mbt, inline_commonmark.mbt, inline_emphasis.mbt
│   │   ├── entities.mbt
│   │   ├── frontmatter.mbt, footnotes.mbt, callout.mbt, outline.mbt
│   │   └── parser.mbt, render.mbt, refactor.mbt
│   ├── graph/
│   │   └── graph.mbt, search.mbt, global.mbt, insights.mbt, discovery.mbt
│   ├── layout/
│   │   └── layout.mbt, global.mbt, scene.mbt, clearance.mbt
│   └── bridge/
│       └── bridge.mbt, graph_options.mbt, vault_io.mbt, discover_refactor.mbt
├── scripts/
│   ├── build-web.sh, build-web.ps1
│   ├── build-wasm.sh, build-wasm.ps1
│   └── check-commonmark-spec.mjs, test-bridge.mjs, bench.mjs
└── web/
    ├── index.html, style.css, app.js
    ├── explorer.js, search.js, wikilink-suggest.js, vault-insights.js, discovery-panel.js
    └── graph-controls.js, graph-view.js
```

## 纯净源码仓库 · Zero build artifacts

仓库遵循**零构建产物**策略。以下路径均已由 `.gitignore` 排除，并在 GitHub Actions CI 中通过 `git ls-files -ci --exclude-standard` 强制门禁，匹配文件数为 0。

| 路径 / 模式 | 说明 |
| --- | --- |
| `web/bridge.js` | MoonBit 编译产物，内联标准库代码；按需本地构建或由 Pages CI 生成 |
| `_build/` | `moon build` 输出目录 |
| `target/` | 其他构建目标输出 |
| `.spec-cache/` | 官方 CommonMark spec 的本地下载缓存 |
| `*.wasm` | WebAssembly 构建产物 |
| `*.log` | 运行日志 |
