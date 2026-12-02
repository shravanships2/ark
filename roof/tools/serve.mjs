// Serves the app's pages on this computer for trying them in a browser, the way the phone app
// serves them to itself: roof/www, the Inter fonts from app/assets/fonts and a version file.
//   node roof/tools/serve.mjs [port]      then open http://localhost:8770/
import { createServer } from 'node:http';
import { createReadStream, existsSync, statSync } from 'node:fs';
import { dirname, extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';

const roof = join(dirname(fileURLToPath(import.meta.url)), '..');
const www = join(roof, 'www');
const fonts = join(roof, '..', 'app', 'assets', 'fonts');
const port = Number(process.argv[2] || 8770);
const types = { '.html': 'text/html; charset=utf-8', '.js': 'application/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json', '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml', '.ttf': 'font/ttf', '.webp': 'image/webp' };

createServer((req, res) => {
  let path = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  if (path.endsWith('/')) path += 'index.html';
  path = normalize(path).replace(/^([/\\])+/, '');
  if (path.startsWith('..')) { res.writeHead(403).end(); return; }
  if (path === 'version.json') {
    res.writeHead(200, { 'Content-Type': types['.json'], 'Cache-Control': 'no-cache' });
    res.end(JSON.stringify({ version: '5.0.0', build: 0, commit: 'local', date: new Date().toISOString().slice(0, 10) }));
    return;
  }
  const file = path.startsWith('fonts/') ? join(fonts, path.slice(6)) : join(www, path);
  if (!existsSync(file) || !statSync(file).isFile()) { res.writeHead(404).end('not found'); return; }
  res.writeHead(200, { 'Content-Type': types[extname(file).toLowerCase()] || 'application/octet-stream', 'Cache-Control': 'no-cache' });
  createReadStream(file).pipe(res);
}).listen(port, () => console.log('Roof Planner pages on http://localhost:' + port + '/'));
