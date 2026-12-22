import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdir, mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { downloadWordPack, installWordPack } from './update-words.mjs';

const packName = 'rime_ice_local_words';
const version = '2026-12-22.02';
const manifestUrl = 'https://example.test/manifest.json';

function dictionary(packVersion, rows = '词库\tci ku\t100') {
  return Buffer.from([
    '---', 'name: ' + packName, 'version: "' + packVersion + '"',
    'sort: by_weight', '...', rows, '',
  ].join('\n'));
}

async function fixture(t, previous = dictionary('2026-12-22.01')) {
  const userDir = await mkdtemp(join(tmpdir(), 'rime-word-pack-test-'));
  t.after(() => rm(userDir, { recursive: true, force: true }));
  const source = join(userDir, packName + '.dict.yaml');
  const compiled = join(userDir, 'build', packName + '.table.bin');
  const phrases = join(userDir, 'custom_phrase.txt');
  await mkdir(join(userDir, 'build'));
  await mkdir(join(userDir, 'cn_dicts'));
  await writeFile(join(userDir, 'build', 'rime_ice.schema.yaml'), 'packs:\n  - ' + packName);
  await writeFile(join(userDir, 'cn_dicts', '8105.dict.yaml'), '词\tci\t100\n库\tku\t100\n');
  await writeFile(phrases, '个人短语');
  if (previous) {
    await writeFile(source, previous);
    await writeFile(compiled, previous);
  }
  return { userDir, source, compiled, phrases, previous };
}

test('下载后按清单核对词库内容', async () => {
  const bytes = dictionary(version);
  const sha256 = createHash('sha256').update(bytes).digest('hex');
  const request = url => {
    if (url.pathname === '/manifest.json') return Response.json({ version, sha256 });
    assert.equal(url.pathname, '/' + packName + '.dict.yaml');
    return new Response(bytes);
  };
  assert.deepEqual(await downloadWordPack(manifestUrl, request), { version, bytes });
  await assert.rejects(
    downloadWordPack(manifestUrl, url => url.pathname === '/manifest.json'
      ? Response.json({ version, sha256 })
      : new Response('截断或损坏的文件')),
    /校验值不符/,
  );
});

test('更新词库并跳过相同版本的重复部署', async t => {
  const { userDir, source, compiled, phrases } = await fixture(t);
  const pack = { version, bytes: dictionary(version) };
  let deploys = 0;
  const deploy = async () => {
    deploys++;
    await writeFile(compiled, await readFile(source));
  };
  assert.equal(await installWordPack(userDir, pack, deploy), 'updated');
  assert.equal(await installWordPack(userDir, pack, deploy), 'current');
  assert.equal(await installWordPack(userDir, {
    version: '2026-12-22.01',
    bytes: dictionary('2026-12-22.01'),
  }, deploy), 'newer');
  assert.equal(deploys, 1);
  assert.deepEqual(await readFile(source), pack.bytes);
  assert.equal(await readFile(phrases, 'utf8'), '个人短语');
});

test('拒绝未知拼音和重复条目，保留旧词库', async t => {
  const { userDir, source, previous } = await fixture(t);
  for (const rows of ['词库\tzqq ku\t100', '词库\tci ku\t100\n词库\tci ku\t50']) {
    await assert.rejects(installWordPack(userDir, { version, bytes: dictionary(version, rows) }, () => {
      assert.fail('无效词库不应部署');
    }), /拼音无效|条目重复/);
  }
  assert.deepEqual(await readFile(source), previous);
});

test('全量同步占用部署锁时跳过更新', async t => {
  const { userDir, source, previous } = await fixture(t);
  await mkdir(source + '.lock');
  await assert.rejects(installWordPack(userDir, { version, bytes: dictionary(version) }, () => {
    assert.fail('部署锁已被占用');
  }), /正在同步或更新/);
  assert.deepEqual(await readFile(source), previous);
});

test('部署没有产生新词库时恢复旧版', async t => {
  const { userDir, source, compiled, previous } = await fixture(t);
  let deploys = 0;
  await assert.rejects(installWordPack(userDir, { version, bytes: dictionary(version) }, async () => {
    deploys++;
  }), /已回退/);
  assert.equal(deploys, 2);
  assert.deepEqual(await readFile(source), previous);
  assert.deepEqual(await readFile(compiled), previous);
});

test('首次部署失败时清除残缺的词库产物', async t => {
  const { userDir, source, compiled } = await fixture(t, null);
  let deploys = 0;
  await assert.rejects(installWordPack(userDir, { version, bytes: dictionary(version) }, async () => {
    if (++deploys === 1) {
      await writeFile(compiled, '残缺缓存');
      throw new Error('部署中断');
    }
  }), /已回退/);
  assert.equal(deploys, 2);
  await assert.rejects(readFile(source), { code: 'ENOENT' });
  await assert.rejects(readFile(compiled), { code: 'ENOENT' });
});
