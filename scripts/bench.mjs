#!/usr/bin/env node
// Usage: node scripts/bench.mjs [--json]. Only the release JS bridge is timed.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { performance } from 'node:perf_hooks';
import { fileURLToPath } from 'node:url';
import { gzipSync } from 'node:zlib';

const root = new URL('../', import.meta.url);
const json = process.argv.includes('--json');
const warmup = 10;
const iterations = 40;
const kb = 1024;

function moon(...args) {
  // Never mix build progress into the machine-readable stdout stream.
  const stream = json ? 'ignore' : 2;
  const result = spawnSync(process.platform === 'win32' ? 'moon.exe' : 'moon', args, {
    cwd: fileURLToPath(root),
    stdio: ['ignore', stream, stream],
  });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error('Failed: moon ' + args.join(' '));
}

function build(target, extension) {
  moon('build', '--target', target, '--release', '--deny-warn');
  const path = `_build/${target}/release/build/src/bridge/bridge.${extension}`;
  const bytes = readFileSync(new URL(path, root));
  assert(bytes.length > 0, 'Empty bridge: ' + path);
  const gzip = gzipSync(bytes, { level: 9 });
  return { bytes, size: { target, path, rawKB: bytes.length / kb, gzipKB: gzip.length / kb } };
}

function smokeWasm(bytes) {
  // Older Node releases may lack GC support. Keep MoonBit strings inside
  // Wasm: JS can pass opaque references back without decoding their layout.
  if (typeof WebAssembly === 'undefined' || !WebAssembly.validate(bytes)) {
    return 'Skipped: this Node runtime cannot validate the Wasm-GC module';
  }
  const module = new WebAssembly.Module(bytes);
  if (WebAssembly.Module.imports(module).length) return 'Skipped: host imports required';
  try {
    const api = new WebAssembly.Instance(module).exports;
    const status = api.bridge_status();
    assert(status != null && api.render_commonmark(status) != null);
    return 'Passed: bridge_status -> render_commonmark (opaque Wasm string)';
  } catch (error) {
    // A host may validate GC instructions but reject references at the JS boundary.
    if (error instanceof TypeError) return 'Skipped: ' + error.message;
    throw error;
  }
}

function sections(count, render) {
  return Array.from({ length: count }, (_, i) => render(i + 1)).join('\n\n');
}

const markdown = sections(180, i => `## Orbit log ${i}

A **bright *inner* ring** &amp; a [reference](https://example.org/log/${i}) &#x2605;

- Observe the sky
- Record phase ${i}

~~~moonbit
let phase = ${i}
~~~`);

const rich = `---
title: 月轨观察记录
tags: [sky, 月轨]
aliases: [Orbit]
---
` + sections(80, i => `## 第 ${i} 期 · **观察**

| Object | Phase |
| :--- | ---: |
| Moon | ${i} |

- [x] 更新 [[记录 ${i}]] #观察
- [ ] 复查 ~~旧数据~~

> [!TIP]+ 观测提示
> 参考 [[手册|指南]] 与注释 [^${i}]

[^${i}]: 第 ${i} 次 *观测*。`);

const notes = Array.from({ length: 50 }, (_, i) => ({
  id: 'n' + i,
  title: '记录 ' + i,
  folder: '星区 ' + (i % 5),
  content: `# 记录 ${i}

观察月相变化，更新 **轨道周期** 和亮度估计。#月轨 #阶段${i % 4}

- [x] 上次观测 [[记录 ${(i + 49) % 50}]]
- [ ] 下次观测 [[记录 ${(i + 1) % 50}]]

> [!NOTE] 交叉参考
> 对比 [[记录 ${(i + 7) % 50}|同周期记录]]。`,
}));

function measure(name, input, run, validate) {
  validate(run(input));
  for (let i = 0; i < warmup; i++) run(input);
  const times = [];
  let output;
  for (let i = 0; i < iterations; i++) {
    const start = performance.now();
    output = run(input);
    times.push(performance.now() - start);
  }
  validate(output);
  times.sort((a, b) => a - b);
  const avg = times.reduce((sum, t) => sum + t, 0) / times.length;
  const p50 = (times[iterations / 2 - 1] + times[iterations / 2]) / 2;
  const p95 = times[Math.ceil(iterations * 0.95) - 1];
  const inputKB = Buffer.byteLength(input, 'utf8') / kb;
  return { name, inputKB, avg, p50, p95, throughputKBps: inputKB * 1000 / avg };
}

const js = build('js', 'js');
const wasm = build('wasm-gc', 'wasm');
moon('test', '--target', 'wasm-gc');
const smoke = smokeWasm(wasm.bytes);
// A data URL loads the self-contained ES module even on Node 18 without
// requiring package.json or writing an .mjs copy of the release artifact.
const api = await import('data:text/javascript;base64,' + js.bytes.toString('base64'));
const results = [
  measure('CommonMark', markdown, api.render_commonmark, html => {
    assert(html.includes('<h2>Orbit log 180</h2>') && html.includes('<pre><code'));
  }),
  measure('Rich Markdown', rich, api.render_markdown_json, output => {
    const doc = JSON.parse(output);
    assert.equal(doc.headings.length, 80);
    for (const marker of ['frontmatter-meta', '<table>', 'task-list-item', 'footnotes', 'callout-tip', 'wiki-link']) {
      assert(doc.html.includes(marker), 'Missing ' + marker);
    }
    assert(doc.tags.includes('观察'));
  }),
];
for (const mode of ['local', 'global']) {
  const input = JSON.stringify({ notes, active_id: 'n0', graph_mode: mode, depth: 2, width: 960, height: 720 });
  results.push(measure('Workspace ' + mode, input, api.compute_workspace_json, output => {
    const data = JSON.parse(output);
    assert.equal(data.ok, true);
    assert.equal(data.layout.mode, mode);
    assert(data.layout.edges.length > 0);
    assert.equal(data.layout.nodes.length, mode === 'global' ? 50 : 13);
  }));
}

const report = {
  node: process.version, platform: process.platform, arch: process.arch,
  backend: 'js', warmup, iterations, bytesPerKB: kb, timeUnit: 'ms',
  wasmGC: { tests: 'passed', smoke },
  artifacts: [js.size, wasm.size], results,
};
if (json) {
  console.log(JSON.stringify(report, null, 2));
} else {
  console.log('Wasm-GC tests passed. Node smoke check: ' + smoke);
  console.log('Release bridges (KB = 1024 bytes, gzip level 9)');
  for (const file of report.artifacts) {
    console.log(`${file.target}: ${file.rawKB.toFixed(2)} KB raw, ${file.gzipKB.toFixed(2)} KB gzip`);
  }
  console.log(`JS release / Node ${process.version} / ${warmup} warmups + ${iterations} iterations / UTF-8 input`);
  console.table(results.map(row => ({
    workload: row.name, 'input KB': row.inputKB.toFixed(2),
    'avg ms': row.avg.toFixed(3), 'p50 ms': row.p50.toFixed(3),
    'p95 ms': row.p95.toFixed(3), 'KB/s': row.throughputKBps.toFixed(1),
  })));
}
