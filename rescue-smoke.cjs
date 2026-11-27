// Pomwik App Rescue: "does the built web app render?" check (27 Nov 2026).
// Usage: node rescue-smoke.cjs <built-dir with index.html> [screenshot.png]
// Serves the folder locally (SPA fallback), opens it in headless Chromium, reports
// visible text length, JS errors and failed requests. Exit 0 = renders, 1 = blank or crash, 2 = skipped.
// Needs Playwright (global install, or the npx cache filled by `npx -y -p playwright-core@1.49.1 true`, which rescue-baseline.sh does itself) with a Chromium (present in the cloud container; on a Mac: npm i -g playwright-core is enough, it falls back to the installed Google Chrome).
const http = require('http'), fs = require('fs'), path = require('path');
const dir = path.resolve(process.argv[2] || 'dist'), shot = process.argv[3];
let pw; const tryReq = n => { try { return require(n); } catch { try { return require(require('child_process').execSync('npm root -g').toString().trim() + '/' + n); } catch { return null; } } };
const fromNpx = () => { try { const base = path.join(require('os').homedir(), '.npm', '_npx'); for (const h of fs.readdirSync(base)) { const m = path.join(base, h, 'node_modules', 'playwright-core'); if (fs.existsSync(m)) return require(m); } } catch {} return null; };
pw = tryReq('playwright') || tryReq('playwright-core') || fromNpx(); if (!pw) { { console.log('- smoke: skipped (Playwright not installed)'); process.exit(2); } }
if (!fs.existsSync(path.join(dir, 'index.html'))) { console.log(`- smoke: skipped (no index.html in ${dir})`); process.exit(2); }
const types = { '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.html': 'text/html', '.svg': 'image/svg+xml', '.json': 'application/json', '.png': 'image/png', '.wasm': 'application/wasm' };
const srv = http.createServer((req, res) => {
  let f = path.join(dir, decodeURIComponent(req.url.split('?')[0]));
  if (!f.startsWith(dir) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) f = path.join(dir, 'index.html');
  res.writeHead(200, { 'content-type': types[path.extname(f)] || 'application/octet-stream' }); fs.createReadStream(f).pipe(res);
}).listen(0, '127.0.0.1', async () => {
  const url = `http://127.0.0.1:${srv.address().port}/`;
  const errors = [], failed = [];
  let browser;
  try { browser = await pw.chromium.launch().catch(() => pw.chromium.launch({ channel: 'chrome' })); } catch (e) { console.log('- smoke: skipped (no Chromium: ' + e.message.split('\n')[0] + ')'); srv.close(); process.exit(2); }
  const page = await browser.newPage();
  page.on('pageerror', e => errors.push(e.message.split('\n')[0]));
  page.on('console', m => m.type() === 'error' && errors.push(m.text().split('\n')[0]));
  page.on('requestfailed', r => !r.url().startsWith(url) || failed.push(r.url()));
  await page.goto(url, { waitUntil: 'networkidle', timeout: 30000 }).catch(e => errors.push('goto: ' + e.message.split('\n')[0]));
  await page.waitForTimeout(1500);
  const text = (await page.evaluate(() => document.body ? document.body.innerText : '').catch(() => '')).trim();
  if (shot) await page.screenshot({ path: shot, fullPage: true }).catch(() => {});
  await browser.close(); srv.close();
  const blank = text.length < 20;
  console.log(`- smoke: ${blank ? 'BLANK PAGE' : 'renders'} (${text.length} chars visible${blank ? '' : ': "' + text.replace(/\s+/g, ' ').slice(0, 60) + '"'})`);
  [...new Set(errors)].slice(0, 5).forEach(e => console.log('  - JS error: ' + e.slice(0, 160)));
  if (failed.length) console.log(`  - ${failed.length} failed local requests, e.g. ${failed[0]}`);
  process.exit(blank ? 1 : 0);
});
