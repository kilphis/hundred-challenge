# /// script
# requires-python = ">=3.10"
# dependencies = ["requests"]
# ///
"""Sinsy で歌わせる画面(index.html)を出すローカルサーバー。

使い方: uv run serve.py [--port 8765] [--no-open]
画面から楽譜と声のつまみを受け取り、Sinsy の Web サービスに取り次いで wav を返す。
(ブラウザから直接 Sinsy を呼ぶと CORS で弾かれるので、この取り次ぎが要る)
127.0.0.1 だけで待ち受ける。楽譜は名工大の Sinsy サービスに送られる。
"""
import argparse
import json
import threading
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import requests

from score import to_musicxml

BASE = "https://sinsy.sp.nitech.ac.jp"
HERE = Path(__file__).parent
VOICES = {"m00003e_beta", "f00002e", "f00002e_dnn_beta5"}


def synthesize(req: dict) -> bytes:
    voice = req.get("voice", "m00003e_beta")
    if voice not in VOICES:
        raise ValueError(f"知らない声: {voice}")
    alpha = min(max(float(req.get("alpha", 0.55)), 0.45), 0.68)  # 0.7 以上は崩れる
    vib = min(max(float(req.get("vib", 1)), 0), 2)
    pitch = min(max(int(req.get("pitch", 0)), -24), 24)
    xml = to_musicxml(req["score"], int(req.get("bpm", 90)))
    r = requests.post(
        f"{BASE}/api/synthesize",
        files={"score": ("score.musicxml", xml.encode("utf-8"), "application/xml")},
        params={"voice_name": voice, "alpha": alpha, "vibpow": vib, "f0shift": pitch},
        timeout=180,
    )
    if r.status_code != 200:
        raise RuntimeError(f"Sinsy が {r.status_code} を返した: {r.text[:300]}")
    j = r.json()
    wav = (j.get("links") or {}).get("wav") or (j.get("files") or {}).get("resultWav")
    if not wav:
        raise RuntimeError("Sinsy の返事に wav がない")
    w = requests.get(wav if wav.startswith("http") else BASE + wav, timeout=180)
    w.raise_for_status()
    return w.content


class Handler(BaseHTTPRequestHandler):
    def _send(self, code: int, body: bytes, ctype: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        if self.path in ("/", "/index.html"):
            self._send(200, (HERE / "index.html").read_bytes(), "text/html; charset=utf-8")
        elif self.path == "/api/default-song":
            self._send(200, (HERE / "songs/twinkle.txt").read_bytes(), "text/plain; charset=utf-8")
        else:
            self._send(404, b"not found", "text/plain")

    def do_POST(self) -> None:
        if self.path != "/api/sing":
            return self._send(404, b"not found", "text/plain")
        try:
            n = int(self.headers.get("Content-Length", 0))
            if n > 200_000:
                raise ValueError("楽譜が大きすぎます")
            wav = synthesize(json.loads(self.rfile.read(n)))
            self._send(200, wav, "audio/wav")
        except (ValueError, KeyError) as e:  # 楽譜や値の誤り(利用者が直せる)
            self._send(400, json.dumps({"error": str(e)}, ensure_ascii=False).encode(), "application/json")
        except Exception as e:  # Sinsy 側や通信の失敗
            self._send(502, json.dumps({"error": str(e)}, ensure_ascii=False).encode(), "application/json")

    def log_message(self, fmt: str, *args) -> None:
        print(fmt % args)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--no-open", action="store_true")
    a = ap.parse_args()
    srv = ThreadingHTTPServer(("127.0.0.1", a.port), Handler)
    url = f"http://127.0.0.1:{a.port}/"
    print("開く:", url, "(止めるときは Ctrl+C)")
    if not a.no_open:
        threading.Timer(0.5, lambda: webbrowser.open(url)).start()
    srv.serve_forever()
