<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/brand/banner-moonlit.svg">
    <img src="https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/brand/banner-paper.svg" width="100%" alt="MoonOrbit · 月轨">
  </picture>
</h1>

<p align="center"><strong>月轨 · 用 MoonBit 编写的本地双链 Markdown 编辑器与知识图谱引擎</strong></p>

<p align="center">
  <b>简体中文</b> · <a href="./README.en.md">English</a> &nbsp; / &nbsp;
  <a href="https://xinghuoQ.github.io/MoonOrbit/">在线体验</a> ·
  <a href="https://mooncakes.io/docs/xinghuoQ/moon_orbit">mooncakes.io</a> ·
  <a href="#快速开始">快速开始</a> ·
  <a href="#作为-moonbit-库与-cli-使用">MoonBit 库</a> ·
  <a href="https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/tour.gif">12 秒演示</a> ·
  <a href="./docs/architecture.md">架构</a> ·
  <a href="./docs/bridge.md">Bridge API</a> ·
  <a href="./docs/benchmarks.md">性能基准</a> ·
  <a href="./CHANGELOG.md">更新日志</a>
</p>

<p align="center">
  <a href="https://github.com/xinghuoQ/MoonOrbit/actions/workflows/ci.yml"><img src="https://github.com/xinghuoQ/MoonOrbit/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <br>
  <code>mooncakes: xinghuoQ/moon_orbit@0.1.2</code> &nbsp; <code>moonc >= 1.0.0-rc3</code> &nbsp; <code>CommonMark 0.31.2 · 652 / 652 (100%)</code> &nbsp; <code>330 tests · 5 native benches · JS &amp; Wasm-GC</code><br>
  <code>Zero npm dependencies</code> &nbsp; <a href="./LICENSE">MIT</a> · <a href="./THIRD_PARTY_LICENSES.md">BSD-3-Clause</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/moonlit.png">
  <img src="https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/paper.png" width="100%" alt="月轨的笔记库、分屏编辑与局部图谱">
</picture>

<details>
<summary>展开演示 · 从整库星图到搜索打开笔记</summary>

![切到整库星图，快搜「图谱」并打开「局部图谱」](https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/tour.gif)

[整库星图原图](https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/vault.png) · [高亮搜索原图](https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/search.png)

</details>

## 为什么用月轨

写下 `[[双链笔记]]`，右侧就会多出一条连线。即使目标还没创建，你也能在图上找到它，等有了想法再点开续写。

| 想做什么 | 在月轨里试试 |
| --- | --- |
| 流畅编写双链 | 在编辑区输入 `[[` 触发 MoonBit 双链自动补全，支持按标题、别名与未创建幽灵节点排序，回车或 Tab 插入 |
| 整理一篇长文 | 用大纲跳到标题，分屏同步滚动对照原文与预览。底栏显示字数、标题数、阅读时长与 MoonBit 耗时 |
| 给笔记起别名 | 在 Frontmatter 写下 `aliases: [月轨入门]`，其他笔记就能用 `[[月轨入门]]` 链接回来。`tags` 会与正文标签合并 |
| 找回一段话 | 按 `Ctrl/Cmd + K`，从高亮摘要定位原文。也可在左栏按标签缩小搜索范围 |
| 看清笔记间的关系 | 从局部 1 / 2 跳切到整库，隐藏孤立或幽灵节点。拖动固定位置，Shift + 单击解除固定 |
| 体检与整库备份 | 点击「库洞察」查看核心枢纽笔记、孤立笔记与未创建链接；一键「导出备份 / 恢复备份」整库 JSON |

编辑器支持 GFM 表格、任务列表、删除线、脚注和五种可折叠提示块。`parse_markdown` 启用这些扩展，`render_commonmark` 只输出标准 HTML，标题不添加 `id`。

## 快速开始

### 在线免安装体验

无需配置本地环境，直接打开 GitHub Pages（由 CI 自动从 MoonBit 源码构建发布）：**<https://xinghuoQ.github.io/MoonOrbit/>**

### 本地运行

