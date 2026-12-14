"""ページ遷移グラフ(pages_graph.html)を作る。
dist/chrome(./build.sh の出力)を一時サーバーで配り、4テーマ×4画面のスクショと、UI部品の座標を撮って
assets/ と pages_graph.html に書く。実行: cd 73/graph && uv run --no-project --with playwright make_graph.py
"""
import json, subprocess, sys, time, pathlib
from playwright.sync_api import sync_playwright

HERE = pathlib.Path(__file__).resolve().parent
DIST = HERE.parent / "dist" / "chrome"
ASSETS = HERE / "assets"; ASSETS.mkdir(exist_ok=True)
PORT = 8179
THEMES = [("a", "A 夜の窓辺"), ("b", "B 紙とインク"), ("c", "C ピクセルの小部屋"), ("d", "D 夕景タイポ")]
TO = "https://x.com/home"

COMMON = [
 (".girl canvas", "娘(ドット絵)", ".girl / #girl"),
 ("#line", "セリフの吹き出し", ".line"),
 (".card", "返事のカード", ".card"),
 ("#target", "行き先(元のURL)", ".target"),
 (".theme-link", "「見た目を変える」リンク", ".theme-link"),
]
STATES = {
 "wait": dict(url=f"gate.html?mock=idle&fast=1&to={TO}", parts=[
   (".q label", "質問ラベル「何しに行くんですか?」", ".q label"),
   ("#purpose", "目的の入力欄", "#purpose .field"),
   (".ask", "「何分?」ラベル", ".ask"),
   ("#choices", "分数ボタンの列(5/10/15/30)", ".choices"),
   ("#choices button.on", "選択中の分数ボタン", ".choices button.on"),
   ("#enter", "「入る」ボタン", "#enter .go"),
   ("#error", "エラー表示(空のとき細い帯)", "#error .error"),
 ] + COMMON),
 "open": dict(url=f"gate.html?mock=open&fast=1&to={TO}", parts=[
   ("#open-purpose", "今の目的", "#open-purpose .sub"),
   ("#open-left", "残り時間", "#open-left .big"),
   ("#back", "「戻る」ボタン", "#back .go"),
 ] + COMMON),
 "shut": dict(url=f"gate.html?mock=locked&fast=1&to={TO}", parts=[
   ("#shut-left", "残り時間「あと20分」", "#shut-left .big"),
   ("#shut .sub", "補足「それまで入れません」", "#shut .sub"),
   ("#review-title", "振り返りの題", "#review-title"),
   ("#reflection", "振り返りの入力欄(自動保存)", "#reflection .field"),
   ("#review-status", "保存状態の表示", "#review-status .sub"),
 ] + COMMON),
 "opt": dict(url="options.html", parts=[
   ("h1", "ページの題", "h1"),
   (".lead", "説明文", ".lead"),
   (".bar", "見本の切替(場面・表情)", ".bar"),
   ("button[data-scene].on", "選択中の場面ボタン", "[data-scene].on"),
   ("button[data-face].on", "選択中の表情ボタン", "[data-face].on"),
   ("#grid .opt", "テーマのカード(押すとそのテーマに)", ".opt"),
   ("#grid .opt .head", "カードの見出し(名前・説明)", ".opt .head"),
   ("#grid .opt.chosen", "使用中のテーマのカード", ".opt.chosen"),
   ("#grid .opt.chosen .tick", "「✓ 使用中」の印", ".tick"),
   ("#grid .opt .view", "カードの中の見本画面", ".opt .view"),
 ]),
}

JS = """
(parts) => {
  document.querySelectorAll('.dev').forEach(e => e.style.display = 'none');
  const W = innerWidth, H = innerHeight, out = [];
  for (const [sel, name, code] of parts) {
    const el = document.querySelector(sel); if (!el) continue;
    const r = el.getBoundingClientRect();
    if (r.width < 2 || r.height < 2 || r.top >= H || r.bottom <= 0) continue;
    const x0 = Math.max(0, r.left), y0 = Math.max(0, r.top), x1 = Math.min(W, r.right), y1 = Math.min(H, r.bottom);
    out.push({ name, code, x: x0 / W, y: y0 / H, w: (x1 - x0) / W, h: (y1 - y0) / H });
  }
  return out;
}
"""

srv = subprocess.Popen([sys.executable, "-m", "http.server", str(PORT), "-d", str(DIST)],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(1)
data = {"themes": [{"id": i, "name": n} for i, n in THEMES], "states": {}}
try:
    with sync_playwright() as p:
        b = p.chromium.launch()
        for key, st in STATES.items():
            data["states"][key] = {"url": st["url"], "parts": {}}
        for th, _ in THEMES:
            ctx = b.new_context(viewport={"width": 1280, "height": 720})
            ctx.add_init_script(f"localStorage.setItem('gate_theme','{th}')")
            pg = ctx.new_page()
            for key, st in STATES.items():
                sep = "&" if "?" in st["url"] else "?"
                pg.goto(f"http://localhost:{PORT}/{st['url']}{sep}theme={th}"); pg.wait_for_timeout(900)
                if key == "wait":
                    pg.fill("#purpose", "調べもの"); pg.click("#choices button:nth-child(3)"); pg.wait_for_timeout(200)
                parts = pg.evaluate(JS, st["parts"])
                for i, q in enumerate(parts, 1): q["n"] = i
                data["states"][key]["parts"][th] = parts
                pg.screenshot(path=str(ASSETS / f"{key}_{th}.jpg"), type="jpeg", quality=84)
            ctx.close()
        b.close()
finally:
    srv.terminate()

tpl = (HERE / "template.html").read_text()
(HERE / "pages_graph.html").write_text(tpl.replace("/*DATA*/null", json.dumps(data, ensure_ascii=False)))
print("ok", sum(len(v["parts"]) for v in data["states"].values()), "sets;", len(list(ASSETS.glob('*.jpg'))), "images")
