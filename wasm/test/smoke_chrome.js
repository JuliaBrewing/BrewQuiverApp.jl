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
// the places of the frame at 1440 x 900 (and of the tabs at 412 x 915): see src/view.jl
const MENU_FILE = [37, 15];     // the File menu of the menu bar and its Import item
// The middle of the row of each item, which a separator above it moves: Save spans y 87 to 109 and Import
// 143 to 163. To measure them again, open the menu in the desktop app and click down the dropdown a couple
// of pixels at a time, watching which item fires.
const MENU_SAVE = [60, 98];
const MENU_IMPORT = [100, 153];
const LOT_ROW = [125, 190];     // the first row of the Lots tab, the tab the window opens on
const AMOUNT = [325, 801];      // the amount of the selected lot, in the inspector along the foot
const PHONE_TAB_X = [28, 105, 193, 272, 351];  // the tabs of a phone: Lots, Vessels, History, Time, Inspect
const PHONE_TAB = (i) => [PHONE_TAB_X[i], 124];
// The page is ready when its HUD has reported a frame: a flat wait is a guess, and on a loaded runner the
// 4 MB module can still be starting when the first click lands (the import timed out that way on CI).
const ready = (p) => p.waitForFunction(() => {
  const h = document.getElementById('hud');
  return h !== null && h.textContent.includes('fps');
}, { timeout: 60000 });

