///|
fn build_bench_commonmark(sections : Int32) -> String {
  let sb = StringBuilder()
  for i = 1; i <= sections; i = i + 1 {
    let n = i.to_string()
    sb.write_string("## Orbit log " + n + "\n\n")
    sb.write_string(
      "A **bright *inner* ring** &amp; a [reference](https://example.org/" +
      n +
      ") &#x2605;\n\n- Observe the sky\n- Record phase " +
      n +
      "\n\n~~~moonbit\nlet phase = " +
      n +
      "\n~~~\n\n",
    )
  }
  sb.to_string()
}

///|
fn build_bench_rich(sections : Int32) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "---\ntitle: 月轨基准文档\ntags: [moonbit, benchmark]\naliases: [BenchDoc]\n---\n\n",
  )
  for i = 1; i <= sections; i = i + 1 {
    let n = i.to_string()
    sb.write_string("## 第 " + n + " 节 · **观察**\n\n")
    sb.write_string(
      "| Item | Phase |\n| :--- | ---: |\n| Moon | " + n + " |\n\n",
    )
    sb.write_string(
      "- [x] 更新 [[记录 " +
      n +
      "]] #观察\n- [ ] 清理 ~~旧数据~~\n\n> [!TIP]+ 提示\n> 参考 [[手册|指南]] [^" +
      n +
      "]\n\n[^" +
      n +
      "]: 第 " +
      n +
      " 条注释。\n\n",
    )
  }
  sb.to_string()
}

///|
fn build_bench_notes(count : Int32) -> Array[@moon_orbit.Note] {
  let notes = []
  for i = 0; i < count; i = i + 1 {
    let n = i.to_string()
    let prev = ((i + count - 1) % count).to_string()
    let next = ((i + 1) % count).to_string()
    let jump = ((i + 7) % count).to_string()
    let folder = "星区 " + (i % 5).to_string()
    let content = "---\naliases: [Alias-" +
      n +
      "]\n---\n# 记录 " +
      n +
      "\n\n观察月相与轨道周期。#月轨 #阶段" +
      (i % 4).to_string() +
      "\n\n- [[记录 " +
      prev +
      "]]\n- [[记录 " +
      next +
      "]]\n- [[记录 " +
      jump +
      "|跨周期参考]]\n"
    notes.push(@moon_orbit.note("n" + n, "记录 " + n, content, folder~))
  }
  notes
}

///|
test "bench render_commonmark (40 sections)" (b : @bench.T) {
  let doc = build_bench_commonmark(40)
  b.bench(fn() { b.keep(@moon_orbit.render_commonmark(doc)) })
}

///|
test "bench parse_markdown rich (25 sections)" (b : @bench.T) {
  let doc = build_bench_rich(25)
  b.bench(fn() { b.keep(@moon_orbit.parse_markdown(doc)) })
}

///|
test "bench vault index and insights (30 notes)" (b : @bench.T) {
  let notes = build_bench_notes(30)
  b.bench(fn() {
    let store = @moon_orbit.store_from_notes(notes)
    b.keep(@moon_orbit.vault_insights(store))
  })
}

///|
test "bench search and wikilink suggest (30 notes)" (b : @bench.T) {
  let store = @moon_orbit.store_from_notes(build_bench_notes(30))
  b.bench(fn() {
    let hits = @moon_orbit.search_vault(store, "轨道", tag="#月轨")
    let links = @moon_orbit.suggest_links(store, "Alias-1", exclude_id="n0")
    b.keep((hits.length(), links.length()))
  })
}

///|
test "bench local and global scene layout (30 notes)" (b : @bench.T) {
  let store = @moon_orbit.store_from_notes(build_bench_notes(30))
  b.bench(fn() {
    let local_s = @moon_orbit.local_scene(
      store,
      "n0",
      depth=2,
      width=960.0,
      height=720.0,
    )
    let global_s = @moon_orbit.global_scene(
      store,
      "n0",
      width=960.0,
      height=720.0,
    )
    b.keep((local_s.nodes.length(), global_s.nodes.length()))
  })
}

///|
test "bench related notes, shortest path and safe rename (30 notes)" (
  b : @bench.T,
) {
  let notes = build_bench_notes(30)
  let store = @moon_orbit.store_from_notes(notes)
  let sample = notes[0].content
  b.bench(fn() {
    let recs = @moon_orbit.related_notes(store, "n0", limit=5)
    let path = @moon_orbit.shortest_path(store, "n0", "n15")
    let renamed = @moon_orbit.rewrite_wikilinks(
      sample, "记录 1", "新记录 1",
    )
    b.keep((recs.length(), path.hops, renamed.replacements))
  })
}
