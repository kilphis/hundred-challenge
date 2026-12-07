# /// script
# requires-python = ">=3.11"
# dependencies = ["playwright"]
# ///
"""ウィンドウを開かずに(headless)ページを開き、Csound(WASM)が起動して全楽器のコードが通るかを見る。
  ./serve.sh を別に動かした状態で:  uv run tools/smoke.py [撮影先.png]
"""
import sys

from playwright.sync_api import sync_playwright

URL = "http://localhost:8063/"
shot = sys.argv[1] if len(sys.argv) > 1 else None

with sync_playwright() as p:
    b = p.chromium.launch(args=["--autoplay-policy=no-user-gesture-required"])
    pg = b.new_page(viewport={"width": 1400, "height": 900})
    logs = []
    pg.on("console", lambda m: logs.append(f"{m.type}: {m.text}"))
    pg.on("pageerror", lambda e: logs.append(f"pageerror: {e}"))
    pg.goto(URL)
    pg.click("#start")
    pg.wait_for_function("document.querySelector('#status').textContent.includes('動作中') || document.querySelector('#status').textContent.includes('でき')", timeout=30000)
    print("status:", pg.text_content("#status"))
    # いくつかの楽器で鍵盤を弾く(エラーが出ないか)
    for key in ["KeyZ", "KeyC", "KeyB"]:
        pg.keyboard.down(key.replace("Key", "").lower())
        pg.wait_for_timeout(150)
        pg.keyboard.up(key.replace("Key", "").lower())
    # 全楽器で1音ずつ弾き、出口の音の大きさ(最大振幅)を測る
    pg.evaluate("""async () => {
      const node = await window.__cs.getNode(), ctx = await window.__cs.getAudioContext()
      const an = ctx.createAnalyser(); an.fftSize = 2048; node.connect(an)
      const buf = new Float32Array(2048); window.__peak = 0
      setInterval(() => { an.getFloatTimeDomainData(buf); for (const v of buf) window.__peak = Math.max(window.__peak, Math.abs(v)) }, 20)
    }""")
    quiet = []
    for bid in pg.eval_on_selector_all("#list button", "bs => bs.map(b => b.dataset.id)"):
        pg.click(f'#list button[data-id="{bid}"]')
        pg.wait_for_timeout(700)
        pg.evaluate("window.__peak = 0")
        pg.keyboard.down("z"); pg.wait_for_timeout(500); pg.keyboard.up("z")
        peak = pg.evaluate("window.__peak")
        name = pg.text_content(f'#list button[data-id="{bid}"] code')
        if peak < 0.01:
            quiet.append(f"{bid} {name} {peak:.4f}")
    print("小さすぎる/無音:", quiet or "なし")
    pg.click('#list button[data-id="20"]')
    pg.keyboard.press("Space")
    pg.wait_for_timeout(800)
    if shot:
        pg.screenshot(path=shot)
    errs = [l for l in logs if "error" in l.lower() or "fail" in l.lower()]
    print(f"console {len(logs)} 行, エラーらしきもの {len(errs)} 行")
    for l in errs[:20]:
        print("  ", l[:300])
    b.close()
