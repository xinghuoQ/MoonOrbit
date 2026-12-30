[中文首页](../README.md) · [English](../README.en.md)

# 可复现验证与性能基准 · Verification and benchmarks

**`xinghuoQ/moon_orbit@0.2.0` (`moonc v1.0.0-rc3`) release snapshot** · Run the commands below from the repository root with MoonBit (`moonc >= 1.0.0-rc3`) and Node.js 18+. Native `moon bench` benchmarks compare JS and Wasm-GC directly inside MoonBit with zero JS string-ABI overhead. The `scripts/bench.mjs` suite additionally measures the JS JSON bridge across 10 warmups and 40 timed runs.

## 终审记录 · Release checks

在仓库根目录依次执行下列命令。默认目标由 `moon.mod` 的 `preferred_target = "js"` 指定。

| 命令 | 本次结果 |
| --- | --- |
| `moon info` | 通过，公开接口已是最新 |
| `moon fmt --check` | 通过，代码格式与清单规范一致 |
| `moon check --deny-warn` | 通过，0 警告 |
| `moon test` | JS 340 / 340，失败 0（含根包黑盒测试） |
| `moon test --target wasm-gc` | Wasm-GC 340 / 340，失败 0 |
| `moon bench` & `--target wasm-gc` | 双端 6 / 6 原生基准全通过，Wasm-GC 快 1.04×–3.08× |
| `moon run cmd/main` & `--target wasm-gc` | 双后端输出一致，覆盖解析、洞察、补全、检索、布局、推荐、路径与重命名 |
| `moon package --list` | 通过，生成干净的 `xinghuoQ-moon_orbit-0.2.0.zip`（排除演示大图与缓存） |
| `node scripts/check-commonmark-spec.mjs --strict` | `Total: 652 / 652 (100.00%)`，退出码 0 |
| `node scripts/test-bridge.mjs` | 13 个桥接导出函数与 8 个前端模块校验全部通过 |
| `node scripts/bench.mjs` | 两个后端构建成功，四组 JS 负载通过结果校验 |
| `git ls-files -ci --exclude-standard` | 0 条输出，无构建产物或缓存误跟踪 |

规范脚本首次下载 [CommonMark 0.31.2 官方用例](https://spec.commonmark.org/0.31.2/spec.json)，缓存至 `.spec-cache/spec-0.31.2.json`。脚本加载 JS release 桥接模块，逐条比较 `render_commonmark` 的输出和期望 HTML。严格模式遇到任何不一致都会返回非零退出码。

`.\scripts\build-wasm.ps1` 在本次 Windows 环境通过 PowerShell 执行，在 `_build/wasm-gc/release/` 下报告 `main.wasm` 341.21 KB 和 `bridge.wasm` 364.38 KB。

## 原生 `moon bench` 对比 · Native JS vs Wasm-GC benchmarks

在 Windows x64（Intel Core i7-13620H，moon 0.1.20261218 / `moonc v1.0.0-rc3+59b6157b9`）下分别执行 `moon bench` 与 `moon bench --target wasm-gc`，由 MoonBit 原生 `@bench.T` 直接计时（无 JS 字符串桥接开销）：

| 基准项（[moon_orbit_bench_test.mbt](../moon_orbit_bench_test.mbt)） | JS 平均耗时 | Wasm-GC 平均耗时 | Wasm-GC 加速比 |
| --- | ---: | ---: | ---: |
| `render_commonmark`（40 节标准文档） | 767.74 µs | **389.62 µs** | **1.97×** |
| `parse_markdown`（25 节富扩展文档） | 768.87 µs | **736.62 µs** | **1.04×** |
| `store_from_notes` + `vault_insights`（30 篇互链笔记） | 1.13 ms | **513.99 µs** | **2.20×** |
| `search_vault` + `suggest_links`（30 篇笔记检索与别名补全） | 135.64 µs | **43.97 µs** | **3.08×** |
| `local_scene`（2 跳）+ `global_scene`（30 篇笔记布局） | 1.39 ms | **657.92 µs** | **2.11×** |
| `related_notes` + `shortest_path` + `rewrite_wikilinks`（30 篇笔记） | 54.50 µs | **21.79 µs** | **2.50×** |

## JS 桥接性能 · JS release bridge benchmarks

本次环境为 Windows x64（10.0.26200），Intel Core i7-13620H，Node.js v24.18.0，moon 0.1.20261218（moonc v1.0.0-rc3+59b6157b9）。下表取自一次 `node scripts/bench.mjs` 文本输出。不同机器和系统负载会影响耗时。

每组使用内存生成的固定输入，预热 10 次，计时 40 次。p50 为中位数，p95 为第 95 百分位耗时。吞吐量用 UTF-8 输入大小除以平均耗时计算，1 KB = 1024 字节。

| 负载 | 输入 KB | 平均 ms | p50 ms | p95 ms | KB/s |
| --- | ---: | ---: | ---: | ---: | ---: |
| CommonMark 长文档 | 29.99 | 4.673 | 4.570 | 5.680 | 6417.0 |
| Rich Markdown 富语法文档 | 18.76 | 4.326 | 4.285 | 5.602 | 4337.8 |
| Workspace local · 局部 2 跳 | 14.62 | 2.175 | 2.102 | 2.974 | 6721.9 |
| Workspace global · 整库星图 | 14.62 | 2.722 | 2.710 | 3.301 | 5372.1 |

前两组分别调用 `render_commonmark` 和 `render_markdown_json`。工作区两组使用相同的 50 篇互链笔记、5 个文件夹和 960 × 720 画布，计入解析、索引、布局及响应 JSON 序列化。计时不含构建、输入生成或浏览器绘制。

## 桥接产物体积 · Release bridge sizes

| 后端 | 文件 | 原始 KB | gzip KB（级别 9） |
| --- | --- | ---: | ---: |
| JS | `bridge.js` | 930.58 | 130.71 |
| Wasm-GC | `bridge.wasm` | 364.38 | 139.83 |

本次 Wasm-GC 原始文件较小，gzip 后 JS 文件较小。这里只比较桥接模块，不含页面、样式或其他资源。

**Wasm-GC 字符串边界**　Node 成功实例化模块，并把 `bridge_status` 返回的 Wasm 字符串直接交给 `render_commonmark`。这种调用只传递模块内部的字符串引用。要从 JS 传入任意文本并读取结果，还需要适配双方的字符串传递约定（ABI）。本次只报告 Wasm-GC 的测试、CLI 运行、基本调用验证与体积，未测量其解析吞吐量。