(async () => {
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const url = 'http://127.0.0.1:' + server.address().port + '/?hud=1';
  const b = await chromium.launch({ args: ['--no-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 1440, height: 900 } });
  const errors = [];
  p.on('pageerror', (e) => errors.push(e.message));
  await p.goto(url);
  await ready(p);
  await p.waitForTimeout(500);
  const box = await (await p.$('#c')).boundingBox();
  const at = (x, y) => [box.x + x * box.width / 1440, box.y + y * box.height / 900];
  const before = await p.screenshot();
  await p.mouse.click(...at(...LOT_ROW));
  await p.waitForTimeout(400);
  await p.mouse.click(...at(...AMOUNT));
  await p.keyboard.press('Control+A');
  await p.keyboard.type('5.2 kg');
  await p.keyboard.press('Enter');
  await p.waitForTimeout(500);
  // save: File > Save downloads the file of quivers with the edit in it (Save left the toolbar in 0.0.2;
  // Ctrl+S would not do here, because the amount field still has the keyboard after the edit)
  await p.mouse.click(...at(...MENU_FILE));
  await p.waitForTimeout(300);
  const [download] = await Promise.all([p.waitForEvent('download', { timeout: 5000 }),
                                        p.mouse.click(...at(...MENU_SAVE))]);
  const text = fs.readFileSync(await download.path(), 'utf8');
  if (!text.includes('"beerjson"') && !text.includes('pale')) { console.error('the saved file has no quiver'); process.exit(1); }
  JSON.parse(text);
  console.log('saved', text.length, 'bytes as', download.suggestedFilename());
  await p.waitForTimeout(300);
  const after = await p.screenshot({ path: path.join(root, '..', 'smoke.png') });
  const hud = await p.evaluate(() => document.getElementById('hud').textContent);
  console.log(hud);
  // import: File > Import a BeerJSON recipe, the file input is answered with a recipe (one recipe: imported at once)
  const ip = await b.newPage({ viewport: { width: 1440, height: 900 } });
  ip.on('pageerror', (e) => errors.push(e.message));
  await ip.goto(url);
  await ready(ip);
  await ip.waitForTimeout(500);
  const ibox = await (await ip.$('#c')).boundingBox();
  const at2 = (x, y) => [ibox.x + x * ibox.width / 1440, ibox.y + y * ibox.height / 900];
  const imp0 = await ip.screenshot();
  await ip.mouse.click(...at2(MENU_FILE[0], MENU_FILE[1]));
  await ip.waitForTimeout(600);
  const [chooser] = await Promise.all([ip.waitForEvent('filechooser', { timeout: 20000 }), ip.mouse.click(...at2(MENU_IMPORT[0], MENU_IMPORT[1]))]);
  await chooser.setFiles(path.join(__dirname, '..', '..', 'test', 'data', 'bitter.beerjson.json'));
  await ip.waitForTimeout(1500);
  const imp1 = await ip.screenshot({ path: path.join(root, '..', 'smoke-import.png') });
  if (Buffer.compare(imp0, imp1) === 0) { console.error('the import changed nothing'); process.exit(1); }
  console.log('imported a BeerJSON recipe');
  // the GitHub mark at the right end of the menu bar opens the repository in a new tab
  const [popup] = await Promise.all([ip.context().waitForEvent('page', { timeout: 5000 }), ip.mouse.click(...at2(1412, 17))]);
  console.log('the GitHub mark opened a tab:', popup.url());
  await popup.close();
  // the units kept in the browser: stored indices are read at the start and come back the same
  const ctx0 = await b.newContext({ viewport: { width: 1440, height: 900 } });
  await ctx0.addInitScript(() => window.localStorage.setItem('brewquiver.units', '4,1,1,1,1,1,1,1,1,1,1'));
  const up = await ctx0.newPage();
  up.on('pageerror', (e) => errors.push(e.message));
  await up.goto(url);
  await ready(up);
  await up.waitForTimeout(500);
  const units = await up.evaluate(() => window.__prefsText());
  if (units !== '4,1,1,1,1,1,1,1,1,1,1') { console.error('the units did not round trip: ' + units); process.exit(1); }
  if (Buffer.compare(await up.screenshot(), before) === 0) { console.error('the stored units changed nothing'); process.exit(1); }
  // a phone: the tabs over the quiver; a tap on the "Vessels" tab changes the screen
  const ctx = await b.newContext({ viewport: { width: 412, height: 915 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true });
  const ph = await ctx.newPage();
  ph.on('pageerror', (e) => errors.push(e.message));
  await ph.goto(url);
  await ready(ph);
  await ph.waitForTimeout(500);
  const phone0 = await ph.screenshot();
  await ph.touchscreen.tap(...PHONE_TAB(1));
  await ph.waitForTimeout(500);
  const phone1 = await ph.screenshot({ path: path.join(root, '..', 'smoke-phone.png') });
  if (Buffer.compare(phone0, phone1) === 0) { console.error('the tap on the tab changed nothing'); process.exit(1); }
  // touch: one finger drags the graph, two fingers moving are the wheel (zoom)
  const cdp = await ctx.newCDPSession(ph);
  const touch = (type, pts) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: pts.map((q, i) => ({ x: q[0], y: q[1], id: i })) });
  await ph.touchscreen.tap(...PHONE_TAB(0));            // back to the Lots tab, over the quiver
  await ph.waitForTimeout(400);
  const g0 = await ph.screenshot();
  await touch('touchStart', [[300, 600]]);
  for (let i = 1; i <= 8; i++) await touch('touchMove', [[300 - i * 15, 600 - i * 10]]);
  await touch('touchEnd', []);
  await ph.waitForTimeout(300);
  const g1 = await ph.screenshot();
  await touch('touchStart', [[150, 400], [250, 400]]);
  for (let i = 1; i <= 8; i++) await touch('touchMove', [[150, 400 - i * 20], [250, 400 - i * 20]]);
  await touch('touchEnd', []);
  await ph.waitForTimeout(300);
  const g2 = await ph.screenshot();
  if (Buffer.compare(g0, g1) === 0) { console.error('a one-finger drag changed nothing'); process.exit(1); }
  if (Buffer.compare(g1, g2) === 0) { console.error('two fingers moving changed nothing'); process.exit(1); }
  // WebGL (software, here): the host says which backend it drew with
  const gl = await b.newPage({ viewport: { width: 1440, height: 900 } });
  gl.on('pageerror', (e) => errors.push(e.message));
  await gl.goto(url.replace('?hud=1', '?backend=gl&hud=1'));
  await gl.waitForTimeout(4000);
  const glHud = await gl.evaluate(() => document.getElementById('hud').textContent);
  console.log(glHud.includes('| gl') ? 'webgl: ok' : 'webgl: not available here (' + glHud.split('|').pop().trim() + ')');
  await b.close(); server.close();
  if (errors.length) { console.error(errors.join('\n')); process.exit(1); }
  if (Buffer.compare(before, after) === 0) { console.error('the screen did not change'); process.exit(1); }
  console.log('web smoke test: ok');
})();
