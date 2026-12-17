# /// script
# requires-python = ">=3.11"
# ///
"""レシート冷蔵庫(Safari 版)の配信 + 読み取り API。標準ライブラリだけで動く。

  GET  /api/samples            同梱サンプルの一覧
  POST /api/parse?sample=NAME  サンプルを読む
  POST /api/parse              本文の画像を読む(iPad の Safari から送る)
読み取りは Mac の Apple Vision(receipt-cli)が行う。画像は data/ に置く。
"""
import json, os, secrets, socket, subprocess, sys, time
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

WEB = Path(__file__).resolve().parent
CLI = WEB.parent / ".build" / "release" / "receipt-cli"
DATA = WEB / "data"
SAMPLES = WEB / "samples"
MAX_BYTES = 30 * 1024 * 1024


def read_receipt(src: Path, out_id: str) -> dict:
    DATA.mkdir(exist_ok=True)
    out = DATA / f"{out_id}.jpg"
    p = subprocess.run([str(CLI), "parse", "--json", str(src), "--out-image", str(out)],
                       capture_output=True, text=True, timeout=120)
    if p.returncode != 0:
        raise RuntimeError(p.stderr.strip() or "receipt-cli が失敗しました")
    d = json.loads(p.stdout)
    d["id"], d["image"] = out_id, f"data/{out_id}.jpg"
    return d


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=str(WEB), **k)

    def _json(self, obj, code=200):
        body = json.dumps(obj, ensure_ascii=False).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if urlparse(self.path).path == "/api/samples":
            names = sorted(p.stem for p in SAMPLES.glob("*.jpg")) if SAMPLES.is_dir() else []
            return self._json(names)
        super().do_GET()

    def do_POST(self):
        u = urlparse(self.path)
        if u.path != "/api/parse":
            return self._json({"error": "not found"}, 404)
        try:
            q = parse_qs(u.query)
            if "sample" in q:
                name = os.path.basename(q["sample"][0])
                src = SAMPLES / f"{name}.jpg"
                if not src.is_file():
                    return self._json({"error": "サンプルがありません"}, 404)
                return self._json(read_receipt(src, f"s_{name}"))
            n = int(self.headers.get("Content-Length", 0))
            if not 0 < n <= MAX_BYTES:
                return self._json({"error": "画像の大きさが範囲外です"}, 413)
            rid = f"u_{time.strftime('%Y%m%d_%H%M%S')}_{secrets.token_hex(2)}"
            DATA.mkdir(exist_ok=True)
            raw = DATA / f"{rid}.orig"
            raw.write_bytes(self.rfile.read(n))
            try:
                return self._json(read_receipt(raw, rid))
            finally:
                raw.unlink(missing_ok=True)
        except Exception as e:  # 画面にそのまま出す
            return self._json({"error": str(e)}, 500)

    def log_message(self, fmt, *args):
        sys.stderr.write("  " + fmt % args + "\n")


def lan_ip() -> str:
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("10.255.255.255", 1))
        return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        s.close()


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "8780"))
    if not CLI.exists():
        sys.exit(f"{CLI} がありません。先に swift build -c release を実行してください。")
    print(f"iPad の Safari で開く:  http://{lan_ip()}:{port}/   (Mac と同じ Wi-Fi)")
    print(f"この Mac で開く:        http://localhost:{port}/")
    ThreadingHTTPServer(("0.0.0.0", port), Handler).serve_forever()
