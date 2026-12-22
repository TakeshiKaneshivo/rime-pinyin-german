const $ = id => document.getElementById(id);
const readOnly = value => structuredClone(value);
const MODES = ['light', 'dark'];
const MODE_NAME = { light: '浅色', dark: '深色' };
const LABELS = { squirrel: '鼠须管', weasel: '小狼毫' };
const SCENE_WORDS = ['清透', '松弛', '晚风', '松林', '清晰'];
const COLORS = [
  ['back_color', '背景', '#ffffff'], ['border_color', '边框', '#8d9b97'],
  ['candidate_text_color', '候选文字', '#18242a'], ['label_color', '序号', '#5a6c68'],
  ['hilited_candidate_back_color', '高亮背景', '#1b6c52'],
  ['hilited_candidate_text_color', '高亮文字', '#ffffff']
];
const MAC_FIELDS = [
  ['font_face', '候选字体', 'text', 'PingFang SC'],
  ['font_point', '文字字号', 'number', 16, 8, 72, .5],
  ['label_font_point', '序号字号', 'number', 12, 6, 60, .5],
  ['corner_radius', '圆角', 'number', 10, 0, 60, .5],
  ['hilited_corner_radius', '高亮圆角', 'number', 8, 0, 60, .5],
  ['border_width', '横向内距', 'number', 0, -25, 70, .5],
  ['border_height', '纵向内距', 'number', 0, -25, 70, .5],
  ['candidate_list_layout', '候选布局', 'select', 'linear', [['linear', '横排'], ['stacked', '纵排']]],
  ['translucency', '系统玻璃', 'checkbox', true]
];
const WINDOWS_FIELDS = [
  ['font_face', '候选字体', 'text', 'Microsoft YaHei UI'],
  ['font_point', '文字字号', 'number', 13, 8, 72, 1],
  ['label_font_point', '序号字号', 'number', 10, 6, 60, 1],
  ['layout/corner_radius', '圆角', 'number', 10, 0, 60, 1],
  ['layout/round_corner', '高亮圆角', 'number', 8, 0, 60, 1],
  ['layout/margin_x', '横向内距', 'number', 6, 0, 70, 1],
  ['layout/margin_y', '纵向内距', 'number', 2, 0, 70, 1],
  ['layout/candidate_spacing', '候选间距', 'number', 6, 0, 40, 1],
  ['layout/type', '候选布局', 'select', 'horizontal', [['horizontal', '横排'], ['vertical', '纵排']]]
];

let data;
let draft;
let platform = 'squirrel';
let selected = '';
let editMode = 'light';
let activeCandidate = 0;
let previewDeployment = false;
let dirty = false;
let busy = false;
let submitDialog;
let drawerOpen = false;
const THEME_STORAGE_KEY = 'rime-workbench-theme';
const darkMedia = window.matchMedia('(prefers-color-scheme: dark)');

function applyWorkbenchTheme(pref) {
  const mode = pref === 'dark' || pref === 'auto' ? pref : 'light';
  const resolved = mode === 'auto' ? (darkMedia.matches ? 'dark' : 'light') : mode;
  document.documentElement.dataset.themePref = mode;
  document.documentElement.dataset.resolvedTheme = resolved;
  try { localStorage.setItem(THEME_STORAGE_KEY, mode); } catch {}
  document.querySelectorAll('[data-wb-theme]').forEach(button => {
    button.setAttribute('aria-pressed', String(button.dataset.wbTheme === mode));
  });
}

function setDrawerOpen(open, restoreFocus = true) {
  drawerOpen = Boolean(open);
  const drawer = $('library-drawer');
  const backdrop = $('drawer-backdrop');
  const trigger = $('drawer-trigger');
  drawer.dataset.open = String(drawerOpen);
  drawer.setAttribute('aria-hidden', String(!drawerOpen));
  drawer.inert = !drawerOpen;
  backdrop.hidden = !drawerOpen;
  trigger.setAttribute('aria-expanded', String(drawerOpen));
  if (drawerOpen) {
    requestAnimationFrame(() => $('search')?.focus());
  } else if (restoreFocus) {
    trigger.focus();
  }
}

function updateTrigger() {
  const all = themes();
  const groupCount = Object.keys(all).filter(id => groupOf(id, all).id === id).length;
  const badge = $('trigger-count');
  badge.textContent = String(groupCount);
  badge.hidden = !data;
  $('library-count').textContent = groupCount ? `${groupCount} 套` : '';
  const group = selected ? groupOf(selected, all) : null;
  $('trigger-name').textContent = group ? groupTitle(group, all) : '选择皮肤';
  const dots = $('trigger-swatches').querySelectorAll('i');
  for (const [index, mode] of MODES.entries()) {
    const dot = dots[index];
    if (!dot) continue;
    dot.style.background = group
      ? cssColor(styleFor(group[mode]), 'back_color', mode === 'light' ? '#ffffff' : '#28302d')
      : (mode === 'light' ? '#ffffff' : '#28302d');
  }
}

