#!/usr/bin/env node
// Local CommonMark 0.31.2 conformance harness.
//
// Downloads the official spec examples on first run, builds the MoonBit JS
// bridge, renders every example through `render_commonmark`, and reports the
// exact-match pass rate overall and per spec section.
//
// Usage:
//   node scripts/check-commonmark-spec.mjs
//   node scripts/check-commonmark-spec.mjs --strict
//   node scripts/check-commonmark-spec.mjs --show-failures=5

import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const SPEC_VERSION = "0.31.2";
const EXPECTED_EXAMPLE_COUNT = 652;
const SPEC_URL = `https://spec.commonmark.org/${SPEC_VERSION}/spec.json`;
const SCRIPT_DIR = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = resolve(SCRIPT_DIR, "..");
const SPEC_PATH = join(REPO_ROOT, ".spec-cache", `spec-${SPEC_VERSION}.json`);
const BRIDGE_PATH = join(
  REPO_ROOT,
  "_build",
  "js",
  "release",
  "build",
  "src",
  "bridge",
  "bridge.js",
);

function parseArgs(argv) {
  const options = { strict: false, showFailures: 0 };
  for (const arg of argv) {
    if (arg === "--strict") {
      options.strict = true;
    } else if (arg.startsWith("--show-failures=")) {
      const value = Number.parseInt(arg.slice("--show-failures=".length), 10);
      options.showFailures = Number.isFinite(value) && value > 0 ? value : 0;
    } else {
      throw new Error(`unknown argument: ${arg}`);
    }
  }
  return options;
}

async function loadSpec() {
  if (!existsSync(SPEC_PATH)) {
    console.log(`Spec cache missing, downloading ${SPEC_URL}`);
    const response = await fetch(SPEC_URL);
    if (!response.ok) {
      throw new Error(
        `failed to download spec: HTTP ${response.status} ${response.statusText}`,
      );
    }
    const body = await response.text();
    await mkdir(dirname(SPEC_PATH), { recursive: true });
    await writeFile(SPEC_PATH, body, "utf8");
    console.log(`Saved spec to ${SPEC_PATH}`);
  }

  const raw = await readFile(SPEC_PATH, "utf8");
  let examples;
  try {
    examples = JSON.parse(raw);
  } catch (error) {
    throw new Error(`invalid JSON in ${SPEC_PATH}: ${error.message}`);
  }
  if (!Array.isArray(examples)) {
    throw new Error(`${SPEC_PATH} must contain a JSON array`);
  }
  if (examples.length !== EXPECTED_EXAMPLE_COUNT) {
    throw new Error(
      `expected ${EXPECTED_EXAMPLE_COUNT} examples, found ${examples.length} in ${SPEC_PATH}`,
    );
  }
  return examples;
}

function buildBridge() {
  const moonCommand = process.platform === "win32" ? "moon.exe" : "moon";
  console.log("Building MoonBit JS bridge (moon build --target js --release)...");
  const result = spawnSync(
    moonCommand,
    ["build", "--target", "js", "--release"],
    { cwd: REPO_ROOT, stdio: "inherit" },
  );
  if (result.error) {
    throw new Error(`failed to run moon: ${result.error.message}`);
  }
  if (result.status !== 0) {
    throw new Error(`moon build failed with exit code ${result.status}`);
  }
  if (!existsSync(BRIDGE_PATH)) {
    throw new Error(`bridge artifact not found: ${BRIDGE_PATH}`);
  }
}

async function loadRenderer() {
  const bridgeUrl = pathToFileURL(BRIDGE_PATH);
  bridgeUrl.searchParams.set("cache", Date.now().toString());
  const bridge = await import(bridgeUrl.href);
  if (typeof bridge.render_commonmark !== "function") {
    throw new Error(
      "bridge.js does not export render_commonmark; check src/bridge/bridge.mbt",
    );
  }
  return bridge.render_commonmark;
}

function renderSafely(render, markdown) {
  try {
    return { ok: true, html: render(markdown) };
  } catch (error) {
    return { ok: false, html: `[render error] ${error.message}` };
  }
}

function runExamples(examples, render) {
  const sections = new Map();
  const failures = [];
  let passed = 0;

  for (const example of examples) {
    const result = renderSafely(render, example.markdown);
    const success = result.ok && result.html === example.html;

    if (!sections.has(example.section)) {
      sections.set(example.section, { passed: 0, total: 0 });
    }
    const stats = sections.get(example.section);
    stats.total += 1;
    if (success) {
      stats.passed += 1;
      passed += 1;
    } else {
      failures.push({
        example: example.example,
        section: example.section,
        markdown: example.markdown,
        expected: example.html,
        actual: result.html,
      });
    }
  }

  return { passed, failures, sections };
}

function formatRate(passed, total) {
  if (total === 0) {
    return "0.00%";
  }
  return `${((passed / total) * 100).toFixed(2)}%`;
}

function padRight(value, width) {
  return String(value).padEnd(width);
}

function padLeft(value, width) {
  return String(value).padStart(width);
}

function printReport(examples, result) {
  const { passed, sections } = result;
  const total = examples.length;
  const sectionWidth = Math.max(
    "Section".length,
    ...[...sections.keys()].map((name) => name.length),
  );

  console.log("");
  console.log(`CommonMark ${SPEC_VERSION} conformance baseline`);
  console.log(`Total: ${passed} / ${total} (${formatRate(passed, total)})`);
  console.log("");
  console.log(
    `${padRight("Section", sectionWidth)}  ${padLeft("Passed", 6)}  ${padLeft("Total", 5)}  ${padLeft("Rate", 7)}`,
  );
  console.log(
    `${"-".repeat(sectionWidth)}  ${"-".repeat(6)}  ${"-".repeat(5)}  ${"-".repeat(7)}`,
  );

  for (const [section, stats] of sections) {
    console.log(
      `${padRight(section, sectionWidth)}  ${padLeft(stats.passed, 6)}  ${padLeft(stats.total, 5)}  ${padLeft(formatRate(stats.passed, stats.total), 7)}`,
    );
  }
}

function printFailures(failures, limit) {
  if (limit <= 0 || failures.length === 0) {
    return;
  }
  console.log("");
  console.log(`First ${Math.min(limit, failures.length)} failure(s):`);
  for (const failure of failures.slice(0, limit)) {
    console.log("");
    console.log(`--- example ${failure.example} (${failure.section}) ---`);
    console.log(`markdown: ${JSON.stringify(failure.markdown)}`);
    console.log(`expected: ${JSON.stringify(failure.expected)}`);
    console.log(`actual:   ${JSON.stringify(failure.actual)}`);
  }
}

async function main() {
  const options = parseArgs(process.argv.slice(2));
  const examples = await loadSpec();
  buildBridge();
  const render = await loadRenderer();
  const result = runExamples(examples, render);
  printReport(examples, result);
  printFailures(result.failures, options.showFailures);

  if (options.strict && result.passed !== examples.length) {
    process.exitCode = 1;
  }
}

main().catch((error) => {
  console.error(`check-commonmark-spec failed: ${error.message}`);
  process.exitCode = 1;
});
