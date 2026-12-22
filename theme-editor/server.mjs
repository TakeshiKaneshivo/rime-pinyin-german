import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { FILES, makeImport, own } from './config.mjs';
import { discover } from './platform.mjs';
import { createWorkspace, migrateWorkspace, WorkspaceError } from './workspace.mjs';

const STATIC = new Map([
  ['/', ['index.html', 'text/html; charset=utf-8']],
  ['/editor.css', ['editor.css', 'text/css; charset=utf-8']],
  ['/editor.js', ['editor.js', 'application/javascript; charset=utf-8']]
]);
const MAX_BODY = 5 * 1024 * 1024;
const HEADERS = {
  'Cache-Control': 'no-store',
  'Content-Security-Policy': "default-src 'self'; style-src 'self' 'unsafe-inline'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'",
  'Referrer-Policy': 'no-referrer',
  'X-Content-Type-Options': 'nosniff'
};
const editorDir = fileURLToPath(new URL('.', import.meta.url));

function send(response, status, type, body, headers = {}) {
  response.writeHead(status, { ...HEADERS, ...headers, 'Content-Type': type });
  response.end(body);
}

async function json(request) {
  if (request.headers['content-type']?.split(';', 1)[0].trim() !== 'application/json') {
    throw new WorkspaceError('请求需要 JSON 格式。', 415);
  }
  const chunks = [];
  let size = 0;
  for await (const chunk of request) {
    size += chunk.length;
    if (size > MAX_BODY) throw new WorkspaceError('文件超过 5 MB。', 413);
    chunks.push(chunk);
  }
  try { return JSON.parse(Buffer.concat(chunks).toString('utf8')); }
  catch { throw new WorkspaceError('请求不是有效的 JSON。'); }
}

export function createThemeServer(workspace) {
  return createServer(async (request, response) => {
    const type = 'application/json; charset=utf-8';
    try {
      const port = request.socket.localPort;
      const host = request.headers.host;
      if (host !== `127.0.0.1:${port}` && host !== `localhost:${port}`) {
        throw new WorkspaceError('请使用终端中显示的本地网址。', 403);
      }
      const origin = `http://${host}`;
      const url = new URL(request.url, origin);
      if (url.origin !== origin) throw new WorkspaceError('无效的请求地址。', 403);
      const route = STATIC.get(url.pathname);
      if (request.method === 'GET' && route) {
        const [filename, contentType] = route;
        const body = await readFile(path.join(editorDir, 'public', filename));
        send(response, 200, contentType, body);
        return;
      }

      const platform = url.searchParams.get('platform');
      if (!own(FILES, platform)) throw new WorkspaceError('未知的输入法平台。', 404);
      let result;
      if (request.method === 'GET') {
        switch (url.pathname) {
          case '/api/state':
            result = await workspace.state(platform);
            break;
          case '/api/sync':
            result = await workspace.previewSync(platform);
            break;
          case '/api/export': {
            const ids = url.searchParams.getAll('id');
            const source = await workspace.exportConfig(platform, ids.length ? ids : null);
            send(response, 200, 'text/yaml; charset=utf-8', source, {
              'Content-Disposition': `attachment; filename="${FILES[platform]}"`
            });
            return;
          }
          default:
            throw new WorkspaceError('找不到请求的内容。', 404);
        }
      } else if (request.method === 'POST') {
        if (request.headers.origin !== origin) throw new WorkspaceError('这项操作必须从本地工作台发起。', 403);
        const body = await json(request);
        if (!body || typeof body !== 'object' || Array.isArray(body)) throw new WorkspaceError('请求正文无效。');
        switch (url.pathname) {
          case '/api/import':
            if (typeof body.source !== 'string') throw new WorkspaceError('请选一个 YAML 文件。');
            result = makeImport(body.source);
            break;
          case '/api/save':
            result = await workspace.save(platform, body.draft, body.revision);
            break;
          case '/api/read-local':
            result = await workspace.reloadWorkspace(platform);
            break;
          case '/api/deploy':
            result = await workspace.deploy(platform, body.revision);
            break;
          case '/api/restore':
            result = await workspace.restore(platform);
            break;
          case '/api/sync':
            result = await workspace.sync(platform, body);
            break;
          default:
            throw new WorkspaceError('找不到请求的内容。', 404);
        }
      } else {
        throw new WorkspaceError('请求方法不受支持。', 405);
      }

      send(response, 200, type, JSON.stringify(result));
    } catch (error) {
      const status = error.status ?? (error.code ? 500 : 400);
      if (status >= 500) process.stderr.write(`${error.message}\n`);
      if (!response.headersSent && !response.destroyed) {
        send(response, status, type, JSON.stringify({
          error: status >= 500 ? '本机文件操作失败。请检查终端中的错误信息。' : error.message
        }));
      }
    }
  });
}

async function main() {
  const port = Number(process.env.RIME_THEME_PORT || 4718);
  if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('RIME_THEME_PORT 需要是有效的端口。');
  const projectRoot = path.join(editorDir, '..');
  const projectDir = path.join(projectRoot, 'config');
  const stateDir = path.join(editorDir, '.workspace');
  const archive = await migrateWorkspace(path.join(projectRoot, '.rime-theme-workspace'), stateDir);
  if (archive) process.stdout.write(`工作台旧数据已迁移，原始文件保存在 ${archive}\n`);
  const runtime = await discover();
  const server = createThemeServer(createWorkspace({ projectDir, stateDir, runtime }));
  server.on('error', error => {
    process.stderr.write(`皮肤工作台无法启动：${error.message}\n`);
    process.exitCode = 1;
  });
  server.listen(port, '127.0.0.1', () => {
    process.stdout.write(`Rime 皮肤工作台：http://127.0.0.1:${port}/\n`);
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href) {
  main().catch(error => {
    process.stderr.write(`${error.message}\n`);
    process.exitCode = 1;
  });
}