const owns = (object, key) => Object.hasOwn(object ?? {}, key);
const themes = () => ({ ...data?.inherited, ...draft?.themes });

function element(tag, className, content) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (content !== undefined) node.textContent = content;
  return node;
}

function message(text, error = false) {
  if (error && drawerOpen) setDrawerOpen(false, false);
  const box = $('status');
  box.textContent = text;
  box.dataset.error = error;
}

function endpoint(name, extra = {}) {
  const search = new URLSearchParams({ platform, ...extra });
  return `/api/${name}?${search}`;
}

async function request(name, body) {
  const options = body === undefined ? {} : {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body)
  };
  const response = await fetch(endpoint(name), options);
  const result = await response.json();
  if (!response.ok) throw new Error(result.error ?? '本机操作失败。');
  return result;
}

function updateActions() {
  const runtime = data?.runnable && data.platform === platform;
  document.querySelector('main').inert = busy || !data;
  $('drawer-trigger').disabled = busy || !data;
  document.querySelectorAll('.platform button').forEach(button => { button.disabled = busy; });
  $('save').disabled = busy || !data || !dirty;
  $('sync').disabled = busy || !data;
  $('deploy').disabled = busy || !runtime;
  $('deploy').title = runtime ? '' : '需要在安装了对应输入法的电脑上部署';
  $('refresh').disabled = busy || !data?.localPath || data?.source === 'project';
  $('restore').hidden = !data?.canRestore;
  $('restore').disabled = busy || !data?.canRestore;
  $('export').disabled = busy || !data;
  $('source').textContent = !data ? '' :
    `${LABELS[data.platform]} · ${dirty ? '有未保存的编辑' : ({
      draft: '本地草稿', local: '本机配置', project: '项目配置'
    })[data.source]}`;
}

function change() {
  dirty = true;
  updateActions();
}

async function action(task, progress) {
  if (busy) return;
  busy = true;
  updateActions();
  if (progress) message(progress);
  try { await task(); }
  catch (error) { message(error.message, true); }
  finally {
    busy = false;
    updateActions();
  }
}

function titleOf(id, all = themes()) {
  const name = all[id]?.name;
  return typeof name === 'string' && name.trim() ? name : id || '系统默认';
}

function groupOf(id, all = themes()) {
  const match = id?.match(/^(.+)_(light|dark)$/);
  if (match) {
    const base = match[1];
    if (owns(all, base + '_light') && owns(all, base + '_dark')) {
      return { id: base + '_light', light: base + '_light', dark: base + '_dark', paired: true };
    }
  }
  return { id, light: id, dark: id, paired: false };
}

function groupTitle(group, all = themes()) {
  const name = titleOf(group.id, all);
  return group.paired ? name.replace(/\s*[·・/（(]?\s*(浅色|Light)\s*[)）]?$/i, '') : name;
}

function rgba(value, format, fallback) {
  const raw = typeof value === 'number' ? Number(value).toString(16).padStart(6, '0') :
    typeof value === 'string' ? value.replace(/^0x/i, '') : '';
  if (!/^(?:[\da-f]{6}|[\da-f]{8})$/i.test(raw)) return fallback;
  const b = raw.toLowerCase().match(/../g);
  if (format === 'rgba') return '#' + b.join('') + (b.length === 3 ? 'ff' : '');
  if (format === 'argb') return '#' + (b.length === 4 ? [...b.slice(1), b[0]] : [...b, 'ff']).join('');
  return '#' + (b.length === 4 ? [b[3], b[2], b[1], b[0]] : [b[2], b[1], b[0], 'ff']).join('');
}

function colorValue(css, format) {
  const [r, g, b, a] = css.slice(1).match(/../g);
  if (format === 'rgba') return '0x' + r + g + b + a;
  if (format === 'argb') return '0x' + a + r + g + b;
  return '0x' + a + b + g + r;
}

function styleFor(id) {
  const theme = themes()[id] ?? {};
  return { ...data?.style, ...draft?.appearance, ...theme };
}

function cssColor(style, key, fallback) {
  return rgba(style[key], style.color_format, fallback);
}

function adopt(next, preferPosition = true) {
  data = next;
  draft = readOnly(next.draft);
  platform = next.platform;
  dirty = false;
  if (!preferPosition) previewDeployment = false;
  const all = themes();
  const preferred = (preferPosition && owns(all, selected) ? selected : '') || draft.pair.light;
  selected = owns(all, preferred) ? groupOf(preferred, all).id : Object.keys(all)[0] ?? '';
  render();
}

