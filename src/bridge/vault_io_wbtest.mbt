///|
test "export_vault_json and import_vault_json round-trip cleanly" {
  let req =
    #|{"notes":[{"id":"n1","title":"指南","content":"# 指南\n[[未知目标]] #入门","folder":"文档"},{"id":"n2","title":"草稿","content":"孤立内容","folder":""}],"folders":["文档","空目录"],"active_id":"n1"}
  let exported = as_object(parse_json(export_vault_json(req)))
  assert_true(as_bool(field(exported, "ok")))
  assert_true(is_null(field(exported, "error")))
  let backup = as_object(field(exported, "backup"))
  assert_eq(as_string(field(backup, "format")), "moonorbit-vault")
  assert_eq(as_int(field(backup, "version")), 1)
  assert_eq(as_string(field(backup, "active_id")), "n1")
  let folders = as_array(field(backup, "folders"))
  assert_eq(folders.length(), 2)
  let stats = as_object(field(backup, "stats"))
  assert_eq(as_int(field(stats, "note_count")), 2)
  assert_eq(as_int(field(stats, "folder_count")), 2)
  assert_eq(as_int(field(stats, "unresolved_count")), 1)
  assert_eq(as_int(field(stats, "orphan_count")), 1)
  // Import the exact backup object back
  let backup_json = field(exported, "backup").stringify()
  let imported = as_object(parse_json(import_vault_json(backup_json)))
  assert_true(as_bool(field(imported, "ok")))
  assert_eq(as_string(field(imported, "active_id")), "n1")
  assert_eq(as_array(field(imported, "notes")).length(), 2)
  assert_eq(as_array(field(imported, "folders")).length(), 2)
  let summary = as_object(field(imported, "summary"))
  assert_eq(as_int(field(summary, "note_count")), 2)
  assert_eq(as_int(field(summary, "renamed_ids")), 0)
}

///|
test "import_vault_json accepts raw note array and normalizes missing or duplicate ids" {
  let raw =
    #|[{"title":"第一篇","content":"hello","folder":"  项目  "},{"id":"dup","title":"第二篇","content":"world"},{"id":"dup","title":"  ","content":"third","folder":"项目"}]
  let imported = as_object(parse_json(import_vault_json(raw)))
  assert_true(as_bool(field(imported, "ok")))
  let notes = as_array(field(imported, "notes"))
  assert_eq(notes.length(), 3)
  let n0 = as_object(notes[0])
  let n1 = as_object(notes[1])
  let n2 = as_object(notes[2])
  assert_eq(as_string(field(n0, "folder")), "项目")
  assert_eq(as_string(field(n1, "id")), "dup")
  assert_true(as_string(field(n2, "id")) != "dup")
  assert_eq(as_string(field(n2, "title")), "未命名笔记")
  assert_eq(as_string(field(imported, "active_id")), as_string(field(n0, "id")))
  let summary = as_object(field(imported, "summary"))
  assert_eq(as_int(field(summary, "renamed_ids")), 2)
}

///|
test "import_vault_json rejects unsupported format, version, empty notes and bad json" {
  let bad_json = as_object(parse_json(import_vault_json("{bad")))
  assert_false(as_bool(field(bad_json, "ok")))
  let bad_format = as_object(
    parse_json(import_vault_json("{\"format\":\"other\",\"notes\":[]}")),
  )
  assert_false(as_bool(field(bad_format, "ok")))
  let bad_version = as_object(
    parse_json(
      import_vault_json(
        "{\"format\":\"moonorbit-vault\",\"version\":99,\"notes\":[]}",
      ),
    ),
  )
  assert_false(as_bool(field(bad_version, "ok")))
  let empty = as_object(
    parse_json(
      import_vault_json(
        "{\"format\":\"moonorbit-vault\",\"version\":1,\"notes\":[]}",
      ),
    ),
  )
  assert_false(as_bool(field(empty, "ok")))
}

///|
test "suggest_links_json returns ranked wikilink candidates including aliases" {
  let req = "{\"notes\":" +
    get_sample_notes_json() +
    ",\"query\":\"月轨\",\"exclude_id\":\"wikilinks\",\"limit\":5}"
  let resp = as_object(parse_json(suggest_links_json(req)))
  assert_true(as_bool(field(resp, "ok")))
  let items = as_array(field(resp, "suggestions"))
  assert_true(items.length() >= 1)
  let first = as_object(items[0])
  assert_eq(as_string(field(first, "id")), "guide")
  assert_eq(as_string(field(first, "insert_text")), "月轨入门")
  assert_eq(as_string(field(first, "match_in")), "alias")
  assert_eq(as_string(field(first, "matched_alias")), "月轨入门")
  // Verify None omits matched_alias under MoonBit #derive(ToJson)
  let title_req = "{\"notes\":" +
    get_sample_notes_json() +
    ",\"query\":\"局部图谱\"}"
  let title_resp = as_object(parse_json(suggest_links_json(title_req)))
  let title_items = as_array(field(title_resp, "suggestions"))
  assert_true(title_items.length() >= 1)
  assert_true(as_object(title_items[0]).get("matched_alias") is None)
}

///|
test "vault_insights_json reports sample vault analytics and rejects bad input" {
  let req = "{\"notes\":" + get_sample_notes_json() + ",\"top_limit\":3}"
  let resp = as_object(parse_json(vault_insights_json(req)))
  assert_true(as_bool(field(resp, "ok")))
  let insights = as_object(field(resp, "insights"))
  assert_eq(as_int(field(insights, "note_count")), 6)
  assert_eq(as_int(field(insights, "folder_count")), 3)
  assert_eq(as_int(field(insights, "unresolved_count")), 1)
  assert_eq(as_int(field(insights, "orphan_count")), 0)
  assert_eq(as_array(field(insights, "top_hubs")).length(), 3)
  // Malformed requests return failure envelopes cleanly
  let bad_suggest = as_object(parse_json(suggest_links_json("{}")))
  assert_false(as_bool(field(bad_suggest, "ok")))
  let bad_insights = as_object(parse_json(vault_insights_json("[]")))
  assert_false(as_bool(field(bad_insights, "ok")))
  let bad_export = as_object(
    parse_json(export_vault_json("{\"notes\":\"nope\"}")),
  )
  assert_false(as_bool(field(bad_export, "ok")))
}

///|
test "export_vault_json handles empty vault and import_vault_json falls back active_id" {
  let empty_export = as_object(
    parse_json(export_vault_json("{\"notes\":[],\"folders\":[\"草稿箱\"]}")),
  )
  assert_true(as_bool(field(empty_export, "ok")))
  let backup = as_object(field(empty_export, "backup"))
  assert_true(is_null(field(backup, "active_id")))
  assert_eq(as_array(field(backup, "folders")).length(), 1)
  let fallback_import = as_object(
    parse_json(
      import_vault_json(
        "{\"format\":\"moonorbit-vault\",\"version\":1,\"active_id\":\"missing\",\"notes\":[{\"id\":\"only\",\"title\":\"唯一笔记\",\"content\":\"hi\"}]}",
      ),
    ),
  )
  assert_true(as_bool(field(fallback_import, "ok")))
  assert_eq(as_string(field(fallback_import, "active_id")), "only")
}
