// Smoke test of the web build in Chromium: loads build/web over HTTP, opens the sample, selects a lot, edits its amount
// and checks the status bar text through the pixels' effects (no page errors, the framebuffer changed).
//   node wasm/test/smoke_chrome.js        (after build.jl and make_site.sh; needs playwright)
const { chromium } = require('playwright');
const http = require('http');
const fs = require('fs');
const path = require('path');
const root = path.join(__dirname, '..', 'build', 'web');
const types = { '.html': 'text/html', '.wasm': 'application/wasm', '.json': 'application/json', '.glsl': 'text/plain' };
const server = http.createServer((req, res) => {
  const f = path.join(root, req.url.split('?')[0] === '/' ? 'index.html' : req.url.split('?')[0]);
  fs.readFile(f, (e, d) => {
    if (e) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { 'content-type': types[path.extname(f)] || 'application/octet-stream' });
    res.end(d);
  });
});
(async () => {
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const url = 'http://127.0.0.1:' + server.address().port + '/?hud=1';
  const b = await chromium.launch({ args: ['--no-sandbox'] });
  const p = await b.newPage({ viewport: { width: 1440, height: 900 } });
  const errors = [];
  p.on('pageerror', (e) => errors.push(e.message));
  await p.goto(url);
  await p.waitForTimeout(3000);
  const box = await (await p.$('#c')).boundingBox();
  const at = (x, y) => [box.x + x * box.width / 1440, box.y + y * box.height / 900];
  const before = await p.screenshot();
  await p.mouse.click(...at(125, 172));
  await p.waitForTimeout(400);
  await p.mouse.click(...at(1348, 245));
  await p.keyboard.press('Control+A');
  await p.keyboard.type('5.2 kg');
  await p.keyboard.press('Enter');
  await p.waitForTimeout(500);
  // save: the toolbar button downloads the file of quivers with the edit in it
  const [download] = await Promise.all([p.waitForEvent('download', { timeout: 5000 }), p.mouse.click(...at(47, 56))]);
  const text = fs.readFileSync(await download.path(), 'utf8');
  if (!text.includes('"beerjson"') && !text.includes('pale')) { console.error('the saved file has no quiver'); process.exit(1); }
  JSON.parse(text);
  console.log('saved', text.length, 'bytes as', download.suggestedFilename());
  await p.waitForTimeout(300);
  const after = await p.screenshot({ path: path.join(root, '..', 'smoke.png') });
  const hud = await p.evaluate(() => document.getElementById('hud').textContent);
  console.log(hud);
  // a phone: one panel at a time; a tap on the "Table" tab changes the screen
  const ctx = await b.newContext({ viewport: { width: 412, height: 915 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true });
  const ph = await ctx.newPage();
  ph.on('pageerror', (e) => errors.push(e.message));
  await ph.goto(url);
  await ph.waitForTimeout(3000);
  const phone0 = await ph.screenshot();
  await ph.touchscreen.tap(110, 95);
  await ph.waitForTimeout(500);
  const phone1 = await ph.screenshot({ path: path.join(root, '..', 'smoke-phone.png') });
  if (Buffer.compare(phone0, phone1) === 0) { console.error('the tap on the tab changed nothing'); process.exit(1); }
  await b.close(); server.close();
  if (errors.length) { console.error(errors.join('\n')); process.exit(1); }
  if (Buffer.compare(before, after) === 0) { console.error('the screen did not change'); process.exit(1); }
  console.log('web smoke test: ok');
})();