async function save() {
  if (dirty) adopt(await request('save', { draft, revision: data.revision }));
}

function renderLibrary() {
  const list = $('library-list');
  list.replaceChildren();
  const all = themes();
  const filter = $('search').value.trim().toLocaleLowerCase();
  for (const id of Object.keys(all)) {
    const group = groupOf(id, all);
    if (group.id !== id) continue;
    const name = groupTitle(group, all);
    if (filter && ![id, name, titleOf(group.dark, all)].some(value => value.toLocaleLowerCase().includes(filter))) continue;

    const row = element('button', 'skin-row');
    row.type = 'button';
    row.setAttribute('aria-pressed', String(group.id === selected));
    const swatches = element('span', 'swatches');
    swatches.setAttribute('aria-hidden', 'true');
    for (const mode of MODES) {
      const circle = element('i');
      circle.style.background = cssColor(styleFor(group[mode]), 'back_color', mode === 'light' ? '#ffffff' : '#28302d');
      swatches.append(circle);
    }
    const meta = element('span', 'row-text');
    const installed = data.activePair && MODES.some(mode => data.activePair[mode] === group[mode]);
    const builtin = !owns(draft.themes, group.light) && !owns(draft.themes, group.dark);
    meta.append(element('strong', '', name),
      element('small', '', [group.paired ? '浅色 / 深色' : '单个皮肤', installed ? '本机启用' : '', builtin ? '内置' : ''].filter(Boolean).join(' · ')));
    row.append(swatches, meta);
    row.addEventListener('click', () => {
      selected = group.id;
      editMode = 'light';
      previewDeployment = false;
      render();
      setDrawerOpen(false);
    });
    list.append(row);
  }
  if (!list.childElementCount) list.append(element('p', 'empty', filter ? '没有找到匹配的皮肤。' : '还没有可编辑的皮肤。'));
  updateTrigger();
}

function renderPreview() {
  const group = previewDeployment ? draft.pair : groupOf(selected);
  $('selection-title').textContent = previewDeployment ? '部署组合' : selected ? groupTitle(group) : '皮肤预览';
  $('preview-pair').setAttribute('aria-pressed', String(previewDeployment));
  $('preview-pair').textContent = previewDeployment ? '返回所选皮肤' : '预览部署组合';
  for (const mode of MODES) {
    const bar = $(mode + '-preview');
    const style = styleFor(group[mode]);
    const onMac = platform === 'squirrel';
    const radius = Number(style[onMac ? 'corner_radius' : 'layout/corner_radius'] ?? 10);
    const width = Number(style[onMac ? 'border_width' : 'layout/margin_x'] ?? 5);
    const height = Number(style[onMac ? 'border_height' : 'layout/margin_y'] ?? 3);
    const vertical = onMac ? style.candidate_list_layout === 'stacked' :
      (typeof style['layout/type'] === 'string' ? style['layout/type'].startsWith('vertical') : style.horizontal === false);
    bar.dataset.layout = vertical ? 'vertical' : 'horizontal';
    bar.dataset.glass = String(Boolean(onMac && style.translucency));
    const tint = mode === 'light' ? '#f6faf8' : '#283330';
    const ink = mode === 'light' ? '#152720' : '#edf5f1';
    const vars = {
      'radius': `${radius}px`,
      'mark-radius': `${Number(style[onMac ? 'hilited_corner_radius' : 'layout/round_corner'] ?? 6)}px`,
      'pad-x': `${Math.max(0, width + (onMac ? radius : 0))}px`,
      'pad-y': `${Math.max(0, height + (onMac ? radius : 0))}px`,
      'border-size': `${Math.max(0, Number(onMac ? Math.min(width, height) : style['layout/border_width'] ?? 1))}px`,
      'spacing': `${Number(style[onMac ? 'spacing' : 'layout/candidate_spacing'] ?? 5)}px`,
      'size': `${Number(style.font_point ?? 16)}px`,
      'label-size': `${Number(style.label_font_point ?? 11)}px`,
      'font': style.font_face ? `${style.font_face}, "PingFang SC", "Microsoft YaHei", sans-serif` : '"PingFang SC", "Microsoft YaHei", sans-serif',
      'tint': cssColor(style, 'back_color', tint),
      'border': cssColor(style, 'border_color', 'transparent'),
      'candidate-ink': cssColor(style, 'candidate_text_color', ink),
      'label-ink': cssColor(style, 'label_color', ink),
      'selected-back': cssColor(style, 'hilited_candidate_back_color', 'transparent'),
      'selected-text': cssColor(style, 'hilited_candidate_text_color', ink),
      'selected-label': cssColor(style, onMac ? 'hilited_candidate_label_color' : 'hilited_label_color', 'currentColor')
    };
    for (const [key, value] of Object.entries(vars)) bar.style.setProperty('--' + key, value);
    for (const [index, button] of [...bar.children].entries()) {
      button.setAttribute('aria-pressed', String(activeCandidate === index));
    }
  }
}

