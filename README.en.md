<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./assets/brand/banner-moonlit.svg">
    <img src="./assets/brand/banner-paper.svg" width="100%" alt="MoonOrbit · 月轨">
  </picture>
</h1>

<p align="center"><strong>A local-first Markdown editor and knowledge graph built with MoonBit</strong></p>

<p align="center">
  <a href="./README.md">简体中文</a> · <b>English</b> &nbsp; / &nbsp;
  <a href="#quick-start">Quick start</a> ·
  <a href="./assets/demo/tour.gif">12s demo</a> ·
  <a href="./docs/architecture.md">Architecture</a> ·
  <a href="./docs/bridge.md">Bridge API</a> ·
  <a href="./docs/benchmarks.md">Benchmarks</a>
</p>

<p align="center">
  <code>v1.1.0</code> &nbsp; <code>CommonMark 0.31.2 · 652 / 652 (100%)</code> &nbsp; <code>317 tests · JS &amp; Wasm-GC</code> &nbsp; <code>Zero npm dependencies</code><br>
  <a href="./LICENSE">MIT</a> · <a href="./THIRD_PARTY_LICENSES.md">BSD-3-Clause</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./assets/demo/moonlit.png">
  <img src="./assets/demo/paper.png" width="100%" alt="MoonOrbit with the note tree, split preview and local graph">
</picture>

<details>
<summary>Watch the tour · Switch themes, explore the vault and open a search result</summary>

![Search for 图谱 and open the local graph note](./assets/demo/tour.gif)

[Vault graph](./assets/demo/vault.png) · [Highlighted search](./assets/demo/search.png)

</details>

## Why MoonOrbit?

Write `[[Lunar calendar]]` and a new connection appears in the graph. Even if the note doesn't exist yet, you can see it as a ghost node and create it when you're ready to write.

| Goal | Try this |
| --- | --- |
| Navigate a long draft | Jump to a heading in the outline. Scroll either pane to keep the source and preview together. The status bar shows word count, headings, reading time and engine latency. |
| Give a note another name | Add `aliases: [Moon guide]` to its frontmatter and link to it with `[[Moon guide]]`. Frontmatter tags merge with inline tags. |
| Find a passage | Press `Ctrl/Cmd + K` for highlighted excerpts. Use the arrow keys and Enter to open a result, or narrow a sidebar search by tag. |
| Trace a connection | Explore one or two hops, then switch to the whole vault. Hide isolated or missing nodes. Drag to pin a node and Shift-click to release it. |

The editor supports GFM tables, task lists, strikethrough, footnotes and five types of collapsible callouts. `parse_markdown` enables editor extensions. `render_commonmark` keeps them off and leaves heading IDs untouched.

## Quick start

Install the [MoonBit toolchain](https://www.moonbitlang.com/). The local server example uses Python 3.

```bash
git clone https://github.com/xinghuoQ/MoonOrbit.git
cd MoonOrbit
```

Run the **Web app** command for your platform to generate `web/bridge.js`. The browser uses the JS build. The Wasm-GC build is optional.

| Platform | Web app | Wasm-GC only |
| --- | --- | --- |
| Linux / macOS | `./scripts/build-web.sh` | `./scripts/build-wasm.sh` |
| Windows PowerShell | `.\scripts\build-web.ps1` | `.\scripts\build-wasm.ps1` |

```bash
python -m http.server 8080 --directory web
```

Open <http://localhost:8080/>. The interface and six sample notes are in Chinese. Press `Ctrl/Cmd + K`, paste `图谱` and press Enter to open the top result. Select **整库** for the vault graph and toggle **幽灵节点** to hide missing notes. Select **月夜** for dark mode.

> **Back up your notes.** Notes and preferences live in browser storage for the current site. Export important notes individually as `.md` files with `Ctrl/Cmd + S` before changing devices, switching site addresses or clearing browser data.

## Engine and verification

MoonBit parses Markdown, indexes links, splits search highlights and computes graph coordinates. The UI uses native DOM and SVG. In the v1.1.0 release run with 50 linked notes, the JS workspace averaged **2.131 ms** for a two-hop graph and **2.944 ms** for the full vault. These machine-specific timings exclude browser rendering.

[Release measurements](./docs/benchmarks.md) · [Source map](./docs/architecture.md) · [Bridge API examples](./docs/bridge.md) · Technical references include English summaries and detailed Chinese notes.

<details>
<summary>Reproduce the checks with Node.js 18+</summary>

```bash
moon info
moon check --deny-warn
moon test
moon test --target wasm-gc
node scripts/check-commonmark-spec.mjs --strict
node scripts/bench.mjs
```

The first spec run downloads the official cases. Use `node scripts/bench.mjs --json` for machine-readable results.

</details>

## Roadmap

### Shipped in v1.1.0

- [x] Frontmatter, merged tags and note aliases
- [x] Footnotes with backlinks and five collapsible callout types
- [x] Ranked full-text search, highlighted excerpts, document outline and reading stats
- [x] Vault-wide graph, filters and per-mode pinning
- [x] JS and Wasm-GC tests, benchmarks and live engine timing
- [x] Paper and moonlit themes, synchronized scrolling and a new demo vault

## Contributing

Include a small example when reporting a bug. Keep changes focused and add tests for new behavior. Run the strict CommonMark check for parser changes. Keep generated bridges, build directories, caches and logs out of commits.

## Credits and licensing

MoonOrbit's parser, search, graph and layout code were written independently in MoonBit. CommonMark and GFM define the reference behavior. MarkText inspired the live preview and Obsidian inspired the linked-note workflow.

MoonOrbit’s original code is licensed under the [MIT License](./LICENSE). The WHATWG entity table data in [src/parser/entities.mbt](./src/parser/entities.mbt) is covered by **BSD 3-Clause License**. Its notice requirements still apply. The file header and [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md) both include the full copyright notice, conditions and disclaimer.

The table comes from [WHATWG entities.json](https://html.spec.whatwg.org/entities.json). See the [upstream license](https://github.com/whatwg/html/blob/main/LICENSE) for redistribution terms.
