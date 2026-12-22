import { execFile } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdir, mkdtemp, readFile, rename, rm, rmdir, stat, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { promisify, TextDecoder } from 'node:util';

const packName = 'rime_ice_local_words';
const packFile = `${packName}.dict.yaml`;
const manifestUrl = 'https://raw.githubusercontent.com/TakeshiKaneshivo/rime-pinyin-german/squirrel-weasel/config/word-pack/manifest.json';
const versionPattern = /^\d{4}-\d{2}-\d{2}\.\d{2}$/;
const decode = new TextDecoder('utf-8', { fatal: true });
const run = promisify(execFile);

function digest(bytes) {
  return createHash('sha256').update(bytes).digest('hex');
}

async function readIfPresent(path) {
  try {
    return await readFile(path);
  } catch (error) {
    if (error.code === 'ENOENT') return null;
    throw error;
  }
}

async function download(url, limit, request) {
  const response = await request(url, {
    redirect: 'error',
    signal: AbortSignal.timeout(20_000),
  });
  if (!response.ok) {
    await response.body?.cancel();
    throw new Error(`下载失败（HTTP ${response.status}）。`);
  }

  const chunks = [];
  let size = 0;
  for await (const chunk of response.body) {
    size += chunk.byteLength;
    if (size > limit) throw new Error('下载的词库文件超过大小限制。');
    chunks.push(chunk);
  }
  return Buffer.concat(chunks, size);
}

export async function downloadWordPack(sourceUrl, request = fetch) {
  const url = new URL(sourceUrl);
  if (url.protocol !== 'https:') throw new Error('词库更新地址须使用 HTTPS。');
  const manifest = JSON.parse(decode.decode(await download(url, 4096, request)));
  if (!versionPattern.test(manifest?.version) || !/^[a-f\d]{64}$/.test(manifest?.sha256)) {
    throw new Error('词库版本清单无效。');
  }
  const bytes = await download(new URL(packFile, url), 512 * 1024, request);
  if (digest(bytes) !== manifest.sha256) throw new Error('词库与版本清单的校验值不符。');
  return { version: manifest.version, bytes };
}

function validateDictionary(bytes, version, syllables) {
  const lines = decode.decode(bytes).replace(/\r\n/g, '\n').split('\n')
    .filter(line => line && !line.startsWith('#'));
  const header = ['---', `name: ${packName}`, `version: "${version}"`, 'sort: by_weight', '...'];
  if (!header.every((line, index) => line === lines[index]) || lines.length <= header.length) {
    throw new Error('词库名称、版本或文件头无效。');
  }

  const entries = new Set();
  for (const line of lines.slice(header.length)) {
    const [word, code, weight, extra] = line.split('\t');
    if (!/^\p{Script=Han}{2,24}$/u.test(word) || !code || !/^[1-9]\d{0,3}$/.test(weight ?? '') || extra !== undefined) {
      throw new Error('词库条目格式无效。');
    }
    const parts = code.split(' ');
    if (parts.length !== [...word].length || !parts.every(part => syllables.has(part))) {
      throw new Error(`词库条目的拼音无效：${word}。`);
    }
    const key = `${word}\t${code}`;
    if (entries.has(key)) throw new Error(`词库条目重复：${word}。`);
    entries.add(key);
  }
}

export async function installWordPack(userDir, pack, deploy) {
  const active = join(userDir, packFile);
  const compiled = join(userDir, 'build', `${packName}.table.bin`);
  const schema = await readIfPresent(join(userDir, 'build', 'rime_ice.schema.yaml'));
  if (!schema?.includes(packName)) {
    throw new Error('请先选 [2] 同步配置，确认已部署支持独立词库的雾凇方案。');
  }

  const characters = await readFile(join(userDir, 'cn_dicts', '8105.dict.yaml'), 'utf8');
  const syllables = new Set(
    Array.from(characters.matchAll(/^\p{Script=Han}\t([a-z]+)\t/gmu), match => match[1]),
  );
  validateDictionary(pack.bytes, pack.version, syllables);

  // 与双端的全量同步共用锁，避免同时部署或互相回退。
  const lock = `${active}.lock`;
  try {
    await mkdir(lock);
  } catch (error) {
    if (error.code === 'EEXIST') throw new Error('中文词库正在同步或更新，请稍后再试。');
    throw error;
  }

  let temporary;
  let replaced = false;
  let preserveBackup = false;
  let previous;
  let previousBuild;
  try {
    previous = await readIfPresent(active);
    previousBuild = await readIfPresent(compiled);
    const installedVersion = previous?.toString('utf8').match(/^version: "(.*?)"\r?$/m)?.[1];
    if (installedVersion > pack.version) return 'newer';
    const identical = previous?.equals(pack.bytes);
    if (identical && previousBuild?.length) {
      const [sourceInfo, compiledInfo] = await Promise.all([stat(active), stat(compiled)]);
      if (compiledInfo.mtimeMs >= sourceInfo.mtimeMs) return 'current';
    }

    // 暂存文件与目标在同一个文件系统，以便一次替换。
    temporary = await mkdtemp(join(userDir, '.word-pack-'));
    const staged = join(temporary, packFile);
    await writeFile(staged, pack.bytes);
    if (previous) await writeFile(join(temporary, 'previous.dict.yaml'), previous);
    await rename(staged, active);
    replaced = true;

    await deploy();
    const built = await readIfPresent(compiled);
    if (!built?.length || (!identical && previousBuild?.equals(built))) {
      throw new Error('部署后未检测到新版本的词库产物。');
    }
    return 'updated';
  } catch (error) {
    if (!replaced) throw error;
    try {
      if (previous) {
        await rename(join(temporary, 'previous.dict.yaml'), active);
        await deploy();
        if (previousBuild && !(await readIfPresent(compiled))?.equals(previousBuild)) {
          throw new Error('旧版缓存未恢复。');
        }
      } else {
        await rm(active, { force: true });
        if (previousBuild) {
          const oldBuild = join(temporary, 'previous.table.bin');
          await writeFile(oldBuild, previousBuild);
          await rename(oldBuild, compiled);
        } else {
          await rm(compiled, { force: true });
        }
        await deploy();
      }
    } catch (rollbackError) {
      preserveBackup = true;
      throw new Error(`更新失败：${error.message}。回退失败：${rollbackError.message}。备份目录：${temporary}`);
    }
    throw new Error(`更新失败，已回退：${error.message}`);
  } finally {
    try {
      if (temporary && !preserveBackup) await rm(temporary, { recursive: true, force: true });
    } finally {
      await rmdir(lock);
    }
  }
}

async function main([userDir, deployer, ...deployArgs]) {
  if (!userDir || !deployer) throw new Error('请从配置助手选择 [3] 更新中文词库。');
  if (Number(process.versions.node.split('.')[0]) < 20) {
    throw new Error('联网更新需要 Node.js 20 或更新版本。');
  }
  const pack = await downloadWordPack(process.env.RIME_WORD_PACK_MANIFEST || manifestUrl);
  const result = await installWordPack(userDir, pack, async () => {
    await run(deployer, deployArgs, { windowsHide: true });
  });
  const message = {
    updated: `中文词库已更新到 ${pack.version}。`,
    current: `中文词库已是 ${pack.version}。`,
    newer: '本地词库版本更新，已保留本地版本。',
  };
  console.log(message[result]);
  // 助手将 10 映射为成功，且跳过重启输入法。
  if (result !== 'updated') process.exitCode = 10;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main(process.argv.slice(2)).catch(error => {
    console.error(`[词库更新] ${error.message}`);
    process.exitCode = 1;
  });
}