function defaultColor(mode, key, defined) {
  if (mode !== 'dark') return defined;
  if (key === 'back_color') return '#283330';
  if (key === 'candidate_text_color') return '#edf5f1';
  if (key === 'label_color') return '#b5c9c2';
  return defined;
}

function renderInspector() {
  const group = groupOf(selected);
  const id = group[editMode];
  const present = Boolean(id && owns(themes(), id));
  $('empty-inspector').hidden = present;
  $('inspector-body').hidden = !present;
  document.querySelectorAll('.inspector [data-mode]').forEach(button => {
    button.setAttribute('aria-pressed', String(button.dataset.mode === editMode));
    button.disabled = !present || !group.paired;
  });
  if (!present) return;
  const editable = owns(draft.themes, id);
  $('skin-name').value = titleOf(id);
  $('skin-name').disabled = !editable;
  $('skin-id').textContent = id;
  $('link-wrapper').hidden = !group.paired || !editable;
  $('remove').disabled = !editable;
  const controls = $('appearance-controls');
  controls.replaceChildren();

  function section(title, hint = '') {
    const box = element('section', 'controls-card');
    const head = element('div', 'controls-head');
    head.append(element('h3', '', title));
    if (hint) head.append(element('span', 'controls-hint', hint));
    box.append(head);
    controls.append(box);
    return box;
  }

  function setValue(key, value, scope, reset = false, transform = value => value) {
    if (scope === 'global') {
      draft.appearance ??= {};
      if (reset) delete draft.appearance[key];
      else draft.appearance[key] = value;
    } else {
      const targets = $('link-modes').checked && group.paired ? [group.light, group.dark] : [id];
      for (const target of targets) {
        if (!owns(draft.themes, target)) continue;
        if (reset) delete draft.themes[target][key];
        else draft.themes[target][key] = transform(value, styleFor(target));
      }
    }
    change();
    renderPreview();
    if (key === 'back_color') renderLibrary();
  }

  function control(box, key, label, scope) {
    const row = element('label', 'control');
    const inputs = element('span', 'inputs');
    const reset = element('button', 'icon-button', '↶');
    reset.type = 'button';
    reset.title = scope === 'global' ? '清除此项草稿改动' : '恢复继承值';
    reset.setAttribute('aria-label', scope === 'global' ? `清除${label}草稿改动` : `恢复${label}继承值`);
    reset.disabled = !owns(scope === 'global' ? draft.appearance : draft.themes[id], key);
    reset.addEventListener('click', event => {
      event.preventDefault();
      setValue(key, undefined, scope, true);
      renderInspector();
    });
    row.append(element('span', '', label), inputs, reset);
    box.append(row);
    return { inputs, reset };
  }

  const colors = section('配色', '颜色 · 不透明度');
  const highlightLabel = platform === 'squirrel' ? 'hilited_candidate_label_color' : 'hilited_label_color';
  for (const [key, label, fallback] of [...COLORS, [highlightLabel, '高亮序号', '#e7fff4']]) {
    const { inputs, reset } = control(colors, key, label, 'theme');
    const color = element('input');
    const alpha = element('input');
    color.type = 'color';
    alpha.type = 'number';
    alpha.min = '0';
    alpha.max = '100';
    alpha.step = '1';
    color.setAttribute('aria-label', label);
    alpha.setAttribute('aria-label', label + '不透明度');
    alpha.title = '不透明度（%）';
    color.disabled = alpha.disabled = !editable;
    const value = cssColor(styleFor(id), key, defaultColor(editMode, key, fallback) + 'ff');
    color.value = value.slice(0, 7);
    let alphaByte = value.slice(7, 9);
    alpha.value = Math.round(parseInt(alphaByte, 16) * 100 / 255);
    const update = () => {
      if (alpha.value === '' || !alpha.validity.valid) return;
      const hex = color.value + alphaByte;
      setValue(key, hex, 'theme', false, (css, style) => colorValue(css, style.color_format));
      reset.disabled = false;
    };
    color.addEventListener('input', update);
    alpha.addEventListener('input', () => {
      if (alpha.value === '' || !alpha.validity.valid) return;
      alphaByte = Math.round(Number(alpha.value) * 255 / 100).toString(16).padStart(2, '0');
      update();
    });
    const alphaWrap = element('span', 'alpha-field');
    alphaWrap.append(alpha, element('span', 'unit', '%'));
    inputs.append(color, alphaWrap);
  }

  const scope = platform === 'weasel' ? 'global' : 'theme';
  const layout = section(platform === 'weasel' ? '小狼毫共用布局' : '字体与布局', platform === 'weasel' ? '平台共用' : '鼠须管参数');
  if (scope === 'global') {
    layout.append(element('p', 'muted controls-note', '小狼毫的字体和布局应用于该平台的全部皮肤。'));
  }
  for (const [key, label, type, fallback, min, max, step] of (scope === 'theme' ? MAC_FIELDS : WINDOWS_FIELDS)) {
    const { inputs, reset } = control(layout, key, label, scope);
    const value = (scope === 'global' ? draft.appearance?.[key] ?? data.style?.[key] : styleFor(id)[key]) ?? fallback;
    const input = element(type === 'select' ? 'select' : 'input');
    if (type !== 'select') input.type = type;
    else for (const [key, caption] of min) input.add(new Option(caption, key));
    input.setAttribute('aria-label', label);
    input.disabled = scope === 'theme' && !editable;
    if (type === 'checkbox') input.checked = Boolean(value);
    else input.value = value;
    if (type === 'number') {
      input.min = min;
      input.max = max;
      input.step = step;
    }
    input.addEventListener('input', () => {
      if (!input.validity.valid || (type === 'number' && input.value === '')) return;
      setValue(key, type === 'checkbox' ? input.checked : type === 'number' ? Number(input.value) : input.value, scope);
      reset.disabled = false;
    });
    inputs.append(input);
  }
}