安装 [MoonBit 工具链](https://www.moonbitlang.com/)。以下示例使用 Python 3 启动静态服务器。

```bash
git clone https://github.com/xinghuoQ/MoonOrbit.git
cd MoonOrbit
```

在仓库根目录按平台运行 **Web 应用** 列的命令，生成 `web/bridge.js`。日常使用只需要 JS 构建。

| 平台 | Web 应用 | 单独构建 Wasm-GC |
| --- | --- | --- |
| Linux / macOS | `./scripts/build-web.sh` | `./scripts/build-wasm.sh` |
| Windows PowerShell | `.\scripts\build-web.ps1` | `.\scripts\build-wasm.ps1` |

```bash
python -m http.server 8080 --directory web
```

打开 <http://localhost:8080/>。首次使用会载入 6 篇示例笔记。在编辑区输入 `[[月轨` 体验别名补全，点击左侧「库洞察」查看枢纽笔记与孤立统计，切到整库并关掉「幽灵节点」，观察「路线图规划」如何消失。

> **保存与备份**　笔记和偏好保存在当前站点的浏览器本地存储中。可通过左栏「导出备份」将全部笔记与文件夹一键保存为版本化 JSON（随时通过「恢复备份」校验并还原），也可用 `Ctrl/Cmd + S` 导出单篇 `.md`。

## 作为 MoonBit 库与 CLI 使用

MoonOrbit 已发布至 **[mooncakes.io](https://mooncakes.io/docs/xinghuoQ/moon_orbit)**（要求 `moonc >= 1.0.0-rc3`）。根包 `xinghuoQ/moon_orbit` 通过统一门面（`pub using` 类型再导出）一站式暴露解析、建库、检索、补全、洞察与 2D 布局能力，也可按需直接导入子包或运行双端 CLI / 原生基准：

```bash
# 作为依赖安装到你的 MoonBit 项目
moon add xinghuoQ/moon_orbit

# 在仓库根目录运行纯 MoonBit CLI 演示或原生双端基准
moon run cmd/main
moon run cmd/main --target wasm-gc
moon bench
moon bench --target wasm-gc
```

在你的 `moon.pkg` 中只需导入根包：

```text
import {
  "xinghuoQ/moon_orbit",
}
```

在 MoonBit 代码中直接调用：

```moonbit
let parsed = @moon_orbit.parse_markdown("# 笔记\n\n连接 [[目标]] #moonbit")
let html = @moon_orbit.render_commonmark("**CommonMark 0.31.2**")

let store = @moon_orbit.store_from_notes([
  @moon_orbit.note("a", "笔记 A", "参见 [[笔记 B]] #moonbit", folder="研究"),
  @moon_orbit.note("b", "笔记 B", "---\naliases: [核心]\n---", folder="研究"),
])
let hits = @moon_orbit.search_vault(store, "笔记", tag="#moonbit")
let suggestions = @moon_orbit.suggest_links(store, "核心")
let insights = @moon_orbit.vault_insights(store, top_limit=5)
let scene = @moon_orbit.local_scene(store, "a", depth=2, width=800.0, height=600.0)
```

公开接口签名详见自动生成的 `pkg.generated.mbti`（[root](./pkg.generated.mbti)、[parser](./src/parser/pkg.generated.mbti)、[graph](./src/graph/pkg.generated.mbti)、[layout](./src/layout/pkg.generated.mbti)、[bridge](./src/bridge/pkg.generated.mbti)）。

## 引擎与验证

MoonBit 负责解析、索引、双链补全排序、知识库洞察、高亮分段和布局坐标。网页使用原生 DOM 与 SVG。在 `moonc v1.0.0-rc3` 实测中，原生 `moon bench` 的 **Wasm-GC 后端比 JS 快 1.85×–3.11×**（30 篇笔记搜索与补全仅 **45.45 µs**，局部 + 整库双布局 **704.04 µs**）；50 篇笔记的 JS JSON 工作区平均耗时为局部 2 跳 **2.175 ms**、整库 **2.722 ms**。

[实测环境与完整数据](./docs/benchmarks.md) · [架构与源码映射](./docs/architecture.md) · [接口与请求示例](./docs/bridge.md)

<details>
<summary>复现测试与基准 · 需要 Node.js 18+</summary>

```bash
moon info
moon fmt --check
moon check --deny-warn
moon test
moon test --target wasm-gc
moon bench
moon bench --target wasm-gc
moon run cmd/main
moon run cmd/main --target wasm-gc
moon package --list
node scripts/check-commonmark-spec.mjs --strict
node scripts/test-bridge.mjs
node scripts/bench.mjs
```

首次规范校验会下载官方用例。运行 `node scripts/bench.mjs --json` 可获取结构化报告。

</details>

## 路线图

### 已完成（`xinghuoQ/moon_orbit@0.1.2` / `v1.2.x`）

- [x] 根包统一入口 `xinghuoQ/moon_orbit`（`pub using` 类型再导出）、标准黑盒测试与双端原生 `moon bench` 基准
- [x] 上架 **[mooncakes.io](https://mooncakes.io/docs/xinghuoQ/moon_orbit)**（`moon add xinghuoQ/moon_orbit`），全面适配 `moonc >= 1.0.0-rc3`
- [x] `[[` 双链自动补全（MoonBit 标题/别名/幽灵节点排序与高亮分段）
- [x] 整库版本化 JSON 备份导出与校验恢复（`export_vault_json` / `import_vault_json`）
- [x] 知识库健康度与枢纽统计洞察弹窗（`vault_insights_json`）
- [x] 纯 MoonBit CLI 演示（`moon run cmd/main`，JS & Wasm-GC 双端一致）与 `moon.mod` 生态元数据
- [x] GitHub Actions 自动化 CI、GitHub Pages 自动部署与端到端 Bridge 集成测试

<details>
<summary>v1.1.0 已完成</summary>

- [x] YAML Frontmatter、标签合并和别名跳转
- [x] 脚注、返回锚点与五种可折叠 Callouts
- [x] 全文搜索排序、高亮快搜、标题大纲与文档统计
- [x] 整库图谱、孤立与幽灵节点过滤、局部与整库节点固定
- [x] JS 与 Wasm-GC 双后端验证、性能基准与实时耗时徽章
- [x] 纸白与月夜暗色双主题、分屏双向同步滚动和新版示例库

</details>

<details>
<summary>v1.0.0 已完成</summary>

- [x] CommonMark 0.31.2 完整兼容（官方 spec 652 / 652），并接入本地规范测试脚本
- [x] GFM 常用扩展：删除线、任务列表、基础管道表格
- [x] 双链、标签、反向链接、未创建链接与 1 / 2 跳局部图谱
- [x] 文件夹树与 `.md` 导入导出
- [x] 标签筛选胶囊栏
- [x] 左右栏拖拽调宽、一键折叠与布局记忆
- [x] 图谱节点自由拖拽

</details>

## 参与贡献

欢迎提交可复现的问题或小范围改动。修改解析器时，请补充测试并运行上面的严格规范校验。提交前请确认[构建产物与缓存](./docs/architecture.md)未被跟踪，且 `moon fmt --check` 与 `moon check --deny-warn` 通过。

## 原创声明与标准致谢 · Originality and standards

- **原创实现**　本项目的 Markdown 解析器、双链 / 标签提取、笔记图谱模型、双链补全与洞察分析、局部与整库图谱、全文检索、2D 布局算法与前端交互，均为原创 MoonBit / JavaScript 代码；**没有移植、复制或改写任何第三方 Markdown 解析器源码**。
- **规范参照**　语法与输出行为参照公开标准 **CommonMark 0.31.2** 与 **GitHub Flavored Markdown（GFM）** 规范；规范仅用于定义输入 / 输出契约，实现代码独立编写。
- **实体表数据来源**　[src/parser/entities.mbt](./src/parser/entities.mbt) 中的 HTML5 命名字符实体表由 WHATWG HTML Standard 的 [entities.json](https://html.spec.whatwg.org/entities.json) 生成，表数据遵循[上游 BSD-3-Clause 许可](https://github.com/whatwg/html/blob/main/LICENSE)。查找与解码逻辑由 MoonOrbit 独立编写，遵循 MIT License。文件头与 [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md) 均完整保留了上游版权声明、三条许可条件和免责声明。
- **灵感致谢（非代码来源）**　[MarkText](https://github.com/marktext/marktext) 的实时预览排版体验、[Obsidian](https://obsidian.md/) 的双链与局部图谱交互。
- **语言与工具链**　[MoonBit](https://www.moonbitlang.com/) 语言、标准库与 JS、Wasm-GC 后端。

## 开源协议 · License

MoonOrbit 原创源码采用 [MIT License](./LICENSE)。分发软件副本或其重要部分时，须随附版权声明和许可声明。[src/parser/entities.mbt](./src/parser/entities.mbt) 中的 WHATWG 实体表数据遵循 **BSD 3-Clause License**，MIT License 不免除该表的声明保留义务。再分发含该表的源码时，须保留版权声明、三条许可条件和免责声明。以二进制形式再分发时，须在随附文档或其他材料中提供这些内容。完整声明见文件头和 [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md)。
