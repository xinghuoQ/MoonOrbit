# 更新日志 · Changelog

All notable changes to **MoonOrbit（月轨）** are documented in this file.

## [0.2.0 (mooncakes.io) / v1.3.0] - 2026-12-30

### Added
- **相关笔记发现引擎（`src/graph/discovery.mbt`）**：新增 `NoteStore::related_notes` 与 `related_notes_json`，基于共享无向邻居（+30）、共享标签（+20）与同文件夹（+10）为未链接笔记打分推荐；Web 端在反向链接区下方展示「可能相关」胶囊，支持点击跳转与 `+` 一键插入 `[[双链]]`。
- **最短知识路径探索（`src/graph/discovery.mbt`）**：新增 `NoteStore::shortest_path` 与 `shortest_path_json`，使用确定性 BFS 计算任意两篇笔记之间的最短跳转路径；Web 端图谱栏新增路径选择器，可在 SVG 图谱中高亮整条路径与经过的边。
- **安全双链重命名重构（`src/parser/refactor.mbt` & `src/bridge/discover_refactor.mbt`）**：新增 `rewrite_wikilinks` 与 `rename_note_links_json`，全库同步更新 `[[旧标题]]` 与 `[[旧标题|别名]]`，严格跳过 YAML Frontmatter、围栏/缩进代码块、行内代码跨度与转义括号；Web 端修改笔记标题后自动检测引用并提示一键同步。
- 根包门面 `xinghuoQ/moon_orbit`、CLI 演示（`cmd/main`）、黑盒测试与原生 `moon bench` 均已覆盖上述三项新能力（全库增至 **340 项双端测试**、**6 项原生基准**、**13 个桥接导出**）。

## [0.1.2 (mooncakes.io)] - 2026-12-28

### Added
- 新增根包统一门面 `xinghuoQ/moon_orbit`（[moon.pkg](./moon.pkg)、[moon_orbit.mbt](./moon_orbit.mbt)），通过 `pub using` 再导出全部核心类型，外部项目仅导入 `"xinghuoQ/moon_orbit"` 即可一站式调用解析、建库、检索、补全、洞察与局部/整库布局。
- 新增标准外部黑盒测试（[moon_orbit_test.mbt](./moon_orbit_test.mbt)），全库单元测试增至 **330 项**（JS & Wasm-GC 双端全通过）。
- 新增 5 项 MoonBit 原生 `@bench.T` 基准测试（[moon_orbit_bench_test.mbt](./moon_orbit_bench_test.mbt)），实测 `moon bench --target wasm-gc` 较 JS 后端提速 **1.10×–3.11×**，并纳入 CI 双端编译检查。

## [0.1.1 (mooncakes.io)] - 2026-12-27

### Improved
- 为 `src/graph`（`VaultNode`、`VaultGraph`、`SearchSegment`、`SearchResult`、`LinkSuggestion`、`VaultInsights` 等）与 `src/layout`（`Pin`、`SceneNode`、`Scene`、`local_scene`）补全公开 `///|` API 文档注释，完善 `mooncakes.io` 自动生成的包文档。
- 双语 README 的品牌 Banner、演示截图与 GIF 改用 GitHub Raw 绝对地址，使 `mooncakes.io` 页面也能完整显示图片，同时继续保持精简包体。

## [0.1.0 (mooncakes.io)] - 2026-12-27

