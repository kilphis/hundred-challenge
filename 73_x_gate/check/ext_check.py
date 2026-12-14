# /// script
# requires-python = ">=3.11"
# dependencies = ["playwright"]
# ///
"""check.sh から呼ぶ(単独なら 73/ で ./build.sh test のあとに uv run check/ext_check.py)。
Chrome 拡張(dist/test)を headless Chromium に読み込んで、入口から締め出し明けまで通す。
本物の x.com には繋がない。fake-x.test を 127.0.0.1 に向け、時間は 1分=1秒。"""
import sys, tempfile, threading, time
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from playwright.sync_api import sync_playwright

EXT = str((Path(__file__).resolve().parent.parent / "dist" / "test"))
errors = []

def ok(cond, msg):
    print(("PASS " if cond else "FAIL ") + msg, flush=True)
    if not cond: errors.append(msg)

class H(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200); self.send_header("Content-Type", "text/html; charset=utf-8"); self.end_headers()
        self.wfile.write("<title>fake x</title><h1>fake x</h1>".encode())
    def log_message(self, *a): pass
srv = HTTPServer(("127.0.0.1", 8099), H)
threading.Thread(target=srv.serve_forever, daemon=True).start()

FAKE = "http://fake-x.test:8099/home?x=1&y=2"

