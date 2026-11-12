// Puts the app's pages where the Android build takes them from: roof/build/assets/www.
// The pages are roof/www as they are, plus the Inter fonts Arka already carries and a small
// version file the app shows on its About line.
//   node roof/tools/build.mjs
import { cpSync, mkdirSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { execSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const roof = join(dirname(fileURLToPath(import.meta.url)), '..');
const assets = join(roof, 'build', 'assets');
const out = join(assets, 'www');

rmSync(assets, { recursive: true, force: true });
mkdirSync(out, { recursive: true });
cpSync(join(roof, 'www'), out, { recursive: true });

const fonts = join(roof, '..', 'app', 'assets', 'fonts');
mkdirSync(join(out, 'fonts'), { recursive: true });
for (const f of readdirSync(fonts)) if (f.endsWith('.ttf')) cpSync(join(fonts, f), join(out, 'fonts', f));

function versionInfo() {
  let commit = '';
  try { commit = execSync('git rev-parse --short HEAD', { cwd: roof, stdio: ['ignore', 'pipe', 'ignore'] }).toString().trim(); } catch { /* not a git folder */ }
  return {
    version: process.env.ROOF_VERSION || '4.0.0',
    build: Number(process.env.ROOF_BUILD || 0),
    commit,
    date: new Date().toISOString().slice(0, 10)
  };
}
writeFileSync(join(out, 'version.json'), JSON.stringify(versionInfo()));
console.log('pages ready in', out);
