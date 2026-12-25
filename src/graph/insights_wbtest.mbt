///|
test "suggest_link_targets ranks exact title, prefix, alias and ghost targets" {
  let store = NoteStore::from_notes([
    Note::with_folder(
      "guide", "使用指南", "---\naliases: [月轨入门, QuickStart]\n---\n参见 [[双链笔记]] 与 [[路线图规划]]",
      "入门",
    ),
    Note::with_folder(
      "wiki", "双链笔记", "参考 [[使用指南]] 与 [[路线图规划]]",
      "写作",
    ),
    Note::with_folder(
      "quickstart-note", "QuickStart Notes", "Another guide", "英文",
    ),
  ])
  // Title exact beats prefix/substring
  let by_title = store.suggest_link_targets("双链笔记")
  assert_eq(by_title.length(), 1)
  assert_eq(by_title[0].id, "wiki")
  assert_eq(by_title[0].insert_text, "双链笔记")
  assert_eq(by_title[0].match_in, "title")
  assert_true(by_title[0].exists)
  assert_eq(by_title[0].matched_alias, None)
  // Alias match resolves directly to alias insert_text when unshadowed
  let by_alias = store.suggest_link_targets("月轨")
  assert_eq(by_alias.length(), 1)
  assert_eq(by_alias[0].id, "guide")
  assert_eq(by_alias[0].insert_text, "月轨入门")
  assert_eq(by_alias[0].matched_alias, Some("月轨入门"))
  assert_eq(by_alias[0].match_in, "alias")
  assert_true(by_alias[0].alias_segments.length() > 0)
  // Ghost target is suggested when query matches it
  let by_ghost = store.suggest_link_targets("路线图")
  assert_eq(by_ghost.length(), 1)
  assert_false(by_ghost[0].exists)
  assert_eq(by_ghost[0].title, "路线图规划")
  assert_eq(by_ghost[0].insert_text, "路线图规划")
  assert_eq(by_ghost[0].match_in, "ghost")
}

///|
test "suggest_link_targets handles shadowed alias, exclude_id, empty query and limit" {
  let store = NoteStore::from_notes([
    Note::with_folder(
      "a", "Alpha", "---\naliases: [Beta]\n---\n[[Beta]]", "组1",
    ),
    Note::with_folder("b", "Beta", "Body", "组1"),
    Note::with_folder("c", "Gamma", "[[Alpha]] [[Beta]]", "组2"),
  ])
  // Alias "Beta" on note a is shadowed by note b's title; insert_text uses title|alias
  let hits = store.suggest_link_targets("beta")
  assert_eq(hits.length(), 2)
  assert_eq(hits[0].id, "b")
  assert_eq(hits[0].insert_text, "Beta")
  assert_eq(hits[1].id, "a")
  assert_eq(hits[1].insert_text, "Alpha|Beta")
  assert_eq(hits[1].matched_alias, Some("Beta"))
  // Empty query returns connected notes first, excluding current note and honoring limit
  let empty = store.suggest_link_targets("", exclude_id="c", limit=1)
  assert_eq(empty.length(), 1)
  assert_true(empty[0].id != "c")
}

///|
test "vault_insights summarizes hubs, orphans, unresolved targets, words and tags" {
  let store = NoteStore::from_notes([
    Note::with_folder(
      "hub", "中心节点", "# 中心节点\n\n[[甲]] [[乙]] [[未来规划]] #核心 #图谱",
      "架构",
    ),
    Note::with_folder(
      "n1", "甲", "## 子标题\n\n回到 [[中心节点]] #图谱", "架构",
    ),
    Note::with_folder("n2", "乙", "参考 [[中心节点]]", "笔记"),
    Note::with_folder("lone", "孤立笔记", "没有任何连接 #独立", ""),
  ])
  let insights = store.vault_insights(top_limit=2)
  assert_eq(insights.note_count, 4)
  assert_eq(insights.folder_count, 2)
  assert_eq(insights.tag_count, 3)
  assert_eq(insights.link_count, 5)
  assert_eq(insights.resolved_link_count, 4)
  assert_eq(insights.unresolved_count, 1)
  assert_eq(insights.orphan_count, 1)
  assert_eq(insights.total_headings, 2)
  assert_true(insights.total_words > 0)
  assert_true(insights.total_chars > 0)
  // Top hubs capped at 2, hub comes first with degree 4 (2 in, 3 out => wait: 2 in, 3 out = 5)
  assert_eq(insights.top_hubs.length(), 2)
  assert_eq(insights.top_hubs[0].id, "hub")
  assert_eq(insights.top_hubs[0].in_degree, 2)
  assert_eq(insights.top_hubs[0].out_degree, 3)
  assert_eq(insights.top_hubs[0].degree, 5)
  // Orphans
  assert_eq(insights.orphans.length(), 1)
  assert_eq(insights.orphans[0].id, "lone")
  // Unresolved targets
  assert_eq(join_strings(insights.unresolved_targets, ","), "未来规划")
  // Top tags: 图谱 (2) leads
  assert_eq(insights.top_tags.length(), 2)
  assert_eq(insights.top_tags[0].tag, "图谱")
  assert_eq(insights.top_tags[0].count, 2)
}

///|
test "empty store returns empty suggestions and zeroed insights" {
  let store = NoteStore::new()
  assert_eq(store.suggest_link_targets("").length(), 0)
  assert_eq(store.suggest_link_targets("anything").length(), 0)
  let insights = store.vault_insights()
  assert_eq(insights.note_count, 0)
  assert_eq(insights.folder_count, 0)
  assert_eq(insights.link_count, 0)
  assert_eq(insights.orphan_count, 0)
  assert_eq(insights.top_hubs.length(), 0)
  assert_eq(insights.orphans.length(), 0)
}