function renderPair() {
  const all = themes();
  for (const mode of MODES) {
    const select = $(mode + '-selection');
    select.replaceChildren(new Option('沿用输入法默认', ''));
    if (platform === 'squirrel' && !owns(all, 'native')) select.add(new Option('系统原生主题', 'native'));
  for (const id of Object.keys(all)) select.add(new Option(titleOf(id, all), id));
    if (draft.pair[mode] && ![...select.options].some(option => option.value === draft.pair[mode])) {
      select.add(new Option(`缺少：${draft.pair[mode]}`, draft.pair[mode]));
    }
    select.value = draft.pair[mode];
  }
  $('use-preview').disabled = !selected;
  $('active-theme').textContent = data.activePair ?
    `本机启用：${titleOf(data.activePair.light, all)} / ${titleOf(data.activePair.dark, all)}` :
    (data.platform === data.currentPlatform ? '未找到当前平台的输入法安装。' : '可编辑此平台的皮肤。请在对应系统部署。');
}

function render() {
  document.querySelectorAll('.platform [data-platform]').forEach(button => {
    button.setAttribute('aria-pressed', String(button.dataset.platform === platform));
  });
  renderLibrary();
  renderPreview();
  renderInspector();
  renderPair();
  updateActions();
}

function openDialog(title, content, label, submit) {
  if (drawerOpen) setDrawerOpen(false, false);
  $('dialog-title').textContent = title;
  $('dialog-content').replaceChildren(content);
  $('dialog-error').textContent = '';
  $('dialog-submit').textContent = label;
  $('dialog-submit').disabled = false;
  submitDialog = submit;
  $('dialog').showModal();
}

function namedDialog(title, value, label, submit) {
  const name = element('input');
  name.required = true;
  name.maxLength = 100;
  name.value = value;
  const row = element('label', 'field', '显示名称');
  row.append(name);
  openDialog(title, row, label, async () => {
    const text = name.value.trim();
    if (!text) throw new Error('请输入皮肤名称。');
    await submit(text);
  });
  name.focus();
  name.select();
}

function availableId(suggestion, all) {
  const stem = suggestion.replace(/[^\p{L}\p{N}_.-]/gu, '_').slice(0, 100).replace(/^\W+/u, '') || 'theme';
  let id = stem;
  for (let index = 2; owns(all, id); index++) id = stem + '_' + index;
  return id;
}

