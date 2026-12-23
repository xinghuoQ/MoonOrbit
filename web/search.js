// MoonBit owns matching, clipping and ordering. Never interpret a segment as HTML.
export function appendSegments(container, segments) {
  for (const { text, matched } of segments) {
    if (matched) {
      const mark = document.createElement('mark');
      mark.textContent = text;
      container.append(mark);
    } else {
      container.append(document.createTextNode(text));
    }
  }
}

export function bindQuickSearch(query, selectNote) {
  const dialog = document.getElementById('quick-search');
  const input = document.getElementById('quick-query');
  const list = document.getElementById('quick-results');
  const count = document.getElementById('quick-count');
  const trigger = document.getElementById('open-search');
  trigger.textContent = /Mac|iPhone|iPad/.test(navigator.platform) ? '⌘ K' : 'Ctrl K';
  let results = [];
  let selected = -1;
  let timer;

  function highlight(index) {
    if (!results.length) return;
    list.children[selected]?.setAttribute('aria-selected', 'false');
    selected = (index + results.length) % results.length;
    const row = list.children[selected];
    row.setAttribute('aria-selected', 'true');
    input.setAttribute('aria-activedescendant', row.id);
    row.scrollIntoView({ block: 'nearest' });
  }

  function choose(index) {
    if (timer || !results[index]) return;
    dialog.close();
    selectNote(results[index].id);
  }

  function refresh() {
    clearTimeout(timer);
    timer = null;
    list.replaceChildren();
    input.removeAttribute('aria-activedescendant');
    selected = -1;
    const data = query(input.value.trim());
    results = data?.results || [];
    count.textContent = data ? results.length + ' 篇笔记' : '查询失败';
    if (!results.length) {
      list.textContent = data ? '没有匹配的笔记' : '暂时无法搜索';
      return;
    }
    const fragment = document.createDocumentFragment();
    results.forEach((result, index) => {
      const row = document.createElement('div');
      row.id = 'quick-option-' + index;
      row.setAttribute('role', 'option');
      row.setAttribute('aria-selected', 'false');
      const title = document.createElement('strong');
      appendSegments(title, result.title_segments);
      const folder = document.createElement('small');
      if (result.match_in === 'folder') appendSegments(folder, result.snippets);
      else folder.textContent = result.folder || '根目录';
      const excerpt = document.createElement('span');
      appendSegments(excerpt, result.excerpt_segments);
      row.append(title, folder, excerpt);
      row.addEventListener('click', () => choose(index));
      fragment.append(row);
    });
    list.append(fragment);
    list.scrollTop = 0;
    highlight(0);
  }

  function open() {
    if (!dialog.open) {
      input.value = '';
      dialog.showModal();
      refresh();
    }
    input.focus();
    input.select();
  }

  trigger.addEventListener('click', open);
  dialog.querySelector('button').addEventListener('click', () => dialog.close());
  dialog.addEventListener('close', () => clearTimeout(timer));
  dialog.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && !event.isComposing) {
      event.preventDefault();
      dialog.close();
    }
  });
  input.addEventListener('input', () => {
    clearTimeout(timer);
    timer = setTimeout(refresh, 120);
  });
  input.addEventListener('keydown', (event) => {
    if (event.isComposing || !['ArrowDown', 'ArrowUp', 'Enter'].includes(event.key)) return;
    event.preventDefault();
    if (timer) refresh();
    if (event.key === 'Enter') choose(selected);
    else highlight(selected + (event.key === 'ArrowDown' ? 1 : -1));
  });
  return open;
}
