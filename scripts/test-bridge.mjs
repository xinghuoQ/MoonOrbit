#!/usr/bin/env node
// End-to-end integration test for the compiled MoonBit JS bridge and Web modules.
// Usage: node scripts/test-bridge.mjs

import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readdirSync, readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const root = new URL('../', import.meta.url);
const rootPath = fileURLToPath(root);
const moonCmd = process.platform === 'win32' ? 'moon.exe' : 'moon';

function run(command, args) {
  const result = spawnSync(command, args, { cwd: rootPath, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) {
    throw new Error(`Command failed (${result.status}): ${command} ${args.join(' ')}`);
  }
}

console.log('1. Building MoonBit JS bridge (release)...');
run(moonCmd, ['build', '--target', 'js', '--release', '--deny-warn']);

const bridgeBytes = readFileSync(
  new URL('_build/js/release/build/src/bridge/bridge.js', root),
);
const api = await import(
  'data:text/javascript;base64,' + bridgeBytes.toString('base64')
);

const expectedExports = [
  'bridge_status',
  'get_sample_notes_json',
  'render_commonmark',
  'render_markdown_json',
  'compute_workspace_json',
  'query_notes_json',
  'export_vault_json',
  'import_vault_json',
  'suggest_links_json',
  'vault_insights_json',
  'related_notes_json',
  'shortest_path_json',
  'rename_note_links_json',
];
for (const name of expectedExports) {
  assert.equal(typeof api[name], 'function', `Missing bridge export: ${name}`);
}

console.log('2. Testing core parser & sample vault APIs...');
assert.equal(api.bridge_status(), 'parser: ready | graph: ready | layout: ready');
assert.equal(api.render_commonmark('**MoonOrbit**'), '<p><strong>MoonOrbit</strong></p>\n');

const sampleNotes = JSON.parse(api.get_sample_notes_json());
assert.equal(sampleNotes.length, 6);

const rendered = JSON.parse(
  api.render_markdown_json(
    '---\naliases: [Orbit]\ntags: [moonbit]\n---\n# Title\n\n[[双链笔记]] #tag',
  ),
);
assert.equal(rendered.headings.length, 1);
assert.equal(rendered.links.length, 1);
assert.ok(rendered.tags.includes('moonbit') && rendered.tags.includes('tag'));

console.log('3. Testing workspace (local + global) & query APIs...');
const localWs = JSON.parse(
  api.compute_workspace_json(
    JSON.stringify({
      notes: sampleNotes,
      active_id: 'guide',
      depth: 2,
      width: 640,
      height: 480,
    }),
  ),
);
assert.equal(localWs.ok, true);
assert.equal(localWs.layout.mode, 'local');
assert.equal(localWs.layout.nodes.length, 7);

const globalWs = JSON.parse(
  api.compute_workspace_json(
    JSON.stringify({
      notes: sampleNotes,
      active_id: 'guide',
      graph_mode: 'global',
      include_unresolved: false,
      include_orphans: true,
      pinned_nodes: [{ id: 'guide', x: 180, y: 160 }],
      width: 640,
      height: 480,
    }),
  ),
);
assert.equal(globalWs.ok, true);
assert.equal(globalWs.layout.mode, 'global');
assert.equal(globalWs.layout.nodes.length, 6);
const pinnedGuide = globalWs.layout.nodes.find((n) => n.id === 'guide');
assert.equal(pinnedGuide.pinned, true);

const searchResp = JSON.parse(
  api.query_notes_json(
    JSON.stringify({ notes: sampleNotes, query: '图谱', tag: '#图谱' }),
  ),
);
assert.equal(searchResp.ok, true);
assert.ok(searchResp.results.length >= 1);
assert.equal(searchResp.results[0].id, 'local-graph');

console.log('4. Testing wikilink suggestions, insights, and vault backup round-trip...');
const suggestResp = JSON.parse(
  api.suggest_links_json(
    JSON.stringify({ notes: sampleNotes, query: '月轨', exclude_id: 'wikilinks' }),
  ),
);
assert.equal(suggestResp.ok, true);
assert.equal(suggestResp.suggestions[0].id, 'guide');
assert.equal(suggestResp.suggestions[0].insert_text, '月轨入门');

const insightsResp = JSON.parse(
  api.vault_insights_json(JSON.stringify({ notes: sampleNotes, top_limit: 3 })),
);
assert.equal(insightsResp.ok, true);
assert.equal(insightsResp.insights.note_count, 6);
assert.equal(insightsResp.insights.unresolved_count, 1);
assert.equal(insightsResp.insights.top_hubs.length, 3);

const exported = JSON.parse(
  api.export_vault_json(
    JSON.stringify({
      notes: sampleNotes,
      folders: ['01-快速开始', '04-草稿箱'],
      active_id: 'guide',
    }),
  ),
);
assert.equal(exported.ok, true);
assert.equal(exported.backup.format, 'moonorbit-vault');
assert.equal(exported.backup.version, 1);
assert.equal(exported.backup.folders.length, 4);

const imported = JSON.parse(api.import_vault_json(JSON.stringify(exported.backup)));
assert.equal(imported.ok, true);
assert.equal(imported.notes.length, 6);
assert.equal(imported.folders.length, 4);
assert.equal(imported.active_id, 'guide');
assert.equal(imported.summary.renamed_ids, 0);

const badImport = JSON.parse(api.import_vault_json('{"format":"unknown","notes":[]}'));
assert.equal(badImport.ok, false);

console.log('5. Testing related notes, shortest path, and safe rename refactoring...');
const relatedResp = JSON.parse(
  api.related_notes_json(
    JSON.stringify({ notes: sampleNotes, active_id: 'guide', limit: 4 }),
  ),
);
assert.equal(relatedResp.ok, true);
assert.equal(relatedResp.related[0].id, 'tags');

const pathResp = JSON.parse(
  api.shortest_path_json(
    JSON.stringify({ notes: sampleNotes, from_id: 'guide', to_id: 'tags' }),
  ),
);
assert.equal(pathResp.ok, true);
assert.equal(pathResp.path.found, true);
assert.equal(pathResp.path.hops, 2);

const renameResp = JSON.parse(
  api.rename_note_links_json(
    JSON.stringify({
      notes: [
        { id: 'a', title: 'A', content: 'See [[Old]] and `[[Old]]`\n```\n[[Old]]\n```\n[[Old|Alias]]', folder: '' },
      ],
      old_title: 'Old',
      new_title: 'New',
    }),
  ),
);
assert.equal(renameResp.ok, true);
assert.equal(renameResp.updated_count, 1);
assert.equal(renameResp.total_replacements, 2);
assert.ok(renameResp.notes[0].content.includes('See [[New]]'));
assert.ok(renameResp.notes[0].content.includes('`[[Old]]`'));
assert.ok(renameResp.notes[0].content.includes('[[New|Alias]]'));

console.log('6. Syntax-checking frontend ES modules...');
const webDir = new URL('web/', root);
const jsFiles = readdirSync(webDir).filter(
  (file) => file.endsWith('.js') && file !== 'bridge.js',
);
assert.ok(jsFiles.length > 0, 'Expected web JS modules');
for (const file of jsFiles) {
  run(process.execPath, ['--check', fileURLToPath(new URL(file, webDir))]);
}

console.log(`All bridge & web module checks passed (${expectedExports.length} exports, ${jsFiles.length} web modules).`);
