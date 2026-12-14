# /// script
# requires-python = ">=3.11"
# dependencies = ["playwright"]
# ///
"""check.sh から呼ぶ。x.com は自前の Service Worker でページを返すので、横取りルール(ネットワーク要求にだけ効く)を
素通りする。webNavigation の保険(background の guard)で、それでもゲートに飛ぶことを確かめる。"""
import sys, tempfile, threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from playwright.sync_api import sync_playwright

EXT = str(Path(__file__).resolve().parent.parent / "dist" / "test")
class H(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith("/sw.js"):
            ct, body = "text/javascript", """
self.addEventListener('install', e => { self.skipWaiting(); e.waitUntil(caches.open('c').then(c => c.add('/home'))); });
self.addEventListener('activate', e => e.waitUntil(clients.claim()));
self.addEventListener('fetch', e => { if (e.request.mode === 'navigate') e.respondWith(caches.match('/home').then(r => r || fetch(e.request))); });
"""
        elif self.path.startswith("/home"):
            ct, body = "text/html", "<title>fake x</title><h1>fake x</h1><script>navigator.serviceWorker.register('/sw.js')</script>"
        else:
            ct, body = "text/html", "<title>other</title>"
        self.send_response(200); self.send_header("Content-Type", ct); self.end_headers(); self.wfile.write(body.encode())
    def log_message(self, *a): pass
threading.Thread(target=ThreadingHTTPServer(("127.0.0.1", 8099), H).serve_forever, daemon=True).start()

FAKE = "http://fake-x.test:8099/home"
with sync_playwright() as p:
    ctx = p.chromium.launch_persistent_context(tempfile.mkdtemp(), channel="chromium", headless=True,
        args=[f"--disable-extensions-except={EXT}", f"--load-extension={EXT}",
              "--host-resolver-rules=MAP fake-x.test 127.0.0.1",
              "--unsafely-treat-insecure-origin-as-secure=http://fake-x.test:8099"])
    sw = ctx.service_workers[0] if ctx.service_workers else ctx.wait_for_event("serviceworker", timeout=15000)
    ext = sw.url.split("/")[2]
    sw.evaluate("() => new Promise(r => chrome.storage.local.set({dev: {minute_ms: 1000, domains: ['fake-x.test']}}, r))")
    g = ctx.new_page(); g.goto(f"chrome-extension://{ext}/gate.html"); g.wait_for_selector("#form:not([hidden])")
    rules = sw.evaluate("() => chrome.declarativeNetRequest.getDynamicRules()")
    print("rules", len(rules))
    # 許可中の状態を作る: ルールを外して fake x を開き、SW を登録してキャッシュさせる
    sw.evaluate("() => chrome.declarativeNetRequest.updateDynamicRules({removeRuleIds: [%d]})" % rules[0]["id"])
    pg = ctx.new_page(); pg.goto(FAKE); pg.wait_for_timeout(1500)
    print("SW controller:", pg.evaluate("!!navigator.serviceWorker.controller"), "| registrations:", pg.evaluate("navigator.serviceWorker.getRegistrations().then(r=>r.length)"))
    # ルールを戻す(待機に戻った状態)
    sw.evaluate("(r) => chrome.declarativeNetRequest.updateDynamicRules({removeRuleIds: [r.id], addRules: [r]})", rules[0])
    print("rules now", len(sw.evaluate("() => chrome.declarativeNetRequest.getDynamicRules()")))
    # A: 直打ち相当(ブラウザ起点の移動)
    pg2 = ctx.new_page()
    try: pg2.goto(FAKE)
    except Exception: pass  # 保険が移動を差し替えるので ERR_ABORTED になることがある
    pg2.wait_for_timeout(1000)
    a = pg2.url.startswith(f"chrome-extension://{ext}/gate.html?to="); print(("PASS " if a else "FAIL ") + "Service Worker が返すページへの直打ち → ゲートへ飛ぶ: " + pg2.url[:60])
    # B: リンククリック(別オリジンのページから)
    pg3 = ctx.new_page(); pg3.goto("http://127.0.0.1:8099/other")
    pg3.evaluate("document.body.innerHTML = '<a id=l href=\"%s\">go</a>'" % FAKE)
    pg3.click("#l"); pg3.wait_for_timeout(800)
    b = pg3.url.startswith(f"chrome-extension://{ext}/gate.html?to="); print(("PASS " if b else "FAIL ") + "同じページへのリンク → ゲートへ飛ぶ: " + pg3.url[:60])
    ctx.close()
    sys.exit(0 if a and b else 1)
