<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/brand/banner-moonlit.svg">
    <img src="https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/brand/banner-paper.svg" width="100%" alt="MoonOrbit · 月轨">
  </picture>
</h1>

<p align="center"><strong>A local-first Markdown editor and knowledge graph built with MoonBit</strong></p>

<p align="center">
  <a href="./README.md">简体中文</a> · <b>English</b> &nbsp; / &nbsp;
  <a href="https://xinghuoQ.github.io/MoonOrbit/">Live Demo</a> ·
  <a href="https://mooncakes.io/docs/xinghuoQ/moon_orbit">mooncakes.io</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#use-as-a-moonbit-library-or-cli">MoonBit Library</a> ·
  <a href="https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/tour.gif">12s demo</a> ·
  <a href="./docs/architecture.md">Architecture</a> ·
  <a href="./docs/bridge.md">Bridge API</a> ·
  <a href="./docs/benchmarks.md">Benchmarks</a> ·
  <a href="./CHANGELOG.md">Changelog</a>
</p>

<p align="center">
  <a href="https://github.com/xinghuoQ/MoonOrbit/actions/workflows/ci.yml"><img src="https://github.com/xinghuoQ/MoonOrbit/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <br>
  <code>mooncakes: xinghuoQ/moon_orbit@0.2.0</code> &nbsp; <code>moonc >= 1.0.0-rc3</code> &nbsp; <code>CommonMark 0.31.2 · 652 / 652 (100%)</code> &nbsp; <code>340 tests · 6 native benches · JS &amp; Wasm-GC</code><br>
  <code>Zero npm dependencies</code> &nbsp; <a href="./LICENSE">MIT</a> · <a href="./THIRD_PARTY_LICENSES.md">BSD-3-Clause</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/moonlit.png">
  <img src="https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/paper.png" width="100%" alt="MoonOrbit with the note tree, split preview and local graph">
</picture>

<details>
<summary>Watch the tour · Switch themes, explore the vault and open a search result</summary>

![Search for 图谱 and open the local graph note](https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/tour.gif)