### Added
- 正式发布至 **[mooncakes.io](https://mooncakes.io/docs/xinghuoQ/moon_orbit)**，模块名规范为 `xinghuoQ/moon_orbit`（版本 `0.1.0`，符合 mooncakes.io 当前 `0.x` 规范），支持 `moon add xinghuoQ/moon_orbit` 安装。
- 新增 [.moonignore](./.moonignore) 精简发包内容，并在 [.github/workflows/ci.yml](./.github/workflows/ci.yml) 中加入 `moon package --list` 持续验证。

### Changed
- 全面适配并验证于 **`moonc v1.0.0-rc3+59b6157b9`**（修复 `NoteStore` 抽象公开结构体语法，0 警告通过）。
- 更新双语 README 与基准文档，补充 `moon add` 安装方式、`moon.pkg` 导入示例与 `1.0.0-rc3` 实测性能数据。

## [1.2.0] - 2026-12-25

### Added
- **MoonBit 核心引擎 (`src/graph` & `src/bridge`)**：
  - 新增 `NoteStore::suggest_link_targets` 与 `suggest_links_json`：按标题、Frontmatter 别名、文件夹、ID 和未创建幽灵节点排序，返回可直接插入的 `insert_text`（自动处理别名冲突）与 `<mark>` 高亮分段。
  - 新增 `NoteStore::vault_insights` 与 `vault_insights_json`：统计整库文档数、文件夹数、总字数/标题数、已解析/总双链数、孤立笔记列表、未创建链接、高频标签和按度数排序的核心枢纽笔记。
  - 新增 `export_vault_json` 与 `import_vault_json`：版本化（`moonorbit-vault` v1）整库 JSON 备份导出，支持完整备份或原始笔记数组的严格校验、空白清理与缺失/重复 ID 自动规范化。
- **Web 工作台 (`web/`)**：
  - 编辑器新增 **`[[` 双链自动补全弹层**（[web/wikilink-suggest.js](./web/wikilink-suggest.js)），支持键盘上下选择、Enter/Tab 插入、别名提示与双主题配色。
  - 左侧栏新增 **导出备份 / 恢复备份** 一键整库 JSON 备份与恢复（[web/vault-insights.js](./web/vault-insights.js)）。
  - 新增 **知识库洞察弹窗**，展示实时整库指标，并支持点击枢纽笔记、孤立笔记、未创建链接与高频标签直接跳转或筛选。
- **MoonBit 生态与工程化**：
  - 升级 [cmd/main/main.mbt](./cmd/main/main.mbt) 为完整的纯 MoonBit CLI 演示入口，支持 `moon run cmd/main` 与 `moon run cmd/main --target wasm-gc`。
  - 补全 [moon.mod](./moon.mod) 的 `repository`、`readme`、`keywords` 等包生态元数据。
  - 新增 GitHub Actions CI（[.github/workflows/ci.yml](./.github/workflows/ci.yml)）、GitHub Pages 自动构建部署（[.github/workflows/pages.yml](./.github/workflows/pages.yml)）和端到端桥接集成测试（[scripts/test-bridge.mjs](./scripts/test-bridge.mjs)）。
  - 单元测试增至 **327 项**（JS 与 Wasm-GC 双端全通过），CommonMark 0.31.2 维持 **652 / 652（100%）**。

### Changed
- 使用 `moon fmt` 统一全库 MoonBit 源码与 `moon.pkg` 清单格式，并纳入 CI 强校验。
- 更新双语 README、架构文档、Bridge API 文档与 v1.2.0 性能基准，新增「作为 MoonBit 库使用」示例。

## [1.1.0] - 2026-12-23

### Added
- YAML Frontmatter 解析（`title`、`tags`、`aliases`）、标签去重合并与别名双链解析。
- 脚注自动编号、返回锚点与五种可折叠 Callouts（`NOTE`、`TIP`、`IMPORTANT`、`WARNING`、`CAUTION`）。
- 全文搜索排序、高亮摘要、`Ctrl/Cmd + K` 全局快搜、标题大纲与文档阅读统计。
- 整库星图布局、孤立/幽灵节点过滤、局部与整库独立节点固定（拖动固定、Shift + 单击解锁）。
- JS 与 Wasm-GC 双后端验证、性能基准脚本、实时 MoonBit 耗时徽章、纸白/月夜双主题与分屏同步滚动。
- 品牌 Logo、明暗自适应 Banner、中英双语 README 与演示截图/GIF。

## [1.0.2] - 2026-12-12

### Changed
- 项目原创源码开源协议切换为 MIT License，并在 [src/parser/entities.mbt](./src/parser/entities.mbt) 与 [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md) 完整保留 WHATWG HTML5 实体表数据的 BSD-3-Clause 声明。

## [1.0.1] - 2026-12-12

### Changed
- 完善开源协议与 README 文档。

## [1.0.0] - 2026-12-12

### Added
- 首个完整版本发布：纯 MoonBit 原创两阶段 Markdown 解析器通过 CommonMark 0.31.2 官方全部 652 项用例，支持 GFM 表格/任务列表/删除线、双链、标签、反向链接、1/2 跳局部图谱、文件夹树、侧栏调宽折叠与节点拖拽。
