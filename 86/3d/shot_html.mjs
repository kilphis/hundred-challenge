import puppeteer from 'puppeteer-core';
const [file, out] = process.argv.slice(2);
const b = await puppeteer.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: 'new' });
const p = await b.newPage(); await p.setViewport({ width: 1400, height: 1000 });
await p.goto('http://127.0.0.1:5186/' + file); await p.screenshot({ path: out, fullPage: true }); await b.close();
