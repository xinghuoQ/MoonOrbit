<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./assets/brand/banner-moonlit.svg">
    <img src="./assets/brand/banner-paper.svg" width="100%" alt="MoonOrbit · 月轨">
  </picture>
</h1>

<p align="center"><strong>月轨 · 用 MoonBit 编写的本地双链 Markdown 编辑器与知识图谱引擎</strong></p>

<p align="center">
  <b>简体中文</b> · <a href="./README.en.md">English</a> &nbsp; / &nbsp;
  <a href="#快速开始">快速开始</a> ·
  <a href="./assets/demo/tour.gif">12 秒演示</a> ·
  <a href="./docs/architecture.md">架构</a> ·
  <a href="./docs/bridge.md">Bridge API</a> ·
  <a href="./docs/benchmarks.md">性能基准</a>
</p>

<p align="center">
  <code>v1.1.0</code> &nbsp; <code>CommonMark 0.31.2 · 652 / 652 (100%)</code> &nbsp; <code>317 tests · JS &amp; Wasm-GC</code> &nbsp; <code>Zero npm dependencies</code><br>
  <a href="./LICENSE">MIT</a> · <a href="./THIRD_PARTY_LICENSES.md">BSD-3-Clause</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./assets/demo/moonlit.png">
  <img src="./assets/demo/paper.png" width="100%" alt="月轨的笔记库、分屏编辑与局部图谱">
</picture>

<details>
<summary>展开演示 · 从整库星图到搜索打开笔记</summary>

![切到整库星图，快搜「图谱」并打开「局部图谱」](./assets/demo/tour.gif)

[整库星图原图](./assets/demo/vault.png) · [高亮搜索原图](./assets/demo/search.png)

</details>

## 为什么用月轨

写下 `[[双链笔记]]`，右侧就会多出一条连线。即使目标还没创建，你也能在图上找到它，等有了想法再点开续写。

| 想做什么 | 在月轨里试试 |
| --- | --- |
| 整理一篇长文 | 用大纲跳到标题，分屏同步滚动对照原文与预览。底栏显示字数、标题数、阅读时长与 MoonBit 耗时 |
| 给笔记起别名 | 在 Frontmatter 写下 `aliases: [月轨入门]`，其他笔记就能用 `[[月轨入门]]` 链接回来。`tags` 会与正文标签合并 |
| 找回一段话 | 按 `Ctrl/Cmd + K`，从高亮摘要定位原文。也可在左栏按标签缩小搜索范围 |
| 看清笔记间的关系 | 从局部 1 / 2 跳切到整库，隐藏孤立或幽灵节点。拖动固定位置，Shift + 单击解除固定 |

编辑器支持 GFM 表格、任务列表、删除线、脚注和五种可折叠提示块。`parse_markdown` 启用这些扩展，`render_commonmark` 只输出标准 HTML，标题不添加 `id`。

## 快速开始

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

打开 <http://localhost:8080/>。首次使用会载入 6 篇示例笔记。打开「双链笔记」，点「月轨入门」回到使用指南，再切到整库，关掉「幽灵节点」，观察「路线图规划」如何消失。

> **保存与备份**　笔记和偏好保存在当前站点的浏览器本地存储中。更换设备、站点地址或清理浏览器数据前，用 `Ctrl/Cmd + S` 将重要笔记逐篇导出为 `.md`。

## 引擎与验证

MoonBit 负责解析、索引、高亮分段和布局坐标。网页使用原生 DOM 与 SVG。用 50 篇互链笔记测试时，JS 工作区计算平均耗时为局部 2 跳 **2.131 ms**、整库 **2.944 ms**。这是 v1.1.0 发布验证时的单机测量，不含浏览器绘制。

[实测环境与完整数据](./docs/benchmarks.md) · [架构与源码映射](./docs/architecture.md) · [接口与请求示例](./docs/bridge.md)

<details>
<summary>复现测试与基准 · 需要 Node.js 18+</summary>

```bash
moon info
moon check --deny-warn
moon test
moon test --target wasm-gc
node scripts/check-commonmark-spec.mjs --strict
node scripts/bench.mjs
```

首次规范校验会下载官方用例。运行 `node scripts/bench.mjs --json` 可获取结构化报告。

</details>

## 路线图

### v1.1.0 已完成

- [x] YAML Frontmatter、标签合并和别名跳转
- [x] 脚注、返回锚点与五种可折叠 Callouts
- [x] 全文搜索排序、高亮快搜、标题大纲与文档统计
- [x] 整库图谱、孤立与幽灵节点过滤、局部与整库节点固定
- [x] JS 与 Wasm-GC 双后端验证、性能基准与实时耗时徽章
- [x] 纸白与月夜暗色双主题、分屏双向同步滚动和新版示例库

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

欢迎提交可复现的问题或小范围改动。修改解析器时，请补充测试并运行上面的严格规范校验。提交前请确认[构建产物与缓存](./docs/architecture.md)未被跟踪。

## 原创声明与标准致谢 · Originality and standards

- **原创实现**　本项目的 Markdown 解析器、双链 / 标签提取、笔记图谱模型、局部与整库图谱、全文检索、2D 布局算法与前端交互，均为原创 MoonBit / JavaScript 代码；**没有移植、复制或改写任何第三方 Markdown 解析器源码**。
- **规范参照**　语法与输出行为参照公开标准 **CommonMark 0.31.2** 与 **GitHub Flavored Markdown（GFM）** 规范；规范仅用于定义输入 / 输出契约，实现代码独立编写。
- **实体表数据来源**　[src/parser/entities.mbt](./src/parser/entities.mbt) 中的 HTML5 命名字符实体表由 WHATWG HTML Standard 的 [entities.json](https://html.spec.whatwg.org/entities.json) 生成，表数据遵循[上游 BSD-3-Clause 许可](https://github.com/whatwg/html/blob/main/LICENSE)。查找与解码逻辑由 MoonOrbit 独立编写，遵循 MIT License。文件头与 [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md) 均完整保留了上游版权声明、三条许可条件和免责声明。
- **灵感致谢（非代码来源）**　[MarkText](https://github.com/marktext/marktext) 的实时预览排版体验、[Obsidian](https://obsidian.md/) 的双链与局部图谱交互。
- **语言与工具链**　[MoonBit](https://www.moonbitlang.com/) 语言、标准库与 JS、Wasm-GC 后端。


## 开源协议 · License

MoonOrbit 原创源码采用 [MIT License](./LICENSE)。分发软件副本或其重要部分时，须随附版权声明和许可声明。[src/parser/entities.mbt](./src/parser/entities.mbt) 中的 WHATWG 实体表数据遵循 **BSD 3-Clause License**，MIT License 不免除该表的声明保留义务。再分发含该表的源码时，须保留版权声明、三条许可条件和免责声明。以二进制形式再分发时，须在随附文档或其他材料中提供这些内容。完整声明见文件头和 [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md)。
