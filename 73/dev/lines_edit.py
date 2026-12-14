#!/usr/bin/env python3
"""セリフ編集ページの小さなサーバー(開発用)。
   uv run --no-project dev/lines_edit.py [--port 8074] [--open]
   GET / → lines_edit.html、GET /lines.json → static/defs/lines.json、PUT /lines.json → 検査して書き戻す。
   127.0.0.1 だけで待ち受ける。書くのは lines.json 1ファイルだけ。"""
import argparse, json, os, tempfile, webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
LINES = HERE.parent / "static" / "defs" / "lines.json"
SCENES = ("waiting", "open", "shut", "done")


def check(d):
    """形の検査。直せない形なら理由を返す"""
    def strs(v):
        return isinstance(v, list) and all(isinstance(s, str) for s in v)
    if not isinstance(d, dict):
        return "最上位がオブジェクトではありません"
    for k in (*SCENES, "night"):
        if k in d and not strs(d[k]):
            return f"{k} は文字列の配列にしてください"
    if "review_prompt" in d and not isinstance(d["review_prompt"], str):
        return "review_prompt は文字列です"
    bf = d.get("by_face", {})
    if not isinstance(bf, dict):
        return "by_face はオブジェクトです"
    for face, pools in bf.items():
        if not isinstance(pools, dict):
            return f"by_face.{face} はオブジェクトです"
        for k, v in pools.items():
            if k not in SCENES or not strs(v):
                return f"by_face.{face}.{k} が不正です"
    return None


class H(BaseHTTPRequestHandler):
    def _send(self, code, body, ctype="application/json; charset=utf-8"):
        b = body if isinstance(body, bytes) else body.encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(b)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(b)

    def do_GET(self):
        if self.path in ("/", "/index.html"):
            self._send(200, (HERE / "lines_edit.html").read_bytes(), "text/html; charset=utf-8")
        elif self.path == "/lines.json":
            self._send(200, LINES.read_bytes())
        else:
            self._send(404, '{"error":"not found"}')

    def do_PUT(self):
        if self.path != "/lines.json":
            return self._send(404, '{"error":"not found"}')
        try:
            d = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
        except ValueError:
            return self._send(400, '{"error":"JSON として読めません"}')
        bad = check(d)
        if bad:
            return self._send(400, json.dumps({"error": bad}, ensure_ascii=False))
        text = json.dumps(d, ensure_ascii=False, indent=2) + "\n"
        fd, tmp = tempfile.mkstemp(dir=LINES.parent, suffix=".tmp")
        with os.fdopen(fd, "w") as f:
            f.write(text)
        os.replace(tmp, LINES)
        self._send(200, '{"ok":true}')

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8074)
    ap.add_argument("--open", action="store_true")
    a = ap.parse_args()
    url = f"http://127.0.0.1:{a.port}/"
    print(f"セリフ編集: {url}  (書き込み先 {LINES})")
    if a.open:
        webbrowser.open(url)
    ThreadingHTTPServer(("127.0.0.1", a.port), H).serve_forever()
