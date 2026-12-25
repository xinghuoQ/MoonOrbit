# MoonOrbit（月轨）— 基于 MoonBit 的双链 Markdown 编辑器与局部图谱引擎

> **文档说明**：本文档为项目启动阶段的初始 MVP 规划草案。当前最新版本（`v1.2.0`）已超出最初 MVP 范围，完整能力、架构与更新记录请参见 [README.md](./README.md)、[CHANGELOG.md](./CHANGELOG.md) 与 [docs/architecture.md](./docs/architecture.md)。

## 1. 项目定位与目标
MoonOrbit 是一个面向 2026 MoonBit 黑客松的开源项目，结合了 MarkText 的清爽实时预览体验与 Obsidian 的局部关系图谱（Local Graph）能力。
采用 **“重 MoonBit 核心引擎 + 轻 Web 界面”** 架构：所有解析、双链索引、图谱计算与节点布局均由 MoonBit 实现并编译为 JS，前端仅保留极简原生 HTML/CSS/JS 作为渲染外壳。

## 2. 技术栈与目录规范
- **核心引擎**：MoonBit 1.0（编译目标：`--target js`）
- **轻界面**：原生 HTML + CSS + Vanilla JS（零前端构建依赖，本地静态服务即可运行）
- **目录结构**：
  - `src/parser/`：Markdown 转 HTML + `[[双链]]` 与 `#标签` 提取
  - `src/graph/`：笔记库管理、正向链接/反向链接（Backlinks）、局部图谱子图提取（支持 1 跳 / 2 跳深度）
  - `src/layout/`：局部图谱 2D 节点坐标布局算法（中心径向 / 简易力导向，确定性输出便于测试）
  - `src/bridge/`：面向 JS 的 JSON 输入输出桥接层
  - `web/`：极简网页界面（`index.html`, `style.css`, `app.js`）
  - `README.md`：项目说明、构建步骤与演示说明

## 3. 核心功能范围（MVP）
### 3.1 MoonBit 核心引擎（验收重点）
1. **Markdown 与双链解析 (`parser`)**
   - 支持标题（H1-H6）、粗体、斜体、行内代码、代码块、无序/有序列表、引用、普通链接的 HTML 渲染。
   - 提取 Obsidian 风格双向链接：`[[目标笔记]]`、`[[目标笔记|显示别名]]`，并在渲染 HTML 中将其转为可点击的链接元素。
   - 提取 `#标签`（如 `#moonbit`、`#工作/计划`）。
2. **局部图谱引擎 (`graph`)**
   - 维护笔记集合（ID、标题、正文），实时更新链接关系。
   - 查询指定笔记的**出链（Outgoing）**、**反链（Backlinks）**与**未创建节点（Unresolved Links）**。
   - 根据当前激活笔记和深度 `depth`（1 或 2），提取**局部图谱子图**（节点列表 + 边列表 + 每个节点距离中心节点的层级 `hop`）。
3. **2D 图谱布局 (`layout`)**
   - 输入局部图谱子图与画布宽高，输出每个节点的 `(x, y)` 坐标。
   - 规则：当前激活笔记位于画布中心，1 跳节点分布在内圈，2 跳节点分布在外圈，避免节点重叠。
4. **JS 桥接层 (`bridge`)**
   - 暴露简洁的 JSON 接口供前端调用（渲染 Markdown、传入全部笔记 JSON 返回当前笔记的局部图谱与坐标 JSON）。

### 3.2 极简网页界面 (`web/`)
- **三栏布局**：
  - 左栏：笔记列表 + 新建/删除笔记 + 内置 5~6 篇互相关联的示例笔记（打开即有图谱效果）。
  - 中栏：MarkText 风格清爽编辑区 + 实时预览区（点击预览中的 `[[双链]]` 可直接跳转到对应笔记）。
  - 右栏：Obsidian 风格 SVG/Canvas 局部图谱画布，支持切换深度（1 跳 / 2 跳）、悬停高亮、点击节点切换当前笔记。

## 4. 质量与验收标准
- MoonBit 代码占比为主，核心算法全部在 MoonBit 中完成。
- 单元测试（`moon test`）不少于 50 个，覆盖解析器、双链提取、反链/局部图谱、布局坐标边界情况。
- `moon check`、`moon test`、`moon build --target js` 全部零错误通过。
- 保留清晰、分阶段的 Git commit 记录。
