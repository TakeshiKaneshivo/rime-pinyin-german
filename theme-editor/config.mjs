import { isDeepStrictEqual } from 'node:util';
import { isScalar, parseDocument, Scalar } from 'yaml';

export const FILES = { squirrel: 'squirrel.custom.yaml', weasel: 'weasel.custom.yaml' };
export const MODES = ['light', 'dark'];
const SCHEME = 'preset_color_schemes';
const STYLE_KEYS = { light: 'color_scheme', dark: 'color_scheme_dark' };
const HEX = /^0x[\da-f]+$/i;

// Leading zeroes carry the alpha byte in Rime colors. Keep hex scalars as text
// while reading and emit them as hex scalars when serializing the document.
const YAML_OPTIONS = {
  customTags: tags => tags.map(tag => tag.format === 'HEX' ? {
    ...tag,
    identify: value => typeof value === 'string' && HEX.test(value),
    resolve: value => value,
    stringify: ({ value }) => value
  } : tag)
};

export const isRecord = value => value !== null && typeof value === 'object' && !Array.isArray(value);
export const own = (value, key) => Object.hasOwn(value ?? {}, key);
export const entries = value => isRecord(value) ? Object.entries(value) : [];

export function validId(id) {
  return typeof id === 'string' && id.length <= 120 &&
    /^[\p{L}\p{N}_][\p{L}\p{N}_.-]*$/u.test(id) &&
    !['__proto__', 'constructor', 'prototype'].includes(id);
}

function checkId(id) {
  if (!validId(id)) throw new Error(`无效的皮肤标识：${id}`);
}

function parse(source) {
  const document = parseDocument(source, YAML_OPTIONS);
  if (document.errors.length) throw new Error(document.errors[0].message);
  const data = document.toJS({ maxAliasCount: 50 }) ?? {};
  if (!isRecord(data)) throw new Error('YAML 顶层需要是配置映射。');
  return { document, data };
}

function read(data) {
  const themes = new Map();
  const style = new Map();
  const stylePaths = new Map();

  function addTheme(id, raw, path, field) {
    if (!validId(id) || !isRecord(raw)) return;
    const theme = themes.get(id) ?? { fields: new Map(), paths: [], fieldPaths: new Map() };
    if (field === undefined) theme.paths.push(path);
    for (const [key, value] of entries(raw)) {
      theme.fields.set(key, value);
      const locations = theme.fieldPaths.get(key) ?? [];
      locations.push(field === undefined ? [...path, key] : path);
      theme.fieldPaths.set(key, locations);
    }
    themes.set(id, theme);
  }

  function addStyle(key, value, path) {
    style.set(key, value);
    const locations = stylePaths.get(key) ?? [];
    locations.push(path);
    stylePaths.set(key, locations);
    if (key === 'layout') {
      for (const [field, item] of entries(value)) addStyle(`layout/${field}`, item, [...path, field]);
    }
  }

  function visit(layer, prefix) {
    for (const key of ['style', 'style/+']) {
      for (const [field, value] of entries(layer?.[key])) addStyle(field, value, [...prefix, key, field]);
    }
    for (const key of [SCHEME, SCHEME + '/+']) {
      for (const [id, value] of entries(layer?.[key])) addTheme(id, value, [...prefix, key, id]);
    }
    for (const [key, value] of entries(layer)) {
      if (key === 'style/layout/+') {
        for (const [field, item] of entries(value)) addStyle(`layout/${field}`, item, [...prefix, key, field]);
      } else if (/^style\/(?:layout\/)?[^/+]+$/.test(key)) {
        addStyle(key.slice(6), value, [...prefix, key]);
      }
      if (!key.startsWith(SCHEME + '/') || key === SCHEME + '/+') continue;
      const [id, field, ...rest] = key.slice(SCHEME.length + 1).split('/');
      if (rest.length) continue;
      if (!field || field === '+') addTheme(id, value, [...prefix, key]);
      else addTheme(id, { [field]: value }, [...prefix, key], field);
    }
  }

  visit(data, []);
  visit(data.patch, ['patch']);
  return { themes, style, stylePaths };
}

function unpack(source) {
  const parsed = parse(source);
  return { ...parsed, ...read(parsed.data) };
}

export function inspect(source) {
  const { data, themes, style } = unpack(source);
  const dependencies = entries(data).some(([key]) => key === '__include' || key === '__patch') ||
    entries(data.patch).some(([key]) => key === '__include' || key === '__patch');
  return {
    themes: Object.fromEntries([...themes].map(([id, theme]) => [id, Object.fromEntries(theme.fields)])),
    style: Object.fromEntries(style),
    pair: Object.fromEntries(MODES.map(mode => [
      mode, typeof style.get(STYLE_KEYS[mode]) === 'string' ? style.get(STYLE_KEYS[mode]) : ''
    ])),
    dependencies
  };
}

function set(document, path, value) {
  const previous = document.getIn(path, true);
  const node = document.createNode(value);
  if (typeof value === 'string' && HEX.test(value)) {
    node.format = 'HEX';
    node.type = Scalar.PLAIN;
  }
  if (previous) {
    node.comment = previous.comment;
    node.commentBefore = previous.commentBefore;
    node.spaceBefore = previous.spaceBefore;
  }
  // Keep the style of an existing scalar where it does not change the type.
  if (isScalar(previous) && isScalar(node) && previous.format !== 'HEX' && !node.format &&
      typeof previous.value === typeof value) node.type = previous.type;
  document.setIn(path, node);
}

