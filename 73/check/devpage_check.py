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

    # 締め出しが明ける(30分=30秒)
    t = time.time()
    page.wait_for_selector("#form:not([hidden])", timeout=40000)
    ok(True, f"30分(30秒)後に待機へ戻った ({time.time()-t:.0f}秒待ち)")
    ok(page.input_value("#purpose") == "", "入力欄は空")

    # to が x.com 以外 → トップへ
    page.goto(f"{BASE}?mock=idle&to=https://evil.example/")
    page.wait_for_selector("#form:not([hidden])", timeout=5000)
    ok(page.inner_text("#target") == "行き先: https://x.com/", "不正な to はトップに倒れる: " + page.inner_text("#target"))

    for l in logs: print("LOG", l)
    ok(not [l for l in logs if "pageerror" in l or l.startswith("error")], "コンソールにエラーなし")
    b.close()
sys.exit(1 if errors else 0)
