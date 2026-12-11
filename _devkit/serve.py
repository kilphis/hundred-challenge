# /// script
# requires-python = ">=3.11"
# ///
"""静的なブラウザアプリの配信 + 開発モードの受け口(100日チャレンジ共通、day63 で作成)

  uv run _devkit/serve.py <配信するフォルダ> [--port 8000] [--develop] [--app 63] [--open]

- フォルダの中身をそのまま配信する。COOP/COEP ヘッダーを付ける(SharedArrayBuffer・WASM のスレッドが使える)
- --develop のときだけ:
    HTML の </head> の前に dev.js の <script> を差し込む(アプリ側は何も書かなくてよい)
    GET  /devkit/dev.js     … _devkit/dev.js を返す
    POST /devkit/save       … 記録(JSON)を <フォルダ>/feedback/<id>.json に保存
    GET  /devkit/log/<id>   … 保存した記録を返す(?replay=<id> の再生用)
- --open で既定のブラウザで開く
"""
import argparse
import json
import os
import subprocess
import re
import webbrowser
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

KIT = Path(__file__).resolve().parent


class Handler(SimpleHTTPRequestHandler):
    develop = False
    isolate = True  # False のときは COOP/COEP を付けない(YouTube などの外部 iframe を埋めるアプリ用)
    app = ""
    feedback: Path

    def end_headers(self):
        if self.isolate:
            self.send_header("Cross-Origin-Opener-Policy", "same-origin")
            self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def _send(self, code, body: bytes, ctype: str):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    @staticmethod
    def _safe(name: str) -> str:
        # 英数字と _ - だけ。フォルダの外を指せないようにする
        return re.sub(r"[^A-Za-z0-9_\-]", "", re.sub(r"\.json$", "", name))

    def do_GET(self):
        path = self.path.split("?")[0]
        if self.develop and path == "/devkit/dev.js":
            return self._send(200, (KIT / "dev.js").read_bytes(), "text/javascript; charset=utf-8")
        if self.develop and path.startswith("/devkit/log/"):
            f = self.feedback / (self._safe(path.rsplit("/", 1)[1]) + ".json")
            if f.exists():
                return self._send(200, f.read_bytes(), "application/json")
            return self._send(404, b'{"error":"no such log"}', "application/json")
        if self.develop and (path.endswith("/") or path.endswith(".html")):
            f = Path(self.translate_path(path))
            if f.is_dir():
                f = f / "index.html"
            if f.exists():
                tag = (f'<script src="/devkit/dev.js" data-app="{self.app}" '
                       f'data-save="/devkit/save" data-log="/devkit/log/"></script>')
                html = f.read_text(encoding="utf-8").replace("</head>", tag + "\n</head>", 1)
                return self._send(200, html.encode(), "text/html; charset=utf-8")
        return super().do_GET()

    def do_POST(self):
        if not (self.develop and self.path == "/devkit/save"):
            return self._send(404, b"", "text/plain")
        data = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
        self.feedback.mkdir(parents=True, exist_ok=True)
        f = self.feedback / (self._safe(str(data.get("id", "log"))) + ".json")
        f.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
        self._send(200, json.dumps({"ok": True, "file": str(f)}).encode(), "application/json")

    def log_message(self, fmt, *args):  # アクセスログは出さない
        pass


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("root")
    ap.add_argument("--port", type=int, default=8000)
    ap.add_argument("--develop", action="store_true")
    ap.add_argument("--app", default="")
    ap.add_argument("--open", action="store_true")
    ap.add_argument("--no-isolation", action="store_true", help="COOP/COEP を付けない(外部 iframe を埋めるとき)")
    a = ap.parse_args()
    root = Path(a.root).resolve()
    Handler.develop = a.develop
    Handler.isolate = not a.no_isolation
    Handler.app = a.app or root.name
    Handler.feedback = root / "feedback"
    srv = ThreadingHTTPServer(("127.0.0.1", a.port), partial(Handler, directory=str(root)))
    url = f"http://localhost:{a.port}/"
    print(f"{url}  ({'開発モード: 記録は ' + str(Handler.feedback) if a.develop else 'ふつう'})  Ctrl-C で止める")
    if a.open:
        if os.environ.get("DEVKIT_APP_WINDOW"):  # rec から起動されたとき: 撮れるように Chrome の専用窓で
            subprocess.Popen([str(KIT / "rec" / "appwin.sh"), url])
        else:
            webbrowser.open(url)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