function addPair(name, original) {
  const all = themes();
  let stem = 'custom_theme';
  for (let i = 2; owns(all, stem + '_light') || owns(all, stem + '_dark'); i++) stem = 'custom_theme_' + i;
  for (const mode of MODES) {
    const colorDefaults = {
      back_color: mode === 'light' ? '0xf2faf8f2' : '0xf2282523',
      border_color: mode === 'light' ? '0xbab2c7be' : '0x805c8274',
      text_color: mode === 'light' ? '0xff2b2218' : '0xfff1f5ed',
      hilited_text_color: mode === 'light' ? '0xff2b2218' : '0xfff1f5ed',
      candidate_text_color: mode === 'light' ? '0xff2b2218' : '0xfff1f5ed',
      label_color: mode === 'light' ? '0x99686354' : '0xccbac9b5',
      hilited_candidate_back_color: mode === 'light' ? '0xd9c8ebcf' : '0xc0526840',
      hilited_candidate_text_color: mode === 'light' ? '0xff31261c' : '0xfff1f5ed'
    };
    const copy = original ? readOnly(all[original[mode]]) : colorDefaults;
    if (!original && platform === 'weasel') copy.color_format = 'abgr';
    if (!original && platform === 'squirrel') copy.color_space = 'srgb';
    draft.themes[stem + '_' + mode] = { ...copy, name: `${name} · ${MODE_NAME[mode]}` };
  }
  selected = stem + '_light';
  editMode = 'light';
  previewDeployment = false;
  change();
  render();
}

async function download(ids = []) {
  await save();
  const params = new URLSearchParams({ platform });
  ids.forEach(id => params.append('id', id));
  const response = await fetch(`/api/export?${params}`);
  if (!response.ok) throw new Error((await response.json()).error);
  const url = URL.createObjectURL(await response.blob());
  const link = element('a');
  link.href = url;
  link.download = `${platform}${ids.length ? '-theme' : '.custom'}.yaml`;
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
  message('已下载 YAML 配置。');
}

function syncItem(record, group) {
  const row = element('div', 'sync-row');
  const label = element('label', 'check');
  const check = element('input');
  check.type = 'checkbox';
  check.name = group;
  check.value = record.id ?? record.mode ?? record.key;
  const kinds = { add: '新增', edit: '修改', remove: '删除' };
  const caption = group === 'theme' ? `${kinds[record.kind]} · ${record.after?.name || record.before?.name || record.id}` :
    group === 'mode' ? `启用 · ${MODE_NAME[record.mode]}` : `共用布局 · ${record.key}`;
  label.append(check, element('span', '', caption));
  const details = element('details');
  details.append(element('summary', '', '查看差异'));
  const panes = element('div', 'diff-panes');
  for (const [where, value] of [['项目当前', record.before], ['同步后', record.after]]) {
    const pane = element('div');
    pane.append(element('small', 'muted', where), element('pre', '', value == null ? '〈无〉' : JSON.stringify(value, null, 2)));
    panes.append(pane);
  }
  details.append(panes);
  row.append(label, details);
  return row;
}

for (const mode of MODES) {
  const bar = $(mode + '-preview');
  for (const [index, word] of SCENE_WORDS.entries()) {
    const button = element('button', '', word);
    button.type = 'button';
    button.prepend(element('small', '', String(index + 1)));
    button.addEventListener('click', () => {
      activeCandidate = index;
      renderPreview();
    });
    bar.append(button);
  }
  const paper = bar.previousElementSibling;
  paper.setAttribute('aria-hidden', 'true');
  paper.append(element('strong', '', '今天的笔记'));
  for (const width of ['93%', '80%', '62%', '84%']) {
    const line = element('span');
    line.style.width = width;
    paper.append(line);
  }
  $(mode + '-selection').addEventListener('change', event => {
    draft.pair[mode] = event.target.value;
    change();
    if (previewDeployment) renderPreview();
  });
}

document.querySelectorAll('[data-platform]').forEach(button => button.addEventListener('click', () => action(async () => {
  const target = button.dataset.platform;
  if (target === platform) return;
  await save();
  const previous = platform;
  platform = target;
  try { adopt(await request('state'), false); }
  catch (error) { platform = previous; throw error; }
  message(`已打开${LABELS[platform]}皮肤库。`);
})));

document.querySelectorAll('[data-scene]').forEach(button => button.addEventListener('click', () => {
  $('previews').dataset.background = button.dataset.scene;
  document.querySelectorAll('[data-scene]').forEach(choice => choice.setAttribute('aria-pressed', String(choice === button)));
}));

document.querySelectorAll('.inspector [data-mode]').forEach(button => button.addEventListener('click', () => {
  editMode = button.dataset.mode;
  renderInspector();
}));

