import { execFile } from 'node:child_process';
import { constants } from 'node:fs';
import { access, readdir } from 'node:fs/promises';
import { homedir } from 'node:os';
import path from 'node:path';
import { promisify } from 'node:util';
import { FILES } from './config.mjs';

const execute = promisify(execFile);

async function accessible(filename, mode = constants.F_OK) {
  try {
    await access(filename, mode);
    return true;
  } catch {
    return false;
  }
}

async function findSquirrel(home, run) {
  const apps = [
    '/Library/Input Methods/Squirrel.app',
    path.join(home, 'Library', 'Input Methods', 'Squirrel.app')
  ];
  const userDir = path.join(home, 'Library', 'Rime');
  for (const app of apps) {
    const bin = path.join(app, 'Contents', 'MacOS', 'Squirrel');
    if (await accessible(bin, constants.X_OK)) {
      return {
        platform: 'squirrel', userDir, installed: true,
        shared: path.join(app, 'Contents', 'SharedSupport', 'squirrel.yaml'),
        reload: () => run(bin, ['--reload'], { timeout: 12000 })
      };
    }
  }
  return { platform: 'squirrel', userDir, installed: false };
}

function registryReader(env, run) {
  const reg = path.join(env.SystemRoot || 'C:\\Windows', 'System32', 'reg.exe');
  return async (scope, key, view) => {
    const args = ['query', `${scope}\\Software\\Rime\\Weasel`, '/v', key];
    if (view) args.push(`/reg:${view}`);
    try {
      const { stdout } = await run(reg, args, { windowsHide: true, timeout: 3000 });
      const line = stdout.split(/\r?\n/).find(row => row.trim().split(/\s+/, 1)[0] === key);
      const value = line?.trim().match(/^\S+\s+REG_(?:EXPAND_)?SZ\s+(.+)$/)?.[1].trim();
      return value?.replace(/%([^%]+)%/g, (match, variable) => env[variable] ?? match);
    } catch {
      return undefined;
    }
  };
}

async function findWeasel(home, env, run) {
  const reg = registryReader(env, run);
  const [customDir, root64, root32, rootUser] = await Promise.all([
    reg('HKCU', 'RimeUserDir'), reg('HKLM', 'WeaselRoot', 64),
    reg('HKLM', 'WeaselRoot', 32), reg('HKCU', 'WeaselRoot')
  ]);
  const userDir = customDir || path.join(env.APPDATA || path.join(home, 'AppData', 'Roaming'), 'Rime');
  const roots = [root64, root32, rootUser].filter(Boolean);
  for (const base of [env.ProgramFiles, env['ProgramFiles(x86)'], env.LOCALAPPDATA].filter(Boolean)) {
    const root = path.join(base, 'Rime');
    const names = await readdir(root).catch(() => []);
    const versions = names.filter(name => /^weasel-/i.test(name))
      .sort((a, b) => b.localeCompare(a, undefined, { numeric: true }));
    roots.push(...versions.map(name => path.join(root, name)));
  }

  for (const root of new Set(roots)) {
    const bin = path.join(root, 'WeaselDeployer.exe');
    if (await accessible(bin)) {
      return {
        platform: 'weasel', userDir, installed: true, shared: path.join(root, 'data', 'weasel.yaml'),
        reload: () => run(bin, ['/deploy'], { cwd: root, windowsHide: true, timeout: 60000 })
      };
    }
  }
  return { platform: 'weasel', userDir, installed: false };
}

export async function discover({ os = process.platform, home = homedir(), env = process.env, run = execute } = {}) {
  const runtime = os === 'darwin' ? await findSquirrel(home, run) :
    os === 'win32' ? await findWeasel(home, env, run) : null;
  if (!runtime) return null;
  return {
    ...runtime,
    custom: path.join(runtime.userDir, FILES[runtime.platform]),
    compiled: path.join(runtime.userDir, 'build', `${runtime.platform}.yaml`),
    userBase: path.join(runtime.userDir, `${runtime.platform}.yaml`)
  };
}
