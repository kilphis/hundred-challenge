# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
"""落ちた・止まった対局を、KIF の N 手目までから時計つきで再開する。サーバーは先に ./run.sh で起動しておく。

    uv run --no-project resume.py saved_games/xxx.kif --upto 34 --side white --main 5 --byo 30

--side は「ホスト(あなた)の側」。棋譜の先手が友人なら white。各手の消費時間(棋譜の ( 0:05/… の左側)から持ち時間を計算し直す。
出てきた「ホスト用リンク」を、あなたのブラウザで開く(席のトークンが入る)。友人には「友人用リンク」を送る。
"""
import argparse
import json
import sys
import urllib.error
import urllib.request

ap = argparse.ArgumentParser()
ap.add_argument("kif")
ap.add_argument("--upto", type=int, required=True, help="何手目まで復元するか")
ap.add_argument("--side", choices=["black", "white"], required=True, help="ホスト(あなた)の側")
ap.add_argument("--main", type=int, default=5, help="持ち時間(分)")
ap.add_argument("--byo", type=int, default=30, help="秒読み(秒)")
ap.add_argument("--port", type=int, default=8088)
a = ap.parse_args()

base = f"http://localhost:{a.port}"
body = json.dumps({"text": open(a.kif, encoding="utf-8").read(), "upto": a.upto, "side": a.side, "main_min": a.main, "byo_sec": a.byo}).encode()
req = urllib.request.Request(base + "/api/resume", body, {"content-type": "application/json"})
try:
    r = json.load(urllib.request.urlopen(req))
    info = json.load(urllib.request.urlopen(base + "/api/info"))
except urllib.error.HTTPError as e:
    sys.exit(f"失敗 ({e.code}): {e.read().decode()}")
except urllib.error.URLError as e:
    sys.exit(f"サーバーに届きません(./run.sh で起動していますか?): {e.reason}")

print(f"{a.upto} 手目まで復元しました(部屋 {r['id']})\n")
print(f"ホスト用リンク(あなたのブラウザで): {base}/?r={r['id']}&t={r['token']}")
for name, u in (("友人用(インターネット)", info.get("public")), ("友人用(同じ Wi-Fi)", info.get("lan"))):
    if u:
        print(f"{name}: {u}/?r={r['id']}")
