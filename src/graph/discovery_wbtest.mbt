///|
test "related_notes recommends unlinked notes ranked by shared neighbors, tags and folder" {
  let store = NoteStore::from_notes([
    Note::with_folder(
      "a", "指南", "连接 [[桥接]] #moonbit #图谱", "文档",
    ),
    Note::with_folder("bridge", "桥接", "连接 [[甲]] [[乙]]", "核心"),
    Note::with_folder(
      "n1", "甲", "回到 [[桥接]] #moonbit #图谱", "文档",
    ),
    Note::with_folder("n2", "乙", "回到 [[桥接]] #其他", "其他"),
    Note::with_folder("n3", "丙", "同目录笔记", "文档"),
    Note::with_folder("n4", "丁", "完全无关", "杂项"),
  ])
  let recs = store.related_notes("a", limit=5)
  // bridge is already directly linked so it must NOT appear; n4 has score 0
  assert_eq(recs.length(), 3)
  // n1: 1 shared neighbor (30) + 2 shared tags (40) + same folder (10) = 80
  assert_eq(recs[0].id, "n1")
  assert_eq(recs[0].score, 80)
  assert_eq(recs[0].shared_neighbors, ["桥接"])
  assert_eq(recs[0].shared_tags, ["moonbit", "图谱"])
  assert_true(recs[0].same_folder)
  // n2: 1 shared neighbor (30) = 30
  assert_eq(recs[1].id, "n2")
  assert_eq(recs[1].score, 30)
  assert_false(recs[1].same_folder)
  // n3: same folder only (10) = 10
  assert_eq(recs[2].id, "n3")
  assert_eq(recs[2].score, 10)
  assert_true(recs[2].same_folder)
}

///|
test "shortest_path finds deterministic BFS path, zero-hop self and disconnected pair" {
  let store = NoteStore::from_notes([
    Note::with_folder("a", "起点", "[[中间]]", "组1"),
    Note::with_folder("b", "中间", "[[终点]]", "组1"),
    Note::with_folder("c", "终点", "到达", "组2"),
    Note::with_folder("iso", "孤岛", "无连线", "组3"),
  ])
  let found = store.shortest_path("a", "c")
  assert_true(found.found)
  assert_eq(found.hops, 2)
  assert_eq(found.nodes.length(), 3)
  assert_eq(found.nodes[0].id, "a")
  assert_eq(found.nodes[1].id, "b")
  assert_eq(found.nodes[2].id, "c")

  // Reverse direction works via undirected knowledge hops
  let rev = store.shortest_path("c", "a")
  assert_true(rev.found)
  assert_eq(rev.hops, 2)
  assert_eq(rev.nodes[0].id, "c")
  assert_eq(rev.nodes[2].id, "a")

  // Self path is 0 hops
  let self_path = store.shortest_path("a", "a")
  assert_true(self_path.found)
  assert_eq(self_path.hops, 0)
  assert_eq(self_path.nodes.length(), 1)

  // Disconnected and unknown ids return found=false
  let missing = store.shortest_path("a", "iso")
  assert_false(missing.found)
  assert_eq(missing.hops, 0)
  assert_eq(missing.nodes.length(), 0)

  let unknown = store.shortest_path("a", "does-not-exist")
  assert_false(unknown.found)
}
