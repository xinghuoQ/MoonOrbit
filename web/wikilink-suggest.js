/**
 * MoonOrbit · 月轨 — `[[` wikilink autocomplete popover.
 *
 * Trigger detection and insertion stay thin in the browser; candidate ranking,
 * alias resolution and highlight segments come from MoonBit `suggest_links_json`.
 */

import { appendSegments } from './search.js';

const MIRROR_STYLES = [
  'boxSizing', 'width', 'paddingTop', 'paddingRight', 'paddingBottom', 'paddingLeft',
  'borderTopWidth', 'borderRightWidth', 'borderBottomWidth', 'borderLeftWidth',
  'fontFamily', 'fontSize', 'fontStyle', 'fontWeight', 'lineHeight',
  'letterSpacing', 'textTransform', 'wordSpacing', 'tabSize', 'whiteSpace',
  'wordWrap', 'overflowWrap',
];

function findTrigger(value, caret) {
  const lineStart = value.lastIndexOf('\n', caret - 1) + 1;
  const before = value.slice(lineStart, caret);
  const open = before.lastIndexOf('[[');
  if (open === -1) return null;
  const query = before.slice(open + 2);
  if (/[\[\]|]/.test(query)) return null;
  return { start: lineStart + open, end: caret, query };
}

function measureCaret(textarea, offset) {
  const mirror = document.createElement('div');
  const style = window.getComputedStyle(textarea);
  mirror.style.position = 'absolute';
  mirror.style.visibility = 'hidden';
  mirror.style.pointerEvents = 'none';
  mirror.style.top = '0';
  mirror.style.left = '-9999px';
  mirror.style.whiteSpace = 'pre-wrap';
  mirror.style.wordWrap = 'break-word';
  for (const prop of MIRROR_STYLES) {
    mirror.style[prop] = style[prop];
  }
  mirror.textContent = textarea.value.slice(0, offset);
  const marker = document.createElement('span');
  marker.textContent = textarea.value.slice(offset, offset + 1) || '\u200b';
  mirror.appendChild(marker);
  document.body.appendChild(mirror);
  const top = marker.offsetTop - textarea.scrollTop + (Number.parseFloat(style.lineHeight) || 24);
  const left = marker.offsetLeft - textarea.scrollLeft;
  mirror.remove();
  return { top, left };
}

export function bindWikilinkSuggest({ editor, popover, suggest, onInserted }) {
  let activeTrigger = null;
  let items = [];
  let selected = 0;

  function close() {
    activeTrigger = null;
    items = [];
    selected = 0;
    popover.hidden = true;
    popover.replaceChildren();
  }

  function highlight(index) {
    if (!items.length) return;
    const rows = popover.querySelectorAll('.wikilink-option');
    if (rows[selected]) rows[selected].setAttribute('aria-selected', 'false');
    selected = (index + items.length) % items.length;
    if (rows[selected]) {
      rows[selected].setAttribute('aria-selected', 'true');
      rows[selected].scrollIntoView({ block: 'nearest' });
    }
  }

  function applySuggestion(index) {
    const item = items[index];
    if (!item || !activeTrigger) return;
    const { start, end } = activeTrigger;
    const after = editor.value.slice(end, end + 2);
    const replaceEnd = after === ']]' ? end + 2 : end;
    const replacement = `[[${item.insert_text}]]`;
    editor.setRangeText(replacement, start, replaceEnd, 'end');
    const caret = start + replacement.length;
    editor.setSelectionRange(caret, caret);
    close();
    onInserted();
  }

  function positionPopover(offset) {
    const pane = editor.parentElement;
    if (!pane) return;
    const coords = measureCaret(editor, offset);
    const maxLeft = Math.max(12, pane.clientWidth - 292);
    const left = Math.min(maxLeft, Math.max(12, coords.left));
    const maxTop = Math.max(12, pane.clientHeight - 230);
    const top = Math.min(maxTop, Math.max(12, coords.top + 6));
    popover.style.left = `${Math.round(left)}px`;
    popover.style.top = `${Math.round(top)}px`;
  }

  function render() {
    if (!items.length) {
      close();
      return;
    }
    const fragment = document.createDocumentFragment();
    items.forEach((item, index) => {
      const row = document.createElement('button');
      row.type = 'button';
      row.className = 'wikilink-option';
      row.setAttribute('role', 'option');
      row.setAttribute('aria-selected', String(index === selected));

      const main = document.createElement('span');
      main.className = 'wikilink-option-main';
      const title = document.createElement('strong');
      appendSegments(title, item.title_segments || [{ text: item.title, matched: false }]);
      main.appendChild(title);

      if (!item.exists) {
        const badge = document.createElement('span');
        badge.className = 'wikilink-badge is-ghost';
        badge.textContent = '未创建';
        main.appendChild(badge);
      } else if (item.matched_alias) {
        const alias = document.createElement('span');
        alias.className = 'wikilink-badge is-alias';
        alias.append('别名 ');
        appendSegments(alias, item.alias_segments || [{ text: item.matched_alias, matched: false }]);
        main.appendChild(alias);
      }

      const meta = document.createElement('small');
      meta.className = 'wikilink-option-meta';
      meta.textContent = item.exists ? (item.folder || '根目录') : '幽灵节点';

      row.append(main, meta);
      row.addEventListener('mousedown', (event) => {
        event.preventDefault();
        applySuggestion(index);
      });
      fragment.appendChild(row);
    });
    popover.replaceChildren(fragment);
    popover.hidden = false;
  }

  function refresh() {
    if (editor.selectionStart !== editor.selectionEnd) {
      close();
      return;
    }
    const trigger = findTrigger(editor.value, editor.selectionStart);
    if (!trigger) {
      close();
      return;
    }
    activeTrigger = trigger;
    const suggestions = suggest(trigger.query);
    if (!Array.isArray(suggestions) || suggestions.length === 0) {
      close();
      return;
    }
    items = suggestions;
    selected = 0;
    positionPopover(trigger.start);
    render();
  }

  editor.addEventListener('input', refresh);
  editor.addEventListener('click', refresh);
  editor.addEventListener('scroll', () => {
    if (!popover.hidden && activeTrigger) positionPopover(activeTrigger.start);
  }, { passive: true });
  editor.addEventListener('blur', () => {
    window.setTimeout(close, 120);
  });
  editor.addEventListener('keydown', (event) => {
    if (popover.hidden || event.isComposing) return;
    if (event.key === 'ArrowDown') {
      event.preventDefault();
      highlight(selected + 1);
    } else if (event.key === 'ArrowUp') {
      event.preventDefault();
      highlight(selected - 1);
    } else if (event.key === 'Enter' || event.key === 'Tab') {
      event.preventDefault();
      applySuggestion(selected);
    } else if (event.key === 'Escape') {
      event.preventDefault();
      close();
    }
  });

  return { close, refresh };
}
