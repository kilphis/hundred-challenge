// 画面ごと確かめる(オフスクリーン)。使い方: node play.mjs  → img/play_1.png(羽ばたき・昼) img/play_2.png(ヒューン・夕焼け)
import puppeteer from 'puppeteer-core';
const browser = await puppeteer.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: 'new', args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--window-size=1280,720'] });
const page = await browser.newPage();
await page.setViewport({ width: 1280, height: 720 });
page.on('pageerror', (e) => console.log('pageerror', e.message));
await page.goto('http://127.0.0.1:5186/');
await page.waitForFunction('window.__game', { timeout: 60000 });
await new Promise((r) => setTimeout(r, 25000)); // 街の読み込み待ち
const frames = (n) => page.evaluate((n) => new Promise((res) => { let c = 0; const f = () => (++c >= n ? res() : requestAnimationFrame(f)); f(); }), n);
await page.evaluate(() => {
  const g = window.__game; g.reset(); const t = g.time();
  for (let i = 0; i < 3; i++) g.flight.tap(t + i * 0.1 - 0.3); // 連打した直後の姿勢
});
await frames(3);
await page.screenshot({ path: 'img/play_1.png' });
await page.keyboard.press('KeyL');
await page.evaluate(() => { const f = window.__game.flight; window.__game.reset(); f.speed = 18; f.pitch = -0.4; f.fold = 1; });
await frames(12);
await page.screenshot({ path: 'img/play_2.png' });
console.log(JSON.stringify(await page.evaluate(() => { const f = window.__game.flight; return { mode: f.mode, v: f.speed, y: f.pos.y, look: window.__game.world.look.id }; })));
await browser.close();
