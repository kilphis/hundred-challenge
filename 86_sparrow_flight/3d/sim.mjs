// 飛び方の数値だけを確かめる(描画なし)。使い方: node sim.mjs  (vite が 127.0.0.1:5186 で動いていること)
import puppeteer from 'puppeteer-core';
const browser = await puppeteer.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: 'new', args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage();
await page.goto('http://127.0.0.1:5186/');
await page.waitForFunction('window.__game');
const out = await page.evaluate(() => {
  const F = window.__game.flight.constructor;
  const f = new F();
  const log = [];
  let t = 0; const dt = 1 / 60;
  // 台本: [開始秒, 終了秒, 羽ばたき間隔]  間隔 0=押さない
  const plan = [[0, 3, 0.2], [3, 6, 0], [6, 8, 0.13], [8, 11, 0], [11, 15, 0.3], [15, 18, 0]];
  f.onEvent = (e) => { if (e.type !== 'flap') log.push(`  ${t.toFixed(2)}s event ${JSON.stringify(e)}`); };
  let next = 0;
  for (let step = 0; step < 18 * 60; step++) {
    t = step * dt;
    const seg = plan.find((p) => t >= p[0] && t < p[1]);
    if (seg && seg[2] > 0 && t >= next) { f.tap(t); next = t + seg[2]; }
    f.update(dt, t, { turn: 0, pitch: 0 });
    if (step % 30 === 0) log.push(`${t.toFixed(1)}s ${f.mode.padEnd(7)} v=${f.speed.toFixed(1)} h=${f.pos.y.toFixed(0)} pitch=${(f.pitch * 57.3).toFixed(0)}°`);
  }
  return log;
});
console.log(out.join('\n'));
await browser.close();
