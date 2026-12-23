[中文首页](../README.md) · [English](../README.en.md)

# 可复现验证与性能基准 · Verification and benchmarks

**v1.1.0 release snapshot** · Run the commands below from the repository root with MoonBit and Node.js 18+. The first spec run downloads the official cases. Each JS workload uses 10 warmups and 40 timed runs. Times are in milliseconds and throughput uses UTF-8 input bytes. Both workspace cases process 50 notes. Wasm-GC passes the suite and a basic module call. Its string ABI requires a host adapter for arbitrary JS text, so only JS timings are reported.

## 终审记录 · Release checks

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

## JS 性能 · JS release benchmarks

本次环境为 Windows x64（10.0.26200），Intel Core i7-13620H，Node.js v24.18.0，moon 0.1.20261207。下表取自一次 `node scripts/bench.mjs` 文本输出。`--json` 独立运行，仅用于核验结构。不同机器和系统负载会影响耗时。

每组使用内存生成的固定输入，预热 10 次，计时 40 次。p50 为中位数，p95 为第 95 百分位耗时。吞吐量用 UTF-8 输入大小除以平均耗时计算，1 KB = 1024 字节。

| 负载 | 输入 KB | 平均 ms | p50 ms | p95 ms | KB/s |
| --- | ---: | ---: | ---: | ---: | ---: |
| CommonMark 长文档 | 29.99 | 4.047 | 4.072 | 4.643 | 7410.2 |
| Rich Markdown 富语法文档 | 18.76 | 3.844 | 3.743 | 4.767 | 4881.7 |
| Workspace local · 局部 2 跳 | 14.62 | 2.131 | 2.086 | 2.525 | 6862.5 |
| Workspace global · 整库星图 | 14.62 | 2.944 | 2.859 | 3.910 | 4967.6 |

前两组分别调用 `render_commonmark` 和 `render_markdown_json`。工作区两组使用相同的 50 篇互链笔记、5 个文件夹和 960 × 720 画布，计入解析、索引、布局及响应 JSON 序列化。计时不含构建、输入生成或浏览器绘制。

## 桥接产物体积 · Release bridge sizes

| 后端 | 文件 | 原始 KB | gzip KB（级别 9） |
| --- | --- | ---: | ---: |
| JS | `bridge.js` | 838.35 | 122.91 |
| Wasm-GC | `bridge.wasm` | 336.74 | 130.46 |

本次 Wasm-GC 原始文件较小，gzip 后 JS 文件较小。这里只比较桥接模块，不含页面、样式或其他资源。

**Wasm-GC 字符串边界**　Node 成功实例化模块，并把 `bridge_status` 返回的 Wasm 字符串直接交给 `render_commonmark`。这种调用只传递模块内部的字符串引用。要从 JS 传入任意文本并读取结果，还需要适配双方的字符串传递约定（ABI）。本次只报告 Wasm-GC 的测试、基本调用验证与体积，未测量其解析吞吐量。