$('search').addEventListener('input', renderLibrary);
$('skin-name').addEventListener('change', event => {
  const id = groupOf(selected)[editMode];
  const newName = event.target.value.trim();
  if (!newName) {
    event.target.value = titleOf(id);
    return;
  }
  draft.themes[id].name = newName;
  change();
  render();
});
$('new').addEventListener('click', () => {
  setDrawerOpen(false, false);
  namedDialog('从空白新建皮肤', '', '新建', name => addPair(name));
});
$('duplicate').addEventListener('click', () => {
  const group = groupOf(selected);
  namedDialog('复制皮肤', groupTitle(group) + ' 副本', '复制', name => addPair(name, group));
});
$('use-preview').addEventListener('click', () => {
  const group = groupOf(selected);
  draft.pair = { light: group.light, dark: group.dark };
  change();
  renderPair();
  message('已选为部署主题。点击「部署到本机」后生效。');
});
$('preview-pair').addEventListener('click', () => {
  previewDeployment = !previewDeployment;
  renderPreview();
});
$('remove').addEventListener('click', () => {
  const group = groupOf(selected);
  const ids = [...new Set([group.light, group.dark])].filter(id => owns(draft.themes, id));
  const remaining = Object.fromEntries(Object.entries(themes()).filter(([id]) => !ids.includes(id)));
  const replace = MODES.filter(mode => ids.includes(draft.pair[mode]) || ids.includes(data.activePair?.[mode]));
  const content = element('div');
  content.append(element('p', '', `从皮肤库删除「${groupTitle(group)}」？`));
  const selectors = {};
  for (const mode of replace) {
    const label = element('label', 'field', `选择替代的${MODE_NAME[mode]}皮肤`);
    const select = element('select');
    select.required = true;
    select.add(new Option('请选择', ''));
    select.add(new Option('沿用输入法默认', '@default'));
    if (platform === 'squirrel') select.add(new Option('系统原生主题', 'native'));
    for (const [id, theme] of Object.entries(remaining)) select.add(new Option(theme.name || id, id));
    selectors[mode] = select;
    label.append(select);
    content.append(label);
  }
  openDialog('删除皮肤', content, '删除', () => {
    for (const [mode, select] of Object.entries(selectors)) draft.pair[mode] = select.value === '@default' ? '' : select.value;
    for (const id of ids) {
      delete draft.themes[id];
      if (!draft.removed.includes(id)) draft.removed.push(id);
    }
    selected = Object.keys(remaining)[0] ?? '';
    change();
    render();
  });
});

$('import').addEventListener('change', event => action(async () => {
  const file = event.target.files[0];
  event.target.value = '';
  if (!file) return;
  if (drawerOpen) setDrawerOpen(false, false);
  if (file.size > 4 * 1024 * 1024) throw new Error('请选择 4 MB 以内的 YAML。');
  const inferred = ['squirrel', 'weasel'].find(name => file.name.startsWith(name));
  if (inferred && inferred !== platform) throw new Error(`这份配置属于${LABELS[inferred]}。请先切换到对应平台。`);
  const parsed = await request('import', { source: await file.text() });
  const content = element('div');
  content.append(element('p', '', `从「${file.name}」找到 ${Object.keys(parsed.themes).length} 个皮肤。同标识会另存为副本。`));
  if (parsed.dependencies) content.append(element('p', 'muted', '此文件引用了其他 YAML。这里只导入文件中可读取的皮肤。'));
  const list = element('div', 'sync-list');
  for (const [id, theme] of Object.entries(parsed.themes)) {
    const item = element('label', 'check');
    const check = element('input');
    check.type = 'checkbox';
    check.checked = true;
    check.value = id;
    item.append(check, element('span', '', theme.name || id));
    list.append(item);
  }
  content.append(list);
  openDialog('导入皮肤', content, '添加到皮肤库', () => {
    const ids = [...list.querySelectorAll('input:checked')].map(input => input.value);
    if (!ids.length) throw new Error('请至少选择一个皮肤。');
    const current = themes();
    const rewrite = new Map();
    // Give both members of an imported pair the same new stem when either ID collides.
    for (const id of ids) {
      if (rewrite.has(id)) continue;
      const group = groupOf(id, parsed.themes);
      if (group.paired && ids.includes(group.light) && ids.includes(group.dark)) {
        let stem = group.light.slice(0, -6);
        if (owns(current, group.light) || owns(current, group.dark)) {
          const original = stem;
          for (let i = 2; owns(current, stem + '_light') || owns(current, stem + '_dark'); i++) stem = original + '_' + i;
        }
        for (const mode of MODES) {
          const target = stem + '_' + mode;
          rewrite.set(group[mode], target);
          current[target] = parsed.themes[group[mode]];
        }
      } else {
        const target = owns(current, id) ? availableId(id, current) : id;
        rewrite.set(id, target);
        current[target] = parsed.themes[id];
      }
    }
    for (const [from, to] of rewrite) draft.themes[to] = readOnly(parsed.themes[from]);
    selected = groupOf(rewrite.get(ids[0])).id;
    change();
    render();
    message(`已导入 ${ids.length} 个皮肤。可直接预览或保存。`);
  });
}));

