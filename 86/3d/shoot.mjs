// 使い方: node shoot.mjs <出力png> "<クエリ>"  (vite が 127.0.0.1:5186 で動いていること)
import puppeteer from 'puppeteer-core';
const [out, query = ''] = process.argv.slice(2);
const browser = await puppeteer.launch({
  executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  headless: 'new',
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--window-size=1280,720'],
});
const page = await browser.newPage();
await page.setViewport({ width: 1280, height: 720 });
page.on('pageerror', (e) => console.log('pageerror', e.message));
await page.goto(`http://127.0.0.1:5186/?${query}`);
await page.waitForFunction('window.__ready === true', { timeout: 120000, polling: 500 });
// 読み込みが落ち着いたあと、細かいタイルへの切り替わりを待つ(ソフトウェア描画は遅い)
await new Promise((r) => setTimeout(r, Number(process.env.SETTLE ?? 12000)));
console.log(JSON.stringify(await page.evaluate(() => ({ ...window.__tiles.stats, bytes: Math.round(window.__tiles.lruCache.resourceTracker.getTotalBytes() / 1e6), max: Math.round(window.__tiles.lruCache.maxBytesSize / 1e6), isFull: window.__tiles.lruCache.isFull() }))));
await page.screenshot({ path: out });
await browser.close();
console.log('ok', out);
