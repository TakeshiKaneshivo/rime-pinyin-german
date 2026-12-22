import assert from 'node:assert/strict';
import { mkdtemp, mkdir, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { Readable } from 'node:stream';
import test from 'node:test';
import { apply, FILES, inspect } from './config.mjs';
import { discover } from './platform.mjs';
import { createThemeServer } from './server.mjs';
import { createWorkspace, migrateWorkspace } from './workspace.mjs';

const SOURCE = `# User settings
patch:
  app_options/+:
    com.example.editor:
      ascii_mode: true
  style/+:
    color_scheme: original_light
    color_scheme_dark: original_dark
    font_point: 15
  style/layout/+:
    margin_x: 6
  preset_color_schemes/+:
    original_light:
      name: Original light
      back_color: 0x00ffffff # transparent
      unrelated: keep
    original_dark:
      name: Original dark
      back_color: 0x002a1b15
    deprecated:
      name: Legacy skin
      back_color: 0xff111111
`;

test('moves legacy drafts and backups into the subdirectory without overwriting newer data', async t => {
  const root = await mkdtemp(path.join(tmpdir(), 'rime-theme-migration-'));
  t.after(() => rm(root, { recursive: true, force: true }));
  const previous = path.join(root, '.rime-theme-workspace');
  const state = path.join(root, 'theme-editor', '.workspace');
  await Promise.all([mkdir(previous), mkdir(state, { recursive: true })]);
  await Promise.all([
    writeFile(path.join(previous, 'squirrel.json'), 'old draft'),
    writeFile(path.join(previous, 'weasel.json'), 'Windows draft'),
    writeFile(path.join(previous, 'squirrel.backup.json'), 'original backup'),
    writeFile(path.join(state, 'squirrel.json'), 'current draft')
  ]);
  const archive = await migrateWorkspace(previous, state);
  assert.equal(await readFile(path.join(state, 'squirrel.json'), 'utf8'), 'current draft');
  assert.equal(await readFile(path.join(state, 'weasel.json'), 'utf8'), 'Windows draft');
  assert.equal(await readFile(path.join(state, 'squirrel.backup.json'), 'utf8'), 'original backup');
  assert.equal(await readFile(path.join(archive, 'squirrel.json'), 'utf8'), 'old draft');
  await assert.rejects(readFile(path.join(previous, 'squirrel.json'), 'utf8'), { code: 'ENOENT' });
  assert.equal(await migrateWorkspace(previous, state), null);
});

test('merges common patch spellings and keeps transparent hex values and unrelated fields', () => {
  const source = SOURCE + '  "preset_color_schemes/original_dark/font_point": 17.5\n';
  const before = inspect(source);
  assert.equal(before.themes.original_dark.font_point, 17.5);
  assert.equal(before.themes.original_dark.back_color, '0x002a1b15');
  assert.equal(before.style['layout/margin_x'], 6);
  const edit = { ...before.themes.original_dark, back_color: '0x00132211' };
  const output = apply(source, {
    changes: [{ id: 'original_dark', after: edit }, { id: 'deprecated', after: null }],
    appearance: { 'layout/margin_x': 8 }
  });
  const model = inspect(output);
  assert.match(output, /0x00ffffff # transparent/);
  assert.match(output, /ascii_mode: true/);
  assert.equal(model.themes.original_light.unrelated, 'keep');
  assert.deepEqual(model.themes.original_dark, edit);
  assert.equal(model.style['layout/margin_x'], 8);
  assert.ok(!Object.hasOwn(model.themes, 'deprecated'));
  assert.equal(apply(output), output);
});

test('supports standalone presets, whole-map patches and field-only overrides', () => {
  const from = `preset_color_schemes:
  one:
    name: Built-in
patch:
  "preset_color_schemes/one/back_color": 0x330117e7
  "preset_color_schemes/two":
    name: Separate
    candidate_text_color: 0xaafedcba
  "style/color_scheme": two
`;
  assert.equal(inspect(from).themes.one.back_color, '0x330117e7');
  const output = apply(from, {
    changes: [
      { id: 'one', after: null },
      { id: 'two', after: { name: 'Renamed', candidate_text_color: '0x00123456' } },
      { id: 'three', after: { name: 'New', back_color: '0x00010203' } }
    ],
    pair: { light: 'two', dark: 'three' }
  });
  const result = inspect(output);
  assert.ok(!Object.hasOwn(result.themes, 'one'));
  assert.equal(result.themes.two.candidate_text_color, '0x00123456');
  assert.equal(result.themes.three.back_color, '0x00010203');
  assert.deepEqual(result.pair, { light: 'two', dark: 'three' });
});

async function temporaryWorkspace(t, platform) {
  const base = await mkdtemp(path.join(tmpdir(), 'rime-theme-test-'));
  t.after(() => rm(base, { recursive: true, force: true }));
  const projectDir = path.join(base, 'project');
  const stateDir = path.join(base, 'state');
  const local = path.join(base, 'custom Rime folder');
  await mkdir(projectDir);
  await mkdir(local);
  const custom = path.join(local, FILES[platform]);
  const compiled = path.join(local, 'compiled.yaml');
  const project = path.join(projectDir, FILES[platform]);
  await Promise.all([writeFile(project, SOURCE), writeFile(custom, SOURCE), writeFile(compiled, SOURCE)]);
  let fail = false;
  let deployments = 0;

  const runtime = {
    platform, installed: true, custom, compiled,
    reload: async () => {
      deployments++;
      if (fail) { fail = false; return; }
      const source = await readFile(custom, 'utf8');
      await writeFile(compiled, source);
    }
  };
  return {
    project, custom, compiled, workspace: createWorkspace({ projectDir, stateDir, runtime, verificationMs: 120 }),
    failNext() { fail = true; }, deploymentCount: () => deployments
  };
}

for (const platform of Object.keys(FILES)) {
  test(`${platform}: saves drafts, deploys only to local, restores, and syncs a selected subset`, async t => {
    const { workspace, project, custom, deploymentCount } = await temporaryWorkspace(t, platform);
    const start = await workspace.state(platform);
    assert.equal(start.source, 'local');
    const draft = structuredClone(start.draft);
    draft.themes.blue_light = { name: '雾蓝', back_color: '0x00223344' };
    draft.themes.blue_dark = { name: '雾蓝 · 深色', back_color: '0xff503322' };
    draft.themes.original_dark = { ...draft.themes.original_dark, name: '调亮的原版' };
    delete draft.themes.deprecated;
    draft.removed.push('deprecated');
    draft.pair = { light: 'blue_light', dark: 'blue_dark' };
    if (platform === 'weasel') draft.appearance = { 'layout/margin_x': 9, font_point: 18 };
    const saved = await workspace.save(platform, draft, start.revision);
    await assert.rejects(workspace.save(platform, draft, start.revision), /刚有更新/);
    assert.equal(await readFile(custom, 'utf8'), SOURCE);
    assert.equal(await readFile(project, 'utf8'), SOURCE);

    await workspace.deploy(platform, saved.revision);
    assert.equal(deploymentCount(), 1);
    const installed = inspect(await readFile(custom, 'utf8'));
    assert.deepEqual(installed.pair, draft.pair);
    assert.equal(installed.themes.blue_light.back_color, '0x00223344');
    assert.ok(!Object.hasOwn(installed.themes, 'deprecated'));
    if (platform === 'weasel') assert.equal(installed.style['layout/margin_x'], 9);
    assert.equal(await readFile(project, 'utf8'), SOURCE);

    const diff = await workspace.previewSync(platform);
    assert.deepEqual(diff.changes.map(item => item.kind).sort(), ['add', 'add', 'edit', 'remove']);
    await workspace.sync(platform, { ...diff, appearance: [], modes: [], selected: ['blue_light', 'deprecated'] });
    const synced = inspect(await readFile(project, 'utf8'));
    assert.equal(synced.themes.blue_light.back_color, '0x00223344');
    assert.ok(!Object.hasOwn(synced.themes, 'blue_dark'));
    assert.equal(synced.themes.original_dark.name, 'Original dark');
    assert.equal(synced.pair.light, 'original_light');
    assert.ok(!Object.hasOwn(synced.themes, 'deprecated'));
    assert.match(await readFile(project, 'utf8'), /ascii_mode: true/);
    await assert.rejects(workspace.sync(platform, { ...diff, appearance: [], modes: [], selected: ['original_dark'] }), /刚被修改/);

    await workspace.restore(platform);
    assert.equal(await readFile(custom, 'utf8'), SOURCE);
    assert.equal(deploymentCount(), 2);
  });
}

test('restores the original file when the native deployer exits without applying the draft', async t => {
  const { workspace, project, custom, failNext, deploymentCount } = await temporaryWorkspace(t, 'weasel');
  const start = await workspace.state('weasel');
  start.draft.themes.original_light.back_color = '0x00203055';
  const saved = await workspace.save('weasel', start.draft, start.revision);
  failNext();
  await assert.rejects(workspace.deploy('weasel', saved.revision), /部署失败，已还原原配置/);
  assert.equal(await readFile(custom, 'utf8'), SOURCE);
  assert.equal(await readFile(project, 'utf8'), SOURCE);
  assert.equal(deploymentCount(), 2);
});

test('verifies that clearing a dark theme selection reaches the compiled config', async t => {
  const { workspace, custom, failNext } = await temporaryWorkspace(t, 'squirrel');
  const start = await workspace.state('squirrel');
  start.draft.pair.dark = '';
  const saved = await workspace.save('squirrel', start.draft, start.revision);
  failNext();
  await assert.rejects(workspace.deploy('squirrel', saved.revision), /部署失败，已还原原配置/);
  assert.equal(inspect(await readFile(custom, 'utf8')).pair.dark, 'original_dark');
  await workspace.deploy('squirrel', saved.revision);
  assert.equal(inspect(await readFile(custom, 'utf8')).pair.dark, '');
});

test('uses the Windows registry user directory and invokes the discovered deployer directly', async t => {
  const base = await mkdtemp(path.join(tmpdir(), 'rime-weasel-discovery-'));
  t.after(() => rm(base, { recursive: true, force: true }));
  const installation = path.join(base, 'Install with spaces');
  const userDir = path.join(base, 'Custom Rime folder');
  const exe = path.join(installation, 'WeaselDeployer.exe');
  await mkdir(installation);
  await writeFile(exe, 'fixture');
  const invoked = [];
  const run = async (command, args, options) => {
    if (args[0] === 'query') {
      if (args[3] === 'RimeUserDir') return { stdout: `    RimeUserDir\tREG_SZ\t${userDir}\r\n` };
      if (args.includes('/reg:32')) return { stdout: `    WeaselRoot    REG_SZ    ${installation}\r\n` };
      throw new Error('registry miss');
    }
    invoked.push({ command, args, options });
    return {};
  };
  const runtime = await discover({ os: 'win32', home: base, env: {}, run });
  assert.equal(runtime.custom, path.join(userDir, 'weasel.custom.yaml'));
  assert.equal(runtime.compiled, path.join(userDir, 'build', 'weasel.yaml'));
  await runtime.reload();
  assert.equal(invoked[0].command, exe);
  assert.deepEqual(invoked[0].args, ['/deploy']);
  assert.equal(invoked[0].options.cwd, installation);
});

test('refuses an overlapping local edit and retains unrelated external fields', async t => {
  const { workspace, custom } = await temporaryWorkspace(t, 'squirrel');
  const start = await workspace.state('squirrel');
  start.draft.themes.original_light.name = 'Draft rename';
  const saved = await workspace.save('squirrel', start.draft, start.revision);
  await writeFile(custom, SOURCE.replace('name: Original light', 'name: External rename'));
  await assert.rejects(workspace.deploy('squirrel', saved.revision), /在编辑期间有更新/);
  const external = SOURCE.replace('unrelated: keep', 'unrelated: another value');
  await writeFile(custom, external);
  const reset = await workspace.reloadWorkspace('squirrel');
  reset.draft.themes.original_dark.name = 'Draft dark';
  const next = await workspace.save('squirrel', reset.draft, reset.revision);
  await workspace.deploy('squirrel', next.revision);
  assert.match(await readFile(custom, 'utf8'), /unrelated: another value/);
});

test('serves the local workspace and rejects mutations from another origin', async t => {
  const { workspace } = await temporaryWorkspace(t, 'squirrel');
  const server = createThemeServer(workspace);
  const host = '127.0.0.1:4718';
  const origin = `http://${host}`;
  function issue(method, url, source, requestOrigin) {
    const req = Object.assign(Readable.from(source ? [Buffer.from(source)] : []), {
      method, url, socket: { localPort: 4718 },
      headers: { host, 'content-type': 'application/json', origin: requestOrigin }
    });
    return new Promise(resolve => {
      const res = {
        writeHead(status) { this.status = status; },
        end(body) { resolve({ status: this.status, body: body.toString() }); }
      };
      server.emit('request', req, res);
    });
  }
  assert.match((await issue('GET', '/')).body, /Rime 皮肤工作台/);
  const url = '/api/import?platform=squirrel';
  const input = JSON.stringify({ source: SOURCE });
  const blocked = await issue('POST', url, input, 'https://example.test');
  assert.equal(blocked.status, 403);
  const imported = await issue('POST', url, input, origin);
  assert.equal(imported.status, 200);
  assert.equal(JSON.parse(imported.body).themes.original_dark.back_color, '0x002a1b15');
});

test('supports preset_color_schemes/<id>/+ patches and keeps Weasel horizontal in sync with layout/type', () => {
  const source = `patch:
  style/+:
    horizontal: true
  style/layout/+:
    margin_x: 8
  "preset_color_schemes/custom_plus/+":
    name: Plus Theme
    back_color: 0x40ffffff
`;
  const parsed = inspect(source);
  assert.equal(parsed.themes.custom_plus.name, 'Plus Theme');
  assert.equal(parsed.themes.custom_plus.back_color, '0x40ffffff');

  const updated = apply(source, {
    changes: [{ id: 'custom_plus', after: { name: 'Plus Theme', back_color: '0x80ffffff', border_color: '0x20ffffff' } }],
    appearance: { 'layout/type': 'vertical' }
  });
  const model = inspect(updated);
  assert.equal(model.themes.custom_plus.back_color, '0x80ffffff');
  assert.equal(model.themes.custom_plus.border_color, '0x20ffffff');
  assert.equal(model.style['layout/type'], 'vertical');
  assert.equal(model.style.horizontal, false);
  assert.doesNotMatch(updated, /style\/layout\/type:/);

  const restored = apply(updated, {
    changes: [{ id: 'custom_plus', after: null }],
    appearance: { 'layout/type': 'horizontal' }
  });
  const after = inspect(restored);
  assert.ok(!Object.hasOwn(after.themes, 'custom_plus'));
  assert.equal(after.style['layout/type'], 'horizontal');
  assert.equal(after.style.horizontal, true);
});
