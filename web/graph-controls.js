const STORAGE_KEY = 'moonorbit.graph.v1';

function readPreferences() {
  try {
    return JSON.parse(localStorage.getItem(STORAGE_KEY)) || {};
  } catch (error) {
    console.warn('无法读取图谱偏好，使用默认设置。', error);
    return {};
  }
}

function restorePins(items) {
  const pins = new Map();
  if (Array.isArray(items)) {
    for (const item of items) {
      if (typeof item?.id === 'string' && Number.isFinite(item.x) && Number.isFinite(item.y)) {
        pins.set(item.id, { id: item.id, x: item.x, y: item.y });
      }
    }
  }
  return pins;
}

export function createGraphControls(onChange) {
  const panel = document.getElementById('pane-right');
  const buttons = panel.querySelectorAll('#graph-mode button');
  const orphans = panel.querySelector('#include-orphans');
  const unresolved = panel.querySelector('#include-unresolved');
  const clear = panel.querySelector('#clear-pins');
  const prefs = readPreferences();
  const pins = { local: restorePins(prefs.local), global: restorePins(prefs.global) };
  let mode = prefs.mode === 'global' ? 'global' : 'local';
  orphans.checked = prefs.orphans !== false;
  unresolved.checked = prefs.unresolved !== false;

  function update() {
    const global = mode === 'global';
    panel.classList.toggle('is-global', global);
    panel.querySelector('.graph-titles h2').textContent = global ? '整库星图' : '局部关系图谱';
    panel.querySelector('.graph-titles p').textContent = global
      ? '按文件夹聚合 · 节点大小反映连接数'
      : '以当前笔记为中心的邻近星图';
    panel.querySelector('.depth-switch').hidden = global;
    panel.querySelector('#graph-filters').hidden = !global;
    panel.querySelector('#graph-empty').textContent = global
      ? '当前筛选条件下没有节点。' : '当前笔记还没有可展示的链接。';
    for (const button of buttons) {
      button.setAttribute('aria-pressed', String(button.dataset.mode === mode));
    }
    clear.hidden = !pins[mode].size;
  }

  function save() {
    update();
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify({
        mode, orphans: orphans.checked, unresolved: unresolved.checked,
        local: [...pins.local.values()], global: [...pins.global.values()],
      }));
    } catch (error) {
      console.warn('图谱偏好仅在本次会话生效。', error);
    }
  }

  function refresh() {
    save();
    onChange();
  }

  for (const button of buttons) {
    button.addEventListener('click', () => {
      if (mode === button.dataset.mode) return;
      mode = button.dataset.mode;
      refresh();
    });
  }
  orphans.addEventListener('change', refresh);
  unresolved.addEventListener('change', refresh);
  clear.addEventListener('click', () => {
    pins[mode].clear();
    refresh();
  });
  update();

  return {
    request() {
      return {
        graph_mode: mode,
        include_orphans: orphans.checked,
        include_unresolved: unresolved.checked,
        pinned_nodes: [...pins[mode].values()],
      };
    },
    pin(id, position) {
      if (position) pins[mode].set(id, { id, x: position.x, y: position.y });
      else pins[mode].delete(id);
      refresh();
    },
    forget(id) {
      pins.local.delete(id);
      pins.global.delete(id);
      save();
    },
  };
}
