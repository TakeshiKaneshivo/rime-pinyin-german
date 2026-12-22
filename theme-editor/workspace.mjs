import { createHash, randomUUID } from 'node:crypto';
import { constants } from 'node:fs';
import { copyFile, mkdir, mkdtemp, readdir, readFile, realpath, rename, rm, stat, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { setTimeout as sleep } from 'node:timers/promises';
import { isDeepStrictEqual } from 'node:util';
import { apply, diffThemes, entries, FILES, inspect, isRecord, matchesCompiled, MODES, own, validId, validatePair } from './config.mjs';

const NAMES = { squirrel: '鼠须管', weasel: '小狼毫' };
const WEASEL_LAYOUT = new Set([
  'font_face', 'font_point', 'label_font_point', 'layout/type', 'layout/corner_radius',
  'layout/round_corner', 'layout/margin_x', 'layout/margin_y', 'layout/candidate_spacing'
]);
const stamp = source => createHash('sha256').update(source ?? '\u0000').digest('hex');
const fingerprint = value => stamp(JSON.stringify(value));
const empty = () => inspect('');

export async function migrateWorkspace(previousDir, stateDir) {
  const previous = await readdir(previousDir, { withFileTypes: true }).catch(error => {
    if (error.code !== 'ENOENT') throw error;
    return null;
  });
  if (!previous) return null;

  await mkdir(stateDir, { recursive: true });
  const supported = new Set(Object.keys(FILES).flatMap(platform => [`${platform}.json`, `${platform}.backup.json`]));
  for (const file of previous) {
    if (!file.isFile() || !supported.has(file.name)) continue;
    try {
      await copyFile(path.join(previousDir, file.name), path.join(stateDir, file.name), constants.COPYFILE_EXCL);
    } catch (error) {
      if (error.code !== 'EEXIST') throw error;
    }
  }

  // Keep the old directory intact in case some entries collided with the new workspace.
  const archive = await mkdtemp(path.join(stateDir, 'legacy-'));
  const archivedWorkspace = path.join(archive, 'workspace');
  await rename(previousDir, archivedWorkspace);
  return archivedWorkspace;
}

export class WorkspaceError extends Error {
  constructor(message, status = 400) {
    super(message);
    this.status = status;
  }
}

async function read(filename) {
  if (!filename) return null;
  try {
    return await readFile(filename, 'utf8');
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
    return null;
  }
}

async function atomicWrite(filename, content, expected) {
  const resolved = await realpath(filename).catch(error => {
    if (error.code !== 'ENOENT') throw error;
    return filename;
  });
  await mkdir(path.dirname(resolved), { recursive: true });
  const mode = (await stat(resolved).catch(error => {
    if (error.code !== 'ENOENT') throw error;
    return null;
  }))?.mode ?? 0o600;
  const temp = path.join(path.dirname(resolved), `.rime-theme-${randomUUID()}.tmp`);
  try {
    if (content !== null) await writeFile(temp, content, { flag: 'wx', mode });
    if (expected !== undefined && await read(resolved) !== expected) {
      throw new WorkspaceError('配置刚被其他程序修改。请重新读取后再操作。', 409);
    }
    if (content === null) await rm(resolved, { force: true });
    else await rename(temp, resolved);
  } finally {
    if (content !== null) await rm(temp, { force: true });
  }
}

function readDraft(raw) {
  if (!isRecord(raw) || !isRecord(raw.themes) || !isRecord(raw.pair) || !Array.isArray(raw.removed) ||
      raw.removed.some(id => !validId(id))) throw new WorkspaceError('皮肤库数据格式有误。');
  const themes = Object.fromEntries(entries(raw.themes).map(([id, fields]) => {
    if (!validId(id) || !isRecord(fields)) throw new WorkspaceError(`皮肤标识或属性无效：${id}`);
    return [id, fields];
  }));
  const pair = Object.fromEntries(MODES.map(mode => {
    const id = raw.pair[mode] ?? '';
    if (id !== '' && !validId(id)) throw new WorkspaceError(`无效的皮肤标识：${id}`);
    return [mode, id];
  }));
  const appearance = Object.fromEntries(entries(raw.appearance).map(([key, value]) => {
    if (!WEASEL_LAYOUT.has(key) ||
        (!Number.isFinite(value) && (typeof value !== 'string' || value.length > 200))) {
      throw new WorkspaceError(`无效的小狼毫布局值：${key}`);
    }
    return [key, value];
  }));
  return { themes, pair, appearance, removed: [...new Set(raw.removed)].filter(id => !own(themes, id)) };
}

function selectedPair(pair, list) {
  return Object.fromEntries(MODES.filter(mode => list.includes(mode)).map(mode => [mode, pair[mode]]));
}

function differingPair(from, to) {
  return MODES.filter(mode => from[mode] !== to[mode]).map(mode => ({ mode, before: from[mode], after: to[mode] }));
}

function afterThemes(themes, changes) {
  const merged = { ...themes };
  for (const { id, after } of changes) {
    if (after) merged[id] = after;
    else delete merged[id];
  }
  return merged;
}

function readStateEntry(raw) {
  if (!raw) return null;
  const saved = JSON.parse(raw);
  return { ...saved, ...readDraft(saved) };
}

export function createWorkspace({ projectDir, stateDir, runtime, verificationMs = 25000 }) {
  const inFlight = new Set();

  function file(platform) {
    if (!own(FILES, platform)) throw new WorkspaceError('未知的输入法平台。');
    return path.join(projectDir, FILES[platform]);
  }

  const statePath = platform => path.join(stateDir, `${platform}.json`);
  const backupPath = platform => path.join(stateDir, `${platform}.backup.json`);

  async function exclusive(platform, task) {
    if (inFlight.has(platform)) throw new WorkspaceError('此平台已有操作在进行。', 409);
    inFlight.add(platform);
    try { return await task(); }
    finally { inFlight.delete(platform); }
  }

  async function inputs(platform) {
    const localRuntime = runtime?.platform === platform ? runtime : null;
    const [projectSource, localSource, saved, compiledSource, userBaseSource, sharedSource, backup] = await Promise.all([
      read(file(platform)), read(localRuntime?.custom), read(statePath(platform)), read(localRuntime?.compiled),
      read(localRuntime?.userBase), read(localRuntime?.shared), read(backupPath(platform))
    ]);
    if (projectSource === null) throw new WorkspaceError('找不到项目皮肤配置文件。', 404);

    const project = inspect(projectSource);
    const local = localSource === null ? empty() : inspect(localSource);
    const compiled = compiledSource === null ? empty() : inspect(compiledSource);
    const installationBase = sharedSource === null ? empty() : inspect(sharedSource);
    const userBase = userBaseSource === null ? empty() : inspect(userBaseSource);
    const baseThemes = { ...installationBase.themes, ...userBase.themes };
    const basePair = {
      light: own(userBase.style, 'color_scheme') ? userBase.pair.light : installationBase.pair.light,
      dark: own(userBase.style, 'color_scheme_dark') ? userBase.pair.dark : installationBase.pair.dark
    };
    const source = localSource !== null ? local : project;
    const fromLocal = localSource !== null;
    const draft = readStateEntry(saved) ?? {
      themes: source.themes,
      pair: {
        light: source.pair.light || (fromLocal ? compiled.pair.light : ''),
        dark: source.pair.dark || (fromLocal ? compiled.pair.dark : '')
      },
      removed: [],
      baseline: local.themes,
      appearanceBaseline: local.style,
      deployedDeletes: []
    };
    return { projectSource, project, localSource, local, compiled, baseThemes, basePair, draft, saved, localRuntime, backup, fromLocal };
  }

  async function state(platform) {
    const data = await inputs(platform);
    const { draft, project, local, compiled, baseThemes, localRuntime, backup, fromLocal } = data;
    const runnable = Boolean(localRuntime?.installed);
    const inherited = Object.fromEntries(entries(baseThemes).filter(([id]) => !own(draft.themes, id)));
    return {
      platform, currentPlatform: runtime?.platform ?? null, label: NAMES[platform], runnable,
      localPath: localRuntime?.custom ?? null, canRestore: Boolean(backup) && runnable,
      draft: readDraft(draft), revision: fingerprint(draft),
      source: data.saved ? 'draft' : fromLocal ? 'local' : 'project',
      activePair: runnable ? { light: compiled.pair.light || local.pair.light, dark: compiled.pair.dark || local.pair.dark } : null,
      inherited,
      style: { ...project.style, ...compiled.style, ...local.style }
    };
  }

  async function save(platform, raw, revision) {
    return exclusive(platform, async () => {
      const data = await inputs(platform);
      if (revision !== fingerprint(data.draft)) throw new WorkspaceError('皮肤库刚有更新。请重新载入页面后再保存。', 409);
      const values = readDraft(raw);
      if (platform !== 'weasel' && Object.keys(values.appearance).length) throw new WorkspaceError('共用布局只适用于小狼毫。');
      const draft = { ...values, baseline: data.draft.baseline,
        appearanceBaseline: data.draft.appearanceBaseline ?? data.local.style,
        deployedDeletes: data.draft.deployedDeletes };
      await atomicWrite(statePath(platform), JSON.stringify(draft, null, 2) + '\n', data.saved);
      return state(platform);
    });
  }

  async function reloadWorkspace(platform) {
    return exclusive(platform, async () => {
      const data = await inputs(platform);
      if (data.localSource === null) throw new WorkspaceError('当前没有可载入的本机皮肤配置。');
      const draft = {
        themes: data.local.themes,
        pair: { light: data.local.pair.light || data.compiled.pair.light, dark: data.local.pair.dark || data.compiled.pair.dark },
        removed: [], baseline: data.local.themes, appearanceBaseline: data.local.style, deployedDeletes: []
      };
      await atomicWrite(statePath(platform), JSON.stringify(draft, null, 2) + '\n', data.saved);
      return state(platform);
    });
  }

  async function verify(runtimeInfo, changes, pair, baseThemes, appearance = {}) {
    const deadline = Date.now() + verificationMs;
    do {
      const source = await read(runtimeInfo.compiled);
      if (source) {
        try {
          if (matchesCompiled(inspect(source), changes, pair, baseThemes, appearance)) return;
        } catch {
          // The native deployer may still be writing its output.
        }
      }
      await sleep(250);
    } while (Date.now() < deadline);
    throw new WorkspaceError('未能从输入法生成的配置验证这些皮肤改动。', 422);
  }

  async function deploy(platform, revision) {
    return exclusive(platform, async () => {
      const data = await inputs(platform);
      const { draft, local, localSource, localRuntime, baseThemes, basePair } = data;
      if (!localRuntime?.installed) throw new WorkspaceError('当前电脑没有可部署的对应输入法。');
      if (fingerprint(draft) !== revision) throw new WorkspaceError('皮肤库刚有更新，请先重新载入。', 409);
      const changes = diffThemes(draft.baseline, draft.themes, draft.removed).filter(change => {
        const current = own(local.themes, change.id) ? local.themes[change.id] : null;
        if (isDeepStrictEqual(current, change.after)) return false;
        if (!isDeepStrictEqual(current, change.before)) {
          throw new WorkspaceError(`本机皮肤「${change.id}」在编辑期间有更新。请先导出草稿，再重新载入本机配置合并改动。`, 409);
        }
        return true;
      });
      const pair = draft.pair;
      validatePair(pair, afterThemes(local.themes, changes), baseThemes);
      const appearance = draft.appearance ?? {};
      for (const [key, value] of entries(appearance)) {
        if (!isDeepStrictEqual(local.style[key], value) &&
            !isDeepStrictEqual(local.style[key], draft.appearanceBaseline?.[key])) {
          throw new WorkspaceError(`本机共用布局「${key}」在编辑期间有更新。请重新载入本机配置。`, 409);
        }
      }
      const output = apply(localSource ?? '', { changes, pair, appearance });
      const verificationPair = { light: pair.light || basePair.light, dark: pair.dark || basePair.dark };
      if (output === localSource) {
        if (!matchesCompiled(data.compiled, changes, verificationPair, baseThemes, appearance)) {
          await localRuntime.reload();
          await verify(localRuntime, changes, verificationPair, baseThemes, appearance);
        }
        return { message: '当前皮肤配置已生效。', state: await state(platform) };
      }

      const previousBackup = data.backup;
      const backup = JSON.stringify({ source: localSource, applied: stamp(output),
        appearance: Object.fromEntries(Object.keys(appearance).filter(key => own(data.compiled.style, key))
          .map(key => [key, data.compiled.style[key]])) });
      await atomicWrite(backupPath(platform), backup, previousBackup);
      try {
        await atomicWrite(localRuntime.custom, output, localSource);
      } catch (error) {
        await atomicWrite(backupPath(platform), previousBackup, backup);
        throw error;
      }
      try {
        await localRuntime.reload();
        await verify(localRuntime, changes, verificationPair, baseThemes, appearance);
      } catch (error) {
        try {
          await atomicWrite(localRuntime.custom, localSource, output);
          await localRuntime.reload();
          await atomicWrite(backupPath(platform), previousBackup, backup);
        } catch {
          throw new WorkspaceError(`部署失败，自动恢复未确认。请检查本机配置或使用恢复备份。\n${error.message}`, 422);
        }
        throw new WorkspaceError(`部署失败，已还原原配置并请求重载。\n${error.message}`, 422);
      }
      const next = {
        ...draft, baseline: draft.themes, appearanceBaseline: { ...draft.appearanceBaseline, ...appearance },
        deployedDeletes: [...new Set([...draft.deployedDeletes, ...draft.removed])]
      };
      await atomicWrite(statePath(platform), JSON.stringify(next, null, 2) + '\n', data.saved);
      return { message: '已部署，并在输入法生成的配置中核对新皮肤。', state: await state(platform) };
    });
  }

  async function restore(platform) {
    return exclusive(platform, async () => {
      const data = await inputs(platform);
      const { localRuntime, localSource, backup, local, baseThemes } = data;
      if (!backup || !localRuntime?.installed) throw new WorkspaceError('未找到可恢复的本机备份。');
      const saved = JSON.parse(backup);
      if (stamp(localSource) !== saved.applied) throw new WorkspaceError('备份之后本机配置又发生了修改。请先备份现有文件再手动恢复。', 409);
      const previous = saved.source === null ? empty() : inspect(saved.source);
      const changes = diffThemes(local.themes, previous.themes, Object.keys(local.themes));
      const pair = { light: previous.pair.light || data.basePair.light, dark: previous.pair.dark || data.basePair.dark };
      await atomicWrite(localRuntime.custom, saved.source, localSource);
      try {
        await localRuntime.reload();
        await verify(localRuntime, changes, pair, baseThemes, saved.appearance);
      } catch (error) {
        throw new WorkspaceError(`备份已写回，输入法重载结果尚未确认。\n${error.message}`, 422);
      }
      const next = { ...data.draft, baseline: previous.themes, appearanceBaseline: previous.style };
      const previousAppearance = Object.fromEntries(Object.keys(saved.appearance ?? {})
        .filter(key => own(data.compiled.style, key)).map(key => [key, data.compiled.style[key]]));
      await atomicWrite(backupPath(platform), JSON.stringify({ source: localSource, applied: stamp(saved.source), appearance: previousAppearance }), backup);
      await atomicWrite(statePath(platform), JSON.stringify(next, null, 2) + '\n', data.saved);
      return { message: '已恢复上次部署前的皮肤配置。', state: await state(platform) };
    });
  }

  function syncPreview(data) {
    const { draft, project, projectSource } = data;
    const removed = [...new Set([...draft.removed, ...(draft.deployedDeletes ?? [])])];
    return {
      revision: stamp(projectSource),
      draftRevision: fingerprint(draft),
      changes: diffThemes(project.themes, draft.themes, removed),
      pair: differingPair(project.pair, draft.pair),
      appearance: entries(draft.appearance).filter(([key, value]) => !isDeepStrictEqual(project.style[key], value))
        .map(([key, value]) => ({ key, before: project.style[key], after: value }))
    };
  }

  async function previewSync(platform) {
    return syncPreview(await inputs(platform));
  }

  async function sync(platform, { revision, draftRevision, selected, modes, appearance = [] }) {
    return exclusive(platform, async () => {
      if (!Array.isArray(selected) || selected.some(id => !validId(id)) ||
          !Array.isArray(modes) || modes.some(mode => !MODES.includes(mode)) || !Array.isArray(appearance) ||
          appearance.some(key => !WEASEL_LAYOUT.has(key))) throw new WorkspaceError('同步选择无效。');
      const data = await inputs(platform);
      const preview = syncPreview(data);
      if (revision !== preview.revision || draftRevision !== preview.draftRevision) {
        throw new WorkspaceError('项目配置或皮肤库刚被修改，请重新查看差异。', 409);
      }
      const changes = preview.changes.filter(change => selected.includes(change.id));
      const pair = selectedPair(data.draft.pair, modes.filter(mode => preview.pair.some(p => p.mode === mode)));
      const layout = Object.fromEntries(preview.appearance.filter(({ key }) => appearance.includes(key))
        .map(({ key, after }) => [key, after]));
      if (!changes.length && !Object.keys(pair).length && !Object.keys(layout).length) throw new WorkspaceError('请勾选要同步的改动。');
      validatePair({ ...data.project.pair, ...pair },
        afterThemes(data.project.themes, changes), data.baseThemes);
      const output = apply(data.projectSource, { changes, pair, appearance: layout });
      await atomicWrite(file(platform), output, data.projectSource);
      return { message: `已把选中的皮肤变更写入 ${FILES[platform]}。`, state: await state(platform) };
    });
  }

  async function exportConfig(platform, ids) {
    const { draft, projectSource, localSource, baseThemes } = await inputs(platform);
    const themes = ids ? Object.fromEntries(ids.map(id => {
      if (!validId(id) || (!own(draft.themes, id) && !own(baseThemes, id))) throw new WorkspaceError(`找不到皮肤：${id}`);
      return [id, draft.themes[id] ?? baseThemes[id]];
    })) : draft.themes;
    const pair = ids ? selectedPair(draft.pair, MODES.filter(mode => own(themes, draft.pair[mode]))) : draft.pair;
    const source = ids ? '' : localSource ?? projectSource;
    return apply(source, { changes: diffThemes(inspect(source).themes, themes, ids ? [] : draft.removed),
      pair, appearance: ids ? {} : draft.appearance });
  }

  return { state, save, reloadWorkspace, deploy, restore, previewSync, sync, exportConfig };
}