with sync_playwright() as p:
    ctx = p.chromium.launch_persistent_context(
        tempfile.mkdtemp(), channel="chromium", headless=True,
        args=[f"--disable-extensions-except={EXT}", f"--load-extension={EXT}",
              "--host-resolver-rules=MAP fake-x.test 127.0.0.1"])
    sw = ctx.service_workers[0] if ctx.service_workers else ctx.wait_for_event("serviceworker", timeout=15000)
    ext_id = sw.url.split("/")[2]
    gate_url = f"chrome-extension://{ext_id}/gate.html"
    print("extension id", ext_id, flush=True)
    logs = []
    ctx.on("console", lambda m: logs.append(f"{m.type}: {m.text}") if m.type == "error" else None)

    # 開発用の差し替え(1分=1秒・対象は fake-x.test)。ゲートを開くと背景が辻褄を合わせて横取りルールを入れる
    sw.evaluate("""() => new Promise(r => chrome.storage.local.set({dev: {minute_ms: 1000, domains: ['fake-x.test']}}, r))""")
    page = ctx.new_page()
    page.goto(gate_url)
    page.wait_for_selector("#form:not([hidden])", timeout=8000)
    ok(True, "拡張のゲートページが開き、待機のフォームが出た")
    rules = sw.evaluate("() => chrome.declarativeNetRequest.getDynamicRules()")
    ok(len(rules) == 1 and rules[0]["condition"]["requestDomains"] == ["fake-x.test"], f"横取りルール1本(対象 fake-x.test): {rules[0]['condition'] if rules else rules}")

    # 見た目(テーマ): storage.local の theme が効く / 別タブで変えると開いているゲートが読み直す / 設定ページが開く
    ok(page.evaluate("document.getElementById('page').dataset.theme") == "a", "既定のテーマは a")
    with page.expect_navigation():
        sw.evaluate("""() => new Promise(r => chrome.storage.local.set({theme: 'd'}, r))""")
    page.wait_for_selector("#form:not([hidden])", timeout=8000)
    ok(page.evaluate("document.getElementById('page').dataset.theme") == "d" and page.evaluate("document.getElementById('girl').width") == 64 * 3, "storage の theme=d → 読み直して d(娘の拡大率も3)")
    opt = ctx.new_page()
    opt.goto(f"chrome-extension://{ext_id}/options.html")
    opt.wait_for_selector(".opt .page canvas", timeout=8000)
    opt.click(".opt[data-id=b]")
    opt.wait_for_timeout(400)
    ok(sw.evaluate("() => new Promise(r => chrome.storage.local.get('theme', v => r(v.theme)))") == "b", "設定ページで選ぶと storage.local の theme が変わる")
    opt.close()
    page.wait_for_function("document.getElementById('page').dataset.theme === 'b'", timeout=8000)
    ok(True, "開いていたゲートが b に切り替わった")
    sw.evaluate("""() => new Promise(r => chrome.storage.local.remove('theme', r))""")

    # 1) 入口が横取りされる
    page.goto(FAKE)
    ok(page.url.startswith(gate_url + "?to=" + FAKE), "fake-x.test を開く → ゲートへ飛ばされる(to は元の URL そのまま): " + page.url)
    page.wait_for_selector("#form:not([hidden])", timeout=8000)
    ok(page.inner_text("#target") == "行き先: " + FAKE, "ゲートの行き先表示: " + page.inner_text("#target"))
    face1 = page.evaluate("document.getElementById('girl').dataset.face")

    # 2) 目的と分数を答えて入る
    page.fill("#purpose", "テスト")
    page.click("button.pick >> text=5分")
    page.click("#enter")
    page.wait_for_url(FAKE, timeout=8000)
    ok(page.title() == "fake x", "入る → 元の URL へ通る")
    badge = sw.evaluate("() => new Promise(r => chrome.action.getBadgeText({}, r))")
    ok(badge.endswith("m"), f"バッジに残り時間: {badge}")
    ok(sw.evaluate("() => chrome.declarativeNetRequest.getDynamicRules()") == [], "許可中は横取りルールが無い")

    # 3) 許可中は別タブでも素通し
    page2 = ctx.new_page()
    page2.goto(FAKE)
    ok(page2.title() == "fake x", "許可中は新しいタブでも素通し")

    # 4) 5分(=5秒)で切れる → 開いているタブがゲートへ追い出される
    page2.wait_for_url(lambda u: u.startswith(gate_url), timeout=12000)
    ok(True, "切れた瞬間、開いていたタブがゲートへ追い出された: " + page2.url[:90])
    page.wait_for_url(lambda u: u.startswith(gate_url), timeout=5000)
    ok(True, "もう1つのタブも追い出された")
    page2.wait_for_selector("#shut:not([hidden])", timeout=5000)
    ok(page2.is_hidden("#form"), "締め出し: 入力欄なし。" + page2.inner_text("#shut-left"))
    rules = sw.evaluate("() => chrome.declarativeNetRequest.getDynamicRules()")
    ok(len(rules) == 1, "横取りルールが戻った")

    # 5') お疲れ様でした → 振り返り(拡張の storage に保存される)
    page2.wait_for_selector("#review:not([hidden])", timeout=5000)
    ok("テスト" in page2.inner_text("#review-title"), "振り返り欄の見出しに目的: " + page2.inner_text("#review-title"))
    page2.fill("#reflection", "拡張の中で書いた振り返り")
    page2.wait_for_selector("#review-status:has-text('保存しました')", timeout=5000)
    log = sw.evaluate("() => new Promise(r => chrome.storage.local.get(['log'], x => r(x.log)))")
    ok(log[-1].get("reflection") == "拡張の中で書いた振り返り" and log[-1]["purpose"] == "テスト", "振り返りが storage.local の log に入った: " + str(log[-1]))

    # 5) 締め出し中に開いてもゲート(延長なし)
    page3 = ctx.new_page()
    page3.goto(FAKE)
    page3.wait_for_selector("#shut:not([hidden])", timeout=8000)
    ok(page3.url.startswith(gate_url + "?to="), "締め出し中に開くとゲート")
    page3.close(); page2.close()

    # 6) 30分(=30秒)後に待機へ
    t = time.time()
    page.wait_for_selector("#form:not([hidden])", timeout=45000)
    ok(True, f"締め出しが明けて待機に戻った({time.time()-t:.0f}秒待ち)")
    page.goto(FAKE)
    ok(page.url.startswith(gate_url + "?to="), "明けたあとは、また入口で止まる")
    badge = sw.evaluate("() => new Promise(r => chrome.action.getBadgeText({}, r))")
    ok(badge == "", f"待機のバッジは空: '{badge}'")

    # 7) 不正な to ではゲートが x.com 系以外へ飛ばさない
    page.goto(f"{gate_url}?to=https://evil.example/steal")
    page.wait_for_selector("#form:not([hidden])", timeout=8000)
    ok(page.inner_text("#target") == "行き先: https://fake-x.test/", "to が対象外なら対象ドメインのトップ: " + page.inner_text("#target"))

    for l in logs: print("LOG", l)
    ctx.close()
srv.shutdown()
sys.exit(1 if errors else 0)