$('save').addEventListener('click', () => action(async () => {
  await save();
  message('草稿已保存。');
}, '正在保存草稿…'));
$('deploy').addEventListener('click', () => action(async () => {
  await save();
  const result = await request('deploy', { revision: data.revision });
  adopt(result.state);
  message(result.message);
}, '正在备份配置并部署。完成后会核对输入法生成的配置…'));
$('export').addEventListener('click', () => {
  if (drawerOpen) setDrawerOpen(false, false);
  return action(() => download());
});
$('export-skin').addEventListener('click', () => action(() => {
  const group = groupOf(selected);
  return download([...new Set([group.light, group.dark])]);
}));
$('refresh').addEventListener('click', () => {
  openDialog('重读本机配置', element('p', '', '从当前输入法配置重新建立皮肤库。这会替换工作台里的草稿，可以先导出保留。'),
    '重新读取', async () => {
      adopt(await request('read-local', {}), false);
      message('已重新载入本机配置。');
    });
});
$('restore').addEventListener('click', () => {
  openDialog('恢复上次备份', element('p', '', '写回本机上次部署前的配置，然后重新部署。'), '恢复', async () => {
    await save();
    const result = await request('restore', {});
    adopt(result.state);
    message(result.message);
  });
});
$('sync').addEventListener('click', () => action(async () => {
  await save();
  const plan = await request('sync');
  const content = element('div');
  const list = element('div', 'sync-list');
  if (!plan.changes.length && !plan.pair.length && !plan.appearance?.length) {
    message('皮肤库与项目之间没有可同步的改动。');
    return;
  }
  content.append(element('p', 'muted', '勾选要写回项目的内容。展开差异，可查看项目当前值和同步后的值。'));
  plan.changes.forEach(item => list.append(syncItem(item, 'theme')));
  plan.pair.forEach(item => list.append(syncItem(item, 'mode')));
  plan.appearance?.forEach(item => list.append(syncItem(item, 'appearance')));
  content.append(list);
  openDialog('同步到项目', content, '同步选中项', async () => {
    const checked = type => [...list.querySelectorAll(`[name="${type}"]:checked`)].map(input => input.value);
    const result = await request('sync', {
      revision: plan.revision, draftRevision: plan.draftRevision,
      selected: checked('theme'), modes: checked('mode'), appearance: checked('appearance')
    });
    adopt(result.state);
    message(result.message);
  });
}));

$('dialog-close').addEventListener('click', () => $('dialog').close());
$('dialog-cancel').addEventListener('click', () => $('dialog').close());
$('dialog-form').addEventListener('submit', async event => {
  event.preventDefault();
  $('dialog-submit').disabled = true;
  $('dialog-close').disabled = $('dialog-cancel').disabled = true;
  $('dialog-error').textContent = '';
  try {
    await submitDialog();
    $('dialog').close();
  } catch (error) { $('dialog-error').textContent = error.message; }
  finally {
    $('dialog-submit').disabled = false;
    $('dialog-close').disabled = $('dialog-cancel').disabled = false;
  }
});
$('dialog').addEventListener('cancel', event => {
  if ($('dialog-submit').disabled) event.preventDefault();
});

$('drawer-trigger').addEventListener('click', () => setDrawerOpen(!drawerOpen));
$('drawer-close').addEventListener('click', () => setDrawerOpen(false));
$('drawer-backdrop').addEventListener('click', () => setDrawerOpen(false));
document.querySelectorAll('[data-wb-theme]').forEach(button => {
  button.addEventListener('click', () => applyWorkbenchTheme(button.dataset.wbTheme));
});
darkMedia.addEventListener('change', () => {
  if (document.documentElement.dataset.themePref === 'auto') applyWorkbenchTheme('auto');
});
window.addEventListener('keydown', event => {
  if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') {
    if (!$('dialog').open && !$('drawer-trigger').disabled) {
      event.preventDefault();
      setDrawerOpen(!drawerOpen);
    }
  } else if (event.key === 'Escape' && drawerOpen && !$('dialog').open) {
    event.preventDefault();
    setDrawerOpen(false);
  }
});
applyWorkbenchTheme((() => { try { return localStorage.getItem(THEME_STORAGE_KEY) || 'light'; } catch { return 'light'; } })());

window.addEventListener('beforeunload', event => {
  if (dirty) event.preventDefault();
});

action(async () => {
  let first = await request('state');
  if (first.currentPlatform && first.currentPlatform !== first.platform) {
    platform = first.currentPlatform;
    first = await request('state');
  }
  adopt(first, false);
  message('已打开皮肤库。');
});
