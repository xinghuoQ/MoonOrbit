/**
 * MoonOrbit · 月轨 — Related notes recommendations and shortest-path explorer.
 *
 * All candidate scoring and BFS path computation run in MoonBit
 * (`related_notes_json`, `shortest_path_json`). This module renders safe DOM
 * chips and coordinates SVG path highlights.
 */

function describeReasons(item) {
  const parts = [];
  if (Array.isArray(item.shared_neighbors) && item.shared_neighbors.length > 0) {
    parts.push(`共同连接：${item.shared_neighbors.slice(0, 3).join('、')}`);
  }
  if (Array.isArray(item.shared_tags) && item.shared_tags.length > 0) {
    parts.push(`共享标签：${item.shared_tags.map((t) => `#${t}`).join(' ')}`);
  }
  if (item.same_folder) {
    parts.push('同文件夹');
  }
  return parts.join(' · ') || '潜在关联笔记';
}

export function createDiscoveryPanel({
  relatedRow,
  relatedCount,
  relatedList,
  pathSelect,
  pathClear,
  pathResult,
  runRelated,
  runShortestPath,
  onSelectNote,
  onInsertLink,
  onPathChange,
}) {
  let currentNotes = [];
  let currentActiveId = null;
  let selectedTargetId = '';

  function renderRelated(items) {
    relatedCount.textContent = String(items.length);
    relatedRow.hidden = items.length === 0;
    const fragment = document.createDocumentFragment();
    for (const item of items) {
      const li = document.createElement('li');
      li.className = 'related-chip';

      const openBtn = document.createElement('button');
      openBtn.type = 'button';
      openBtn.className = 'related-chip-open';
      openBtn.textContent = item.title;
      openBtn.title = `${describeReasons(item)}（点击打开）`;
      openBtn.addEventListener('click', () => onSelectNote(item.id));

      const addBtn = document.createElement('button');
      addBtn.type = 'button';
      addBtn.className = 'related-chip-add';
      addBtn.textContent = '+';
      addBtn.title = `插入 [[${item.title}]] 到当前笔记`;
      addBtn.setAttribute('aria-label', `插入双链 ${item.title}`);
      addBtn.addEventListener('click', () => onInsertLink(item.title));

      li.append(openBtn, addBtn);
      fragment.appendChild(li);
    }
    relatedList.replaceChildren(fragment);
  }

  function renderPathSelect() {
    const others = currentNotes.filter((note) => note.id !== currentActiveId);
    if (selectedTargetId && !others.some((note) => note.id === selectedTargetId)) {
      selectedTargetId = '';
    }
    const fragment = document.createDocumentFragment();
    const placeholder = document.createElement('option');
    placeholder.value = '';
    placeholder.textContent = '探索到某篇笔记的最短路径…';
    fragment.appendChild(placeholder);

    for (const note of others) {
      const option = document.createElement('option');
      option.value = note.id;
      option.textContent = note.folder ? `${note.title}（${note.folder}）` : note.title;
      fragment.appendChild(option);
    }
    pathSelect.replaceChildren(fragment);
    pathSelect.value = selectedTargetId;
    pathClear.hidden = !selectedTargetId;
  }

  function evaluatePath(visibleNodeIds) {
    if (!selectedTargetId || !currentActiveId || selectedTargetId === currentActiveId) {
      pathResult.hidden = true;
      pathResult.replaceChildren();
      pathClear.hidden = true;
      onPathChange([]);
      return;
    }
    pathClear.hidden = false;
    const data = runShortestPath(currentActiveId, selectedTargetId);
    if (!data || data.ok !== true || !data.path) {
      pathResult.hidden = true;
      onPathChange([]);
      return;
    }

    const path = data.path;
    const fragment = document.createDocumentFragment();
    if (!path.found) {
      const badge = document.createElement('span');
      badge.className = 'path-badge is-none';
      badge.textContent = '暂未连通';
      const hint = document.createElement('span');
      hint.className = 'path-hint';
      hint.textContent = '两篇笔记之间尚无双向连接路径';
      fragment.append(badge, hint);
      pathResult.replaceChildren(fragment);
      pathResult.hidden = false;
      onPathChange([]);
      return;
    }

    const badge = document.createElement('span');
    badge.className = 'path-badge';
    badge.textContent = `${path.hops} 跳`;
    fragment.appendChild(badge);

    const ids = [];
    path.nodes.forEach((node, index) => {
      ids.push(node.id);
      if (index > 0) {
        const arrow = document.createElement('span');
        arrow.className = 'path-arrow';
        arrow.textContent = '→';
        fragment.appendChild(arrow);
      }
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = `path-step${node.exists ? '' : ' is-ghost'}`;
      btn.textContent = node.title;
      btn.disabled = !node.exists;
      if (node.exists) {
        btn.addEventListener('click', () => onSelectNote(node.id));
      }
      fragment.appendChild(btn);
    });

    if (visibleNodeIds && ids.some((id) => !visibleNodeIds.has(id))) {
      const note = document.createElement('span');
      note.className = 'path-hint';
      note.textContent = '（切到 2 跳或整库可高亮完整路径）';
      fragment.appendChild(note);
    }

    pathResult.replaceChildren(fragment);
    pathResult.hidden = false;
    onPathChange(ids);
  }

  function clearPath() {
    selectedTargetId = '';
    pathSelect.value = '';
    evaluatePath(null);
  }

  pathSelect.addEventListener('change', () => {
    selectedTargetId = pathSelect.value;
    evaluatePath(null);
  });
  pathClear.addEventListener('click', clearPath);

  return {
    update({ notes, activeId, layout }) {
      currentNotes = notes;
      currentActiveId = activeId;
      const relatedData = activeId ? runRelated(activeId) : null;
      const items =
        relatedData && relatedData.ok === true && Array.isArray(relatedData.related)
          ? relatedData.related
          : [];
      renderRelated(items);
      renderPathSelect();
      const visibleIds = layout && Array.isArray(layout.nodes)
        ? new Set(layout.nodes.map((node) => node.id))
        : null;
      evaluatePath(visibleIds);
    },
    clearPath,
  };
}
