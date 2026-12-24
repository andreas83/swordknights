// Renders hero.js in headless Chrome and writes the Google Play feature graphic.
//
//   cd store/hero && npm install && npm run render
//
// CHROME names the browser when it is not where puppeteer keeps one. PYTHON
// needs Pillow, for the title's pixels and for halving the render: it is drawn
// at twice the size, because a store graphic is judged at the size of a stamp.
import { execFileSync } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, readdirSync } from 'node:fs';
import { createServer } from 'node:http';
import { homedir, tmpdir } from 'node:os';
import { dirname, extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';
import puppeteer from 'puppeteer-core';

const here = dirname(fileURLToPath(import.meta.url)), root = join(here, '..', '..');
const python = process.env.PYTHON ?? 'python3';
const [W, H] = [1024, 500];
const out = process.argv[2] ?? join(root, 'store', 'google-play', 'feature-graphic.png');

function chrome() {
  if (process.env.CHROME) return process.env.CHROME;
  const cache = join(homedir(), '.cache', 'puppeteer', 'chrome');
  const found = existsSync(cache) ? readdirSync(cache).sort((a, b) =>
    a.localeCompare(b, undefined, { numeric: true })).at(-1) : null;
  if (!found) throw new Error('no Chrome: set CHROME to its path');
  return join(cache, found, 'chrome-linux64', 'chrome');
}

const title = JSON.parse(execFileSync(python, ['-c', `
import json, sys
sys.path.insert(0, 'tools')
import wordmark
lit = wordmark.lit_pixels('SWORDKNIGHTS')[0]
left, top = min(x for x, _ in lit), min(y for _, y in lit)
print(json.dumps({'width': max(x for x, _ in lit) - left + 1,
	'pixels': sorted([x - left, y - top] for x, y in lit)}))
`], { cwd: root }));
const ramp = JSON.parse(readFileSync(join(root, 'themes', 'city_night', 'ramp.json')));

const types = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json' };
const server = createServer((req, res) => {
  const path = normalize(new URL(req.url, 'http://x').pathname);
  if (path === '/data.json') return res.end(JSON.stringify({ ramp, title }));
  const file = join(here, path === '/' ? 'index.html' : path);
  if (!existsSync(file)) return res.writeHead(404).end();
  res.writeHead(200, { 'content-type': types[extname(file)] ?? 'application/octet-stream' });
  res.end(readFileSync(file));
});
await new Promise((done) => server.listen(0, '127.0.0.1', done));

const browser = await puppeteer.launch({ executablePath: chrome(), headless: true,
  args: ['--no-sandbox', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
try {
  const page = await browser.newPage();
  page.on('pageerror', (e) => console.error(String(e)));
  page.on('console', (m) => m.type() === 'error' && !m.location().url?.endsWith('/favicon.ico') && console.error(m.text()));
  await page.setViewport({ width: W * 2, height: H * 2 });
  await page.goto(`http://127.0.0.1:${server.address().port}/`);
  await page.waitForFunction('window.ready === true', { timeout: 180000 });
  const large = join(mkdtempSync(join(tmpdir(), 'hero-')), 'large.png');
  await page.screenshot({ path: large });
  // No alpha: Google Play refuses a feature graphic that has it.
  execFileSync(python, ['-c', `
import sys
from PIL import Image
Image.open(sys.argv[1]).convert('RGB').resize((${W}, ${H}), Image.LANCZOS).save(sys.argv[2], optimize=True)
`, large, out]);
  console.log('wrote', out);
} finally {
  await browser.close();
  server.close();
}
