# /// script
# requires-python = ">=3.11"
# dependencies = ["playwright"]
# ///
"""記録(dev.js が保存した JSON)を再生して、メモの瞬間を撮る / 再生全体を動画にする。

    uv run _devkit/capture.py <アプリのURL> <記録.json> --notes <出力フォルダ>
    uv run _devkit/capture.py <アプリのURL> <記録.json> --video <出力.webm>

- ウィンドウは開かない(headless)。アプリのサーバーは先に --develop で起動しておく
- 再生は URL に ?replay=<記録のid> を付けて開くだけ。操作を流すのは dev.js
- サーバーに状態があるアプリ(day62 のログイン・1日1回)は、記録したときと同じ状態の DB で再生する
  (例: day62 は ./run.sh --develop --fresh で空の DB にしてから)
- まだ実時間で再生する(1フレームずつ進めて撮る方式は未実装)。コマ落ちはありうる
"""
import argparse
import json
import shutil
import sys
import time
from pathlib import Path

from playwright.sync_api import Error, sync_playwright


def state(page):
    try:
        return page.evaluate("() => window.__devkit && {seg: __devkit.seg, frame: __devkit.frame, done: __devkit.done}")
    except Error:
        return None  # ページ遷移の途中


def wait_until(page, pred, timeout):
    end = time.time() + timeout
    while time.time() < end:
        s = state(page)
        if s and pred(s):
            return s
        time.sleep(0.03)
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("url")
    ap.add_argument("log", type=Path)
    ap.add_argument("--notes", type=Path, help="メモの瞬間の静止画を置くフォルダ")
    ap.add_argument("--video", type=Path, help="再生全体の動画(.webm)")
    ap.add_argument("--timeout", type=float, default=120)
    a = ap.parse_args()
    if not (a.notes or a.video):
        ap.error("--notes か --video のどちらかを付ける")

    log = json.loads(a.log.read_text())
    rid = log["id"]
    first = log["pages"][0]
    size = {"width": first.get("w", 1280), "height": first.get("h", 800)}
    sep = "&" if "?" in a.url else "?"

    with sync_playwright() as p:
        browser = p.chromium.launch()
        opts = {"viewport": size}
        if a.video:
            tmp = a.video.parent / f".video_{rid}"
            opts |= {"record_video_dir": str(tmp), "record_video_size": size}
        ctx = browser.new_context(**opts)
        page = ctx.new_page()
        page.goto(f"{a.url}{sep}replay={rid}")

        if a.notes:
            a.notes.mkdir(parents=True, exist_ok=True)
            notes = sorted(log.get("notes", []), key=lambda n: (n["seg"], n["f"]))
            for i, n in enumerate(notes, 1):
                hit = wait_until(page, lambda s: s["seg"] > n["seg"] or (s["seg"] == n["seg"] and s["frame"] >= n["f"]), a.timeout)
                if not hit:
                    print(f"  ✗ メモ{i} の瞬間に届かなかった: {n['text'][:30]}", file=sys.stderr)
                    continue
                out = a.notes / f"{rid}_note{i:02d}.png"
                page.screenshot(path=str(out))
                print(f"  📷 {out}  (p{n['seg']} f{n['f']}) {n['text'][:40]}")

        done = wait_until(page, lambda s: s["done"], a.timeout)
        print("再生おわり" if done else "再生が終わらなかった(timeout)")
        ctx.close()
        if a.video:
            vids = sorted(tmp.glob("*.webm"))
            if vids:
                a.video.parent.mkdir(parents=True, exist_ok=True)
                shutil.move(str(vids[-1]), a.video)
                print(f"  🎞  {a.video}")
            shutil.rmtree(tmp, ignore_errors=True)
        browser.close()


if __name__ == "__main__":
    main()