[Vault graph](https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/vault.png) · [Highlighted search](https://raw.githubusercontent.com/xinghuoQ/MoonOrbit/main/assets/demo/search.png)

</details>

## Why MoonOrbit?

Write `[[Lunar calendar]]` and a new connection appears in the graph. Even if the note doesn't exist yet, you can see it as a ghost node and create it when you're ready to write.

| Goal | Try this |
| --- | --- |
| Autocomplete links while typing | Type `[[` in the editor to open MoonBit-ranked suggestions across titles, aliases and unresolved ghost nodes. Press Enter or Tab to insert. |
| Discover unlinked connections | Check **可能相关** below backlinks for notes sharing neighbors or tags, and click `+` to insert `[[Title]]` immediately. |
| Explore shortest paths | Pick any target note in the graph pane to compute the shortest BFS knowledge path and highlight it across the SVG graph. |
| Safely refactor note renames | Rename a note title to update `[[Old]]` / `[[Old\|Alias]]` references vault-wide while preserving code blocks, inline code and frontmatter. |
| Navigate a long draft | Jump to a heading in the outline. Scroll either pane to keep the source and preview together. The status bar shows word count, headings, reading time and engine latency. |
| Give a note another name | Add `aliases: [Moon guide]` to its frontmatter and link to it with `[[Moon guide]]`. Frontmatter tags merge with inline tags. |
| Find a passage | Press `Ctrl/Cmd + K` for highlighted excerpts. Use the arrow keys and Enter to open a result, or narrow a sidebar search by tag. |
| Trace a connection | Explore one or two hops, then switch to the whole vault. Hide isolated or missing nodes. Drag to pin a node and Shift-click to release it. |
| Audit and back up the vault | Open **库洞察** (Vault Insights) for hub rankings, orphans and unresolved links. Export or restore the whole vault in one versioned JSON file. |

The editor supports GFM tables, task lists, strikethrough, footnotes and five types of collapsible callouts. `parse_markdown` enables editor extensions. `render_commonmark` keeps them off and leaves heading IDs untouched.

## Quick start

### Live demo (zero setup)

Try the latest GitHub Pages build compiled directly from MoonBit in CI: **<https://xinghuoQ.github.io/MoonOrbit/>**

### Run locally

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

Open <http://localhost:8080/>. The interface and six sample notes are in Chinese. Type `[[月轨` in the editor to test alias autocomplete, open **库洞察** for vault analytics, press `Ctrl/Cmd + K` and search `图谱`, or switch to **整库** and **月夜** dark mode.

> **Back up your notes.** Notes and preferences live in browser storage for the current site. Use **导出备份 / 恢复备份** to save or restore the whole vault as validated JSON, or export individual notes as `.md` files with `Ctrl/Cmd + S`.

## Use as a MoonBit library or CLI

MoonOrbit is published on **[mooncakes.io](https://mooncakes.io/docs/xinghuoQ/moon_orbit)** (requires `moonc >= 1.0.0-rc3`). The root package `xinghuoQ/moon_orbit` exposes a single-import facade (with `pub using` type re-exports) over `parser`, `graph`, and `layout`:

```bash
# Install from mooncakes.io into your MoonBit project
moon add xinghuoQ/moon_orbit

# Or run the pure MoonBit CLI demo and native benchmarks on JS & Wasm-GC
moon run cmd/main
moon run cmd/main --target wasm-gc
moon bench
moon bench --target wasm-gc
```

Import the root package in `moon.pkg`:

```text
import {
  "xinghuoQ/moon_orbit",
}
```

```moonbit
let parsed = @moon_orbit.parse_markdown("# Note\n\nLink to [[Target]] #moonbit")
let html = @moon_orbit.render_commonmark("**CommonMark 0.31.2**")

let store = @moon_orbit.store_from_notes([
  @moon_orbit.note("a", "Note A", "See [[Note B]] #moonbit", folder="Research"),
  @moon_orbit.note("b", "Note B", "---\naliases: [Core]\n---", folder="Research"),
])
let hits = @moon_orbit.search_vault(store, "Note", tag="#moonbit")
let suggestions = @moon_orbit.suggest_links(store, "Core")
let insights = @moon_orbit.vault_insights(store, top_limit=5)
let related = @moon_orbit.related_notes(store, "a", limit=3)
let path = @moon_orbit.shortest_path(store, "a", "b")
let renamed = @moon_orbit.rewrite_wikilinks("[[Note B]] `[[Note B]]`", "Note B", "Renamed")
let scene = @moon_orbit.local_scene(store, "a", depth=2, width=800.0, height=600.0)
```

Generated public interfaces live in `pkg.generated.mbti` ([root](./pkg.generated.mbti), [parser](./src/parser/pkg.generated.mbti), [graph](./src/graph/pkg.generated.mbti), [layout](./src/layout/pkg.generated.mbti), [bridge](./src/bridge/pkg.generated.mbti)).

## Engine and verification

MoonBit parses Markdown, indexes links, ranks autocomplete suggestions, recommends related notes, computes BFS shortest paths, safely rewrites renamed wikilinks, computes vault insights and positions graph nodes. In native `moon bench` runs on `moonc v1.0.0-rc3`, **Wasm-GC runs 1.97×–3.08× faster than JS** (**43.97 µs** for search + autocomplete, **21.79 µs** for related notes + shortest path + safe rename, and **657.92 µs** for local + global layout on 30 notes).

[Release measurements](./docs/benchmarks.md) · [Source map](./docs/architecture.md) · [Bridge API examples](./docs/bridge.md) · Technical references include English summaries and detailed Chinese notes.

<details>
<summary>Reproduce the checks with Node.js 18+</summary>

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

The first spec run downloads the official cases. Use `node scripts/bench.mjs --json` for machine-readable results.

</details>

## Roadmap

### Shipped (`xinghuoQ/moon_orbit@0.2.0` / `v1.3.0`)

- [x] **Related notes discovery** (`related_notes`): scores unlinked notes by shared neighbors, shared tags and folder proximity with one-click link insertion
- [x] **Shortest knowledge path** (`shortest_path`): deterministic MoonBit BFS pathfinder with SVG graph path highlighting
- [x] **Safe wikilink rename refactoring** (`rewrite_wikilinks` / `rename_note_links_json`): updates `[[Old]]` / `[[Old|Alias]]` vault-wide while skipping frontmatter, code blocks, inline code and escapes
- [x] Root facade package `xinghuoQ/moon_orbit` (`pub using` re-exports), black-box tests and dual-target native `moon bench` suite
- [x] Published to **[mooncakes.io](https://mooncakes.io/docs/xinghuoQ/moon_orbit)** (`moon add xinghuoQ/moon_orbit`) with full `moonc >= 1.0.0-rc3` compatibility
- [x] `[[` wikilink autocomplete ranked by title, alias and unresolved ghost links
- [x] Versioned vault JSON backup export and validated restore (`export_vault_json` / `import_vault_json`)
- [x] Vault health & hub insights modal (`vault_insights_json`)
- [x] Pure MoonBit CLI showcase (`moon run cmd/main` on JS and Wasm-GC) and `moon.mod` ecosystem metadata
- [x] GitHub Actions CI, GitHub Pages deployment and end-to-end JS bridge integration checks

<details>
<summary>Shipped in v1.1.0</summary>

- [x] Frontmatter, merged tags and note aliases
- [x] Footnotes with backlinks and five collapsible callout types
- [x] Ranked full-text search, highlighted excerpts, document outline and reading stats
- [x] Vault-wide graph, filters and per-mode pinning
- [x] JS and Wasm-GC tests, benchmarks and live engine timing
- [x] Paper and moonlit themes, synchronized scrolling and a new demo vault

</details>

## Contributing

Include a small example when reporting a bug. Keep changes focused and add tests for new behavior. Run `moon fmt --check`, `moon check --deny-warn`, and the strict CommonMark check for parser changes. Keep generated bridges, build directories, caches and logs out of commits.

## Credits and licensing

MoonOrbit's parser, search, graph, insights and layout code were written independently in MoonBit. CommonMark and GFM define the reference behavior. MarkText inspired the live preview and Obsidian inspired the linked-note workflow.

MoonOrbit’s original code is licensed under the [MIT License](./LICENSE). The WHATWG entity table data in [src/parser/entities.mbt](./src/parser/entities.mbt) is covered by **BSD 3-Clause License**. Its notice requirements still apply. The file header and [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md) both include the full copyright notice, conditions and disclaimer.

The table comes from [WHATWG entities.json](https://html.spec.whatwg.org/entities.json). See the [upstream license](https://github.com/whatwg/html/blob/main/LICENSE) for redistribution terms.
