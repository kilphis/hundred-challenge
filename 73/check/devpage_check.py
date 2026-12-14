# /// script
# requires-python = ">=3.11"
# dependencies = ["playwright"]
# ///
"""ゲートページを拡張の外(開発モード)で通しで確かめる。1分=1秒。
check.sh から呼ぶ(配信は serve.py。単独なら GATE_BASE=http://localhost:ポート)"""
import sys, time
from playwright.sync_api import sync_playwright

import os
BASE = os.environ.get("GATE_BASE", "http://localhost:8073") + "/gate.html"
TO = "https://x.com/home?a=1&b=2"
errors = []

def ok(cond, msg):
    print(("PASS " if cond else "FAIL ") + msg)
    if not cond:
        errors.append(msg)

with sync_playwright() as p:
    b = p.chromium.launch()
    page = b.new_page(viewport={"width": 900, "height": 640})
    logs = []
    page.on("console", lambda m: logs.append(f"{m.type}: {m.text}") if m.type in ("error", "warning") else None)
    page.on("pageerror", lambda e: logs.append(f"pageerror: {e}"))

    page.goto(f"{BASE}?mock=idle&fast=1&to={TO}")
    page.wait_for_selector("#form:not([hidden])", timeout=5000)
    ok(True, "待機: フォームが出た")
    lit = page.evaluate("""() => { const c = document.getElementById('girl'); const d = c.getContext('2d').getImageData(0,0,c.width,c.height).data; let n=0; for (let i=3;i<d.length;i+=4) if (d[i]) n++; return [c.width, c.height, n, c.dataset.face]; }""")
    ok(lit[0] == 256 and lit[1] == 456 and lit[2] > 2000, f"娘が描かれた canvas={lit[0]}x{lit[1]} 塗りdot={lit[2]} 表情={lit[3]}")
    ok(page.inner_text("#line").strip() != "", "セリフ: " + page.inner_text("#line"))
    ok(page.is_disabled("#enter"), "目的も分数も無いと「入る」は押せない")
    page.fill("#purpose", "返信を1件だけ")
    ok(page.is_disabled("#enter"), "分数が無いと押せない")
    page.click("button.pick >> text=5分")
    ok(not page.is_disabled("#enter"), "目的+分数で押せる")
    page.click("#enter")
    page.wait_for_selector("#dev-nav:not([hidden])", timeout=5000)
    nav = page.inner_text("#dev-nav")
    ok(TO in nav, "入る → 元の行き先へ(& を含む URL が欠けない): " + nav)
    info = page.inner_text("#dev-info")
    ok("素通し" in info and "5m" in info, "許可: 横取りを外し、バッジ 5m: " + info)

    # 許可中にゲートを直接開く
    page.goto(f"{BASE}?to={TO}")
    page.wait_for_selector("#open:not([hidden])", timeout=5000)
    ok("あと" in page.inner_text("#open-left") and "返信を1件だけ" in page.inner_text("#open-purpose"), "許可中の表示: " + page.inner_text("#open-left"))

    # 許可が切れて締め出し(5分=5秒)
    page.wait_for_selector("#shut:not([hidden])", timeout=12000)
    ok(page.is_hidden("#form"), "締め出し: 入力欄なし")
    ok("あと" in page.inner_text("#shut-left"), "締め出し表示: " + page.inner_text("#shut-left") + " / " + page.inner_text("#line"))
    info = page.inner_text("#dev-info")
    ok("ブロック中" in info, "締め出し: 横取りが戻った: " + info)

    # お疲れ様でした → 目的を達成できたかの振り返り(打つと自動保存)
    page.wait_for_selector("#review:not([hidden])", timeout=3000)
    ok("返信を1件だけ" in page.inner_text("#review-title"), "振り返り欄の見出しに目的: " + page.inner_text("#review-title"))
    ok(any(w in page.inner_text("#line") for w in ("お疲れ様",)), "締め出し直後のセリフは「お疲れ様」系: " + page.inner_text("#line"))
    page.fill("#reflection", "できた。次は先に目的を絞る")
    page.wait_for_function("document.getElementById('review-status').textContent.includes('保存しました')", timeout=4000)
    log = page.evaluate("JSON.parse(localStorage.getItem('x_gate_dev:log'))")
    ok(log[-1].get("reflection") == "できた。次は先に目的を絞る" and log[-1]["purpose"] == "返信を1件だけ", "振り返りがログに保存された: " + str(log[-1]))
    page.goto(f"{BASE}?to={TO}")
    page.wait_for_selector("#review:not([hidden])", timeout=5000)
    ok(page.input_value("#reflection") == "できた。次は先に目的を絞る", "開き直しても振り返りが残っている")
    page.wait_for_timeout(3500)
    ok(page.input_value("#reflection") == "できた。次は先に目的を絞る", "ポーリングで入力欄が書き換わらない")

    # 締め出しが明ける(30分=30秒)
    t = time.time()
    page.wait_for_selector("#form:not([hidden])", timeout=40000)
    ok(True, f"30分(30秒)後に待機へ戻った ({time.time()-t:.0f}秒待ち)")
    ok(page.input_value("#purpose") == "", "入力欄は空")
    ok(page.is_visible("#review"), "同じタブで締め出しから待機に変わっても、書いていた欄は消えない")
    page.goto(f"{BASE}?to={TO}")
    page.wait_for_selector("#form:not([hidden])", timeout=5000)
    page.wait_for_timeout(500)
    ok(page.is_hidden("#review"), "書き終えた回は、開き直した待機では振り返り欄を出さない")


    # 前回の振り返りが未記入のまま待機に戻ったときは、フォームの上に出る(入るのは止めない)
    page.goto(f"{BASE}?mock=review&to={TO}")
    page.wait_for_selector("#form:not([hidden])", timeout=5000)
    page.wait_for_selector("#review:not([hidden])", timeout=3000)
    ok(not page.is_disabled("#purpose"), "未記入の振り返りは入口を止めない(待機+振り返り欄)")
    page.fill("#reflection", "書き始めた")
    page.wait_for_timeout(2500)
    ok(page.is_visible("#review") and page.input_value("#reflection") == "書き始めた", "書き始めても欄は消えない・文字も消えない")

    # to が x.com 以外 → トップへ
    page.goto(f"{BASE}?mock=idle&to=https://evil.example/")
    page.wait_for_selector("#form:not([hidden])", timeout=5000)
    ok(page.inner_text("#target") == "行き先: https://x.com/", "不正な to はトップに倒れる: " + page.inner_text("#target"))

    # テーマ(見た目)4つ: 通る・娘の拡大率がテーマで変わる・設定ページで選ぶと写しに残る
    scales = {}
    for t in "abcd":
        page.goto(f"{BASE}?mock=idle&theme={t}")
        page.wait_for_selector("#form:not([hidden])", timeout=5000)
        scales[t] = page.evaluate("document.getElementById('girl').width / 64")
        ok(page.evaluate("document.getElementById('page').dataset.theme") == t and page.is_visible("#enter") and page.is_visible("#purpose"), f"テーマ {t}: 入力欄と「入る」が見える")
    ok(scales == {"a": 4, "b": 4, "c": 3, "d": 3}, f"娘の拡大率はテーマの CSS が決める: {scales}")
    page.goto(BASE.replace("gate.html", "options.html"))
    page.wait_for_selector(".opt .page canvas", timeout=5000)
    ok(page.locator(".opt").count() == 4, "設定ページに見本が4つ")
    page.click(".opt[data-id=c]")
    ok(page.evaluate("localStorage.getItem('gate_theme')") == "c", "選ぶと写し(localStorage)に残る")
    page.goto(f"{BASE}?mock=idle")
    page.wait_for_selector("#form:not([hidden])", timeout=5000)
    ok(page.evaluate("document.getElementById('page').dataset.theme") == "c", "次にゲートを開くと選んだテーマ")
    page.evaluate("localStorage.removeItem('gate_theme')")

    for l in logs: print("LOG", l)
    ok(not [l for l in logs if "pageerror" in l or l.startswith("error")], "コンソールにエラーなし")
    b.close()
sys.exit(1 if errors else 0)
