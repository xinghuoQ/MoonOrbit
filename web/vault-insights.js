/**
 * MoonOrbit · 月轨 — Vault backup export/import and health insights modal.
 *
 * All backup validation, id normalization and graph analytics are computed in
 * MoonBit (`export_vault_json`, `import_vault_json`, `vault_insights_json`).
 */

function todayStamp() {
  const now = new Date();
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, '0');
  const d = String(now.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

function makeMetricCard(label, value, tone = '') {
  const card = document.createElement('div');
  card.className = `insight-metric${tone ? ` is-${tone}` : ''}`;
  const num = document.createElement('strong');
  num.textContent = String(value);
  const caption = document.createElement('span');
  caption.textContent = label;
  card.append(num, caption);
  return card;
}

function makeEmptyNote(text) {
  const p = document.createElement('p');
  p.className = 'insight-empty';
  p.textContent = text;
  return p;
}

export function bindVaultTools({
  exportBtn,
  importBtn,
  importInput,
  insightsBtn,
  dialog,
  body,
  getRequestPayload,
  runExport,
  runImport,
  runInsights,
  onApplyVault,
  onSelectNote,
  onOpenTitle,
  onFilterTag,
  toast,
}) {
  function handleExport() {
    const response = runExport(getRequestPayload());
    if (!response || response.ok !== true || !response.backup) {
      toast(`导出备份失败：${response?.error || '未知错误'}`);
      return;
    }
    const content = JSON.stringify(response.backup, null, 2);
    const blob = new Blob([content], { type: 'application/json;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `moonorbit-vault-${todayStamp()}.json`;
    document.body.appendChild(link);
    link.click();
    link.remove();
    window.setTimeout(() => URL.revokeObjectURL(url), 1200);
    const stats = response.backup.stats;
    toast(`已导出整库备份（${stats.note_count} 篇文档 · ${stats.folder_count} 个文件夹）`);
  }

  async function handleImportFile(file) {
    let raw;
    try {
      raw = await file.text();
    } catch {
      toast('无法读取所选备份文件');
      return;
    }
    const response = runImport(raw);
    if (!response || response.ok !== true) {
      toast(`备份校验失败：${response?.error || '格式无效'}`);
      return;
    }
    const summary = response.summary;
    const renamedHint =
      summary.renamed_ids > 0
        ? `（自动规范化 ${summary.renamed_ids} 个缺失或重复 ID）`
        : '';
    const confirmed = window.confirm(
      `确认恢复整库备份？\n将载入 ${summary.note_count} 篇文档、${summary.folder_count} 个文件夹与 ${summary.link_count} 条连接${renamedHint}，并替换当前浏览器中的笔记库。`,
    );
    if (!confirmed) return;
    onApplyVault({
      notes: response.notes,
      folders: response.folders,
      activeId: response.active_id,
    });
    toast(`已恢复 ${summary.note_count} 篇文档${renamedHint}`);
  }

  function renderInsights(insights) {
    const fragment = document.createDocumentFragment();

    const grid = document.createElement('div');
    grid.className = 'insight-grid';
    grid.append(
      makeMetricCard('文档总数', insights.note_count, 'accent'),
      makeMetricCard('双链连接', `${insights.resolved_link_count}/${insights.link_count}`),
      makeMetricCard('总字词数', insights.total_words),
      makeMetricCard('孤立笔记', insights.orphan_count, insights.orphan_count > 0 ? 'warn' : 'ok'),
      makeMetricCard('未创建链接', insights.unresolved_count, insights.unresolved_count > 0 ? 'warn' : 'ok'),
      makeMetricCard('文件夹 / 标签', `${insights.folder_count} / ${insights.tag_count}`),
    );
    fragment.appendChild(grid);

    // Top hubs
    const hubSection = document.createElement('section');
    hubSection.className = 'insight-section';
    const hubHead = document.createElement('h3');
    hubHead.textContent = '核心枢纽笔记（按连接度数）';
    hubSection.appendChild(hubHead);
    if (!insights.top_hubs.length) {
      hubSection.appendChild(makeEmptyNote('还没有建立双链连接，试试在正文中输入 [[ 触发补全。'));
    } else {
      const list = document.createElement('ul');
      list.className = 'insight-hubs';
      for (const hub of insights.top_hubs) {
        const li = document.createElement('li');
        const btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'insight-hub-btn';
        const left = document.createElement('span');
        left.className = 'insight-hub-name';
        const strong = document.createElement('strong');
        strong.textContent = hub.title;
        const folder = document.createElement('small');
        folder.textContent = hub.folder || '根目录';
        left.append(strong, folder);

        const badge = document.createElement('span');
        badge.className = 'insight-hub-degree';
        badge.textContent = `入 ${hub.in_degree} · 出 ${hub.out_degree} · 总 ${hub.degree}`;
        btn.append(left, badge);
        btn.addEventListener('click', () => {
          dialog.close();
          onSelectNote(hub.id);
        });
        li.appendChild(btn);
        list.appendChild(li);
      }
      hubSection.appendChild(list);
    }
    fragment.appendChild(hubSection);

    // Orphans & unresolved two-column row
    const columns = document.createElement('div');
    columns.className = 'insight-columns';

    const orphanSection = document.createElement('section');
    orphanSection.className = 'insight-section';
    const orphanHead = document.createElement('h3');
    orphanHead.textContent = `孤立笔记（${insights.orphan_count}）`;
    orphanSection.appendChild(orphanHead);
    if (!insights.orphans.length) {
      orphanSection.appendChild(makeEmptyNote('所有笔记均已接入知识网络。'));
    } else {
      const chips = document.createElement('div');
      chips.className = 'insight-chips';
      for (const item of insights.orphans) {
        const chip = document.createElement('button');
        chip.type = 'button';
        chip.className = 'insight-chip';
        chip.textContent = item.title;
        chip.addEventListener('click', () => {
          dialog.close();
          onSelectNote(item.id);
        });
        chips.appendChild(chip);
      }
      orphanSection.appendChild(chips);
    }

    const ghostSection = document.createElement('section');
    ghostSection.className = 'insight-section';
    const ghostHead = document.createElement('h3');
    ghostHead.textContent = `未创建链接（${insights.unresolved_count}）`;
    ghostSection.appendChild(ghostHead);
    if (!insights.unresolved_targets.length) {
      ghostSection.appendChild(makeEmptyNote('全部双链目标均已创建。'));
    } else {
      const chips = document.createElement('div');
      chips.className = 'insight-chips';
      for (const target of insights.unresolved_targets) {
        const chip = document.createElement('button');
        chip.type = 'button';
        chip.className = 'insight-chip is-ghost';
        chip.textContent = `+ ${target}`;
        chip.addEventListener('click', () => {
          dialog.close();
          onOpenTitle(target);
        });
        chips.appendChild(chip);
      }
      ghostSection.appendChild(chips);
    }

    columns.append(orphanSection, ghostSection);
    fragment.appendChild(columns);

    // Top tags
    if (insights.top_tags.length > 0) {
      const tagSection = document.createElement('section');
      tagSection.className = 'insight-section';
      const tagHead = document.createElement('h3');
      tagHead.textContent = '高频标签';
      tagSection.appendChild(tagHead);
      const chips = document.createElement('div');
      chips.className = 'insight-chips';
      for (const entry of insights.top_tags) {
        const chip = document.createElement('button');
        chip.type = 'button';
        chip.className = 'insight-chip is-tag';
        chip.textContent = `#${entry.tag} (${entry.count})`;
        chip.addEventListener('click', () => {
          dialog.close();
          onFilterTag(entry.tag);
        });
        chips.appendChild(chip);
      }
      tagSection.appendChild(chips);
      fragment.appendChild(tagSection);
    }

    body.replaceChildren(fragment);
  }

  function openInsights() {
    const response = runInsights();
    if (!response || response.ok !== true || !response.insights) {
      toast(`无法计算知识库洞察：${response?.error || '未知错误'}`);
      return;
    }
    renderInsights(response.insights);
    if (!dialog.open) dialog.showModal();
  }

  exportBtn.addEventListener('click', handleExport);
  importBtn.addEventListener('click', () => importInput.click());
  importInput.addEventListener('change', async () => {
    const file = importInput.files && importInput.files[0];
    if (file) await handleImportFile(file);
    importInput.value = '';
  });
  insightsBtn.addEventListener('click', openInsights);
  dialog.querySelector('button[data-close]')?.addEventListener('click', () => dialog.close());
  dialog.addEventListener('click', (event) => {
    if (event.target === dialog) dialog.close();
  });

  return { openInsights };
}