function remove(document, path) {
  if (document.hasIn(path)) document.deleteIn(path);
}

function mapPath(data, key) {
  if (isRecord(data.patch?.[key + '/+'])) return ['patch', key + '/+'];
  if (isRecord(data.patch?.[key])) return ['patch', key];
  if (!own(data, 'patch') && isRecord(data[key])) return [key];
  return ['patch', key + '/+'];
}

export function apply(source, { changes = [], pair = {}, appearance = {} } = {}) {
  const config = unpack(source);
  const { document, data, themes, style, stylePaths } = config;
  let modified = false;
  for (const { id, after } of changes) {
    checkId(id);
    const prior = themes.get(id);
    const before = Object.fromEntries(prior?.fields ?? []);
    if (after === undefined || after === null) {
      if (!prior) continue;
      prior.paths.forEach(path => remove(document, path));
      for (const paths of prior.fieldPaths.values()) paths.forEach(path => remove(document, path));
      modified = true;
      continue;
    }
    if (!isRecord(after)) throw new Error(`皮肤 ${id} 需要是配置映射。`);
    if (prior && isDeepStrictEqual(before, after)) continue;

    const destination = prior?.paths.at(-1) ?? [...mapPath(data, SCHEME), id];
    for (const [key, value] of entries(before)) {
      const locations = prior.fieldPaths.get(key);
      if (!own(after, key)) locations.forEach(path => remove(document, path));
      else if (!isDeepStrictEqual(value, after[key])) set(document, locations.at(-1), after[key]);
    }
    for (const [key, value] of entries(after)) {
      if (!own(before, key)) set(document, [...destination, key], value);
    }
    if (!prior && !Object.keys(after).length) document.setIn(destination, {});
    modified = true;
  }

  for (const mode of MODES) {
    if (!own(pair, mode)) continue;
    const key = STYLE_KEYS[mode];
    const value = pair[mode];
    if (style.get(key) === value || (!style.has(key) && !value)) continue;
    const locations = stylePaths.get(key) ?? [];
    if (value) {
      checkId(value);
      set(document, locations.at(-1) ?? [...mapPath(data, 'style'), key], value);
    } else {
      locations.forEach(path => remove(document, path));
    }
    modified = true;
  }

  for (const [key, value] of entries(appearance)) {
    const syncHorizontal = key === 'layout/type' && typeof value === 'string' && stylePaths.has('horizontal');
    const nextHorizontal = syncHorizontal ? !value.startsWith('vertical') : undefined;
    const sameValue = isDeepStrictEqual(style.get(key), value);
    const sameHorizontal = !syncHorizontal || style.get('horizontal') === nextHorizontal;
    if (sameValue && sameHorizontal) continue;
    if (!sameValue) {
      let destination = stylePaths.get(key)?.at(-1);
      if (!destination) {
        if (key.startsWith('layout/')) {
          const field = key.slice(7);
          if (isRecord(data.patch?.['style/layout/+'])) destination = ['patch', 'style/layout/+', field];
          else if (isRecord(data.patch?.['style/layout'])) destination = ['patch', 'style/layout', field];
          else destination = ['patch', `style/${key}`];
        } else {
          destination = [...mapPath(data, 'style'), key];
        }
      }
      set(document, destination, value);
    }
    if (!sameHorizontal) set(document, stylePaths.get('horizontal').at(-1), nextHorizontal);
    modified = true;
  }

  if (!modified) return source;
  const output = document.toString({ lineWidth: 0 });
  inspect(output);
  return source.includes('\r\n') ? output.replace(/\n/g, '\r\n') : output;
}

export function diffThemes(before, after, deletions = []) {
  const ids = new Set([...Object.keys(after), ...deletions]);
  return [...ids].flatMap(id => {
    const from = own(before, id) ? before[id] : null;
    const to = own(after, id) ? after[id] : null;
    if (isDeepStrictEqual(from, to)) return [];
    return [{ id, before: from, after: to, kind: !from ? 'add' : !to ? 'remove' : 'edit' }];
  });
}

export function validatePair(pair, themes, inherited) {
  for (const mode of MODES) {
    const theme = pair[mode];
    if (theme && theme !== 'native' && !own(themes, theme) && !own(inherited, theme)) {
      throw new Error(`所选${mode === 'light' ? '浅色' : '深色'}皮肤不存在：${theme}。`);
    }
  }
}

export function makeImport(source) {
  const config = inspect(source);
  if (!Object.keys(config.themes).length) throw new Error(config.dependencies
    ? '配置引用了外部文件。请导入包含皮肤定义的 YAML 文件。'
    : '此 YAML 中没有找到可以导入的 Rime 皮肤。');
  return config;
}

export function matchesCompiled(compiled, changes, pair, baseThemes, appearance = {}) {
  return MODES.every(mode => !own(pair, mode) || compiled.pair[mode] === pair[mode]) &&
    entries(appearance).every(([key, value]) => isDeepStrictEqual(compiled.style[key], value)) &&
    changes.every(({id, before, after}) => {
      const actual = compiled.themes[id];
      const base = baseThemes[id] ?? {};
      if (!after && !own(baseThemes, id)) return !own(compiled.themes, id);
      if (!actual) return false;
      const expected = { ...base, ...after };
      const keys = new Set([...Object.keys(before ?? {}), ...Object.keys(after ?? {})]);
      return [...keys].every(key => isDeepStrictEqual(actual[key], expected[key]));
    });
}
