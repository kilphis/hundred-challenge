// 鳥の姿勢だけを近くから撮る。使い方: node pose.mjs → img/pose_up.png img/pose_fold.png
import puppeteer from 'puppeteer-core';
const browser = await puppeteer.launch({ executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: 'new', args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--window-size=1280,720'] });
const page = await browser.newPage();
await page.setViewport({ width: 1280, height: 720 });
await page.goto('http://127.0.0.1:5186/?');
await page.waitForFunction('window.__game');
await page.keyboard.press('Escape');
const shot = async (pose, cam, out) => {
  await page.evaluate(([pose, cam]) => {
    const g = window.__game; document.getElementById('pause').style.display = 'none';
    g.bird.root.position.set(0, 60, 0); g.bird.root.rotation.set(0, Math.PI / 2, 0);
    g.bird.setPose(pose);
    g.camera.position.set(...cam); g.camera.lookAt(0, 60, 0); g.camera.fov = 50; g.camera.updateProjectionMatrix();
  }, [pose, cam]);
  await page.evaluate(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r))));
  await page.screenshot({ path: out });
};
// 鳥は西→東(-X)向き。後ろ上(+X側)から
await shot({ flap: 0.95, sweep: 0.12, fold: 0, tail: 0.8 }, [4.2, 62, 0], 'img/pose_up.png');
await shot({ flap: -0.18, sweep: 1.07, fold: 1, tail: 0.1 }, [4.2, 62.4, 0], 'img/pose_fold.png');
await browser.close();
