// Exercises the jailbreak-edition host preview in Chromium (Playwright) and saves 324x394 screenshots.
// Usage: node tools/test-theme-preview.cjs [outDir]
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const root = path.resolve(__dirname, '../Editions/Jailbreak');
const out = path.resolve(process.argv[2] || path.join(root, 'evidence'));
fs.mkdirSync(out, { recursive: true });
const types = { '.html': 'text/html', '.json': 'application/json', '.png': 'image/png' };
const server = http.createServer((req, res) => {
  const file = path.join(root, decodeURIComponent(req.url.split('?')[0]));
  if (!file.startsWith(root) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) { res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'content-type': types[path.extname(file)] || 'application/octet-stream' }); fs.createReadStream(file).pipe(res);
});
const assert = (c, m) => { if (!c) throw new Error('FAIL: ' + m); console.log('ok -', m); };
server.listen(0, async () => {
  const base = `http://127.0.0.1:${server.address().port}/host-preview/index.html`;
  const browser = await chromium.launch();
  try {
    const page = await browser.newPage({ viewport: { width: 520, height: 760 } });
    const external = [];
    page.on('request', r => { if (!r.url().startsWith('http://127.0.0.1')) external.push(r.url()); });
    await page.goto(base); await page.waitForFunction(() => window.pipgoPreview && document.querySelector('#time').textContent !== '--:--');
    const screen = page.locator('#screen');
    const snap = async n => { await screen.screenshot({ path: path.join(out, n + '.png') }); console.log('   screenshot', n + '.png'); };
    const st = () => page.evaluate(() => window.pipgoPreview.state());
    const expected = await page.evaluate(() => new Date().toTimeString().slice(0, 5));
    assert(await page.locator('#time').isVisible(), 'enabled theme wakes to the clock');
    assert((await page.textContent('#time')) === expected, `clock shows current time ${expected}`);
    await snap('01-wake-clock');
    await page.click('#enter'); assert((await st()).view === 'terminal', 'Enter terminal opens STAT');
    for (const t of ['INV', 'DATA', 'MAP', 'RADIO', 'STAT']) {
      await page.click(`#rail [data-tab="${t}"]`); assert((await st()).tab === t, `touch selects ${t}`);
    }
    await page.click('#rail [data-tab="DATA"]'); await page.click('#subs [data-sec="LOGS"]');
    assert((await st()).section === 'LOGS', 'touch selects DATA › LOGS'); await snap('02-data-logs');
    await page.click('#fcrown'); assert((await st()).crown === 'tab', 'footer toggles Crown TAB mode');
    await page.hover('#screen'); await page.mouse.wheel(0, 70);
    let s = await st(); assert(s.tab === 'MAP' && s.section === 'WORLD', `Crown detent crosses DATA › LOGS → MAP › WORLD`);
    for (let i = 0; i < 2; i++) await page.mouse.wheel(0, 70);
    s = await st(); assert(s.tab === 'MAP' && s.section === 'COMPASS', 'two more detents reach MAP › COMPASS');
    for (let i = 0; i < 3; i++) await page.mouse.wheel(0, -70);
    s = await st(); assert(s.tab === 'DATA' && s.section === 'LOGS', 'Crown steps back to DATA › LOGS');
    await snap('03-crown-tab-mode');
    await page.click('#wristDown'); await page.click('#wristUp');
    s = await st(); assert(s.view === 'terminal' && s.section === 'LOGS', 'short wrist-down/raise restores the same screen (time in footer)');
    await snap('04-wake-restored');
    await page.click('#away'); assert((await st()).view === 'clock', 'wake after 3 min away shows the clock (default policy)');
    await snap('05-wake-after-away');
    await page.reload(); await page.waitForFunction(() => document.querySelector('#time').textContent !== '--:--');
    s = await st(); assert(s.tab === 'DATA' && s.sections.DATA === 'LOGS', 'tab and section persist across host restart');
    await page.click('#exitStock'); assert(await page.locator('#stock').isVisible(), 'exit-to-stock shows the stock face');
    await snap('06-stock-face');
    await page.reload(); await page.waitForTimeout(300);
    assert(await page.locator('#stock').isVisible(), 'stock face persists after restart while theme is disabled');
    await page.click('#enable'); assert(await page.locator('#time').isVisible(), 're-enable returns to PIP-GO clock');
    assert(external.length === 0, 'no external network requests');
    console.log('PASS theme host preview');
  } catch (e) { console.error(e.message); process.exitCode = 1; }
  finally { await browser.close(); server.close(); }
});
