# /// script
# requires-python = ">=3.11"
# dependencies = ["playwright==1.66.0"]  # 手元の chromium(1259)に合わせて固定
# ///
"""transitions.html に載せる実画面を撮る。

使い方(日のフォルダで): uv run tools/shoot_screens.py
  - サーバーをビルドして別ポート(8095)で起動し、ヘッドレスのブラウザで
    ホスト1人+ゲスト2人を動かして ホーム / ロビー / 焼き場 を撮る。
  - 出力: shots/flow/*.png と shots/flow/shots.js(画像の大きさと、ボタンの位置)。
    transitions.html は shots.js を <script> で読む(file:// でも開けるように JSON でなく JS)。
画面のボタンや見た目を変えたら流し直す。実ウィンドウは開かない。
"""
import json
import subprocess
import time
import urllib.request
from pathlib import Path

from playwright.sync_api import sync_playwright

DAY = Path(__file__).resolve().parent.parent
OUT = DAY / "shots" / "flow"
PORT = 8095
BASE = f"http://localhost:{PORT}"
VIEW = {"width": 1280, "height": 800}

# 画面ごとに位置を記録するもの: キー → CSS セレクタ
TARGETS = {
    "home": {"create": "#create", "join": "#join", "name": "#name", "code": "#code"},
    "lobby": {"start": "#start", "copy": "#copy", "leave": "#leave"},
    "grill": {"again": "#again", "back": "#back", "leave": "#leave", "meat": "#meats [data-id]", "menu": "#menubtn"},
}


def boxes(page, screen):
    out = {}
    for k, sel in TARGETS[screen].items():
        el = page.query_selector(sel)
        if not el:
            continue
        b = el.bounding_box()
        if b and b["width"] > 0:
            out[k] = {x: round(b[x]) for x in ("x", "y", "width", "height")}
            if el.get_attribute("disabled") is not None:
                out[k]["disabled"] = True
    return out


def shoot(page, name, screen, meta):
    page.evaluate("window.scrollTo(0,0)")
    path = OUT / f"{name}.png"
    page.screenshot(path=str(path), full_page=True)
    h = page.evaluate("document.documentElement.scrollHeight")
    meta[name] = {"src": f"shots/flow/{name}.png", "w": VIEW["width"], "h": h, "boxes": boxes(page, screen)}
    print("撮った:", path.relative_to(DAY))


def join(browser, code, who):
    ctx = browser.new_context(viewport=VIEW)
    p = ctx.new_page()
    p.goto(f"{BASE}/#{code}")
    p.fill("#name", who)
    p.click("#join")
    p.wait_for_selector("#start")
    return p


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run(["go", "build", "-o", "yakiniku", "."], cwd=DAY, check=True)
    srv = subprocess.Popen([str(DAY / "yakiniku"), "--port", str(PORT)], cwd=DAY)
    try:
        for _ in range(50):
            try:
                urllib.request.urlopen(BASE + "/api/info", timeout=0.5)
                break
            except OSError:
                time.sleep(0.1)
        meta = {}
        with sync_playwright() as pw:
            br = pw.chromium.launch()
            host = br.new_context(viewport=VIEW).new_page()
            host.goto(BASE + "/")
            host.fill("#name", "たろう")
            shoot(host, "home", "home", meta)

            host.click("#create")
            host.wait_for_selector("#start")
            code = host.evaluate("location.hash.slice(1)")
            g1 = join(br, code, "はなこ")
            join(br, code, "けん")
            host.wait_for_function("document.querySelectorAll('.plist li').length === 3")
            g1.wait_for_function("document.querySelectorAll('.plist li').length === 3")
            shoot(host, "lobby_host", "lobby", meta)
            shoot(g1, "lobby_guest", "lobby", meta)

            host.click("#start")
            for p in (host, g1):
                p.wait_for_selector("#meats [data-id]")
            time.sleep(1.2)  # 段階(生/良/焦)の印と、トングの位置が落ち着くまで
            shoot(host, "grill_host", "grill", meta)
            shoot(g1, "grill_guest", "grill", meta)
            br.close()
        (OUT / "shots.js").write_text(
            "// tools/shoot_screens.py が作る。手で編集しない\nwindow.SHOTS = " + json.dumps(meta, ensure_ascii=False, indent=1) + "\n",
            encoding="utf-8",
        )
        print("書いた:", (OUT / "shots.js").relative_to(DAY))
    finally:
        srv.terminate()
        srv.wait()


if __name__ == "__main__":
    main()
