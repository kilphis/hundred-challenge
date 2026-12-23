"""二人羽織の作文のブラウザ版。端末版(app.py)と同じ story.py・ollama_client.py・defs.py を使う。

標準ライブラリの http.server だけで動く(依存を足さない)。状態はサーバー側の1つの Story が持つ
(ひとり用)。規則(自分の文を挟まないと案が出ない)は story.py が守るので、ここでは通すだけ。

  ./run.sh --web [--port 8089] [--develop] [--open] [--mode essay] [--model NAME]
"""
from __future__ import annotations

import asyncio
import json
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

import defs
from ollama_client import FakeClient, OllamaClient, gen_all
from story import FORESIGHT, GEN, PICK, WRITE, RuleError, Story

HERE = Path(__file__).resolve().parent
WEB = HERE / "web"
DEVKIT = HERE.parent / "_devkit"                 # 日フォルダの隣(改名しても相対で届く)
CTYPES = {".html": "text/html; charset=utf-8", ".css": "text/css; charset=utf-8",
          ".js": "text/javascript; charset=utf-8"}


class Session:
    """ひとり分の状態。操作は lock の中で行う。"""

    def __init__(self, make_client, model: str, mode: str, store_dir: Path) -> None:
        self.make_client, self.model, self.store_dir = make_client, model, store_dir
        self.lock = threading.Lock()
        self.cancel = threading.Event()
        self.story = Story(model=model, mode=mode)
        self.notice = ""

    def new(self) -> None:
        self.story = Story(model=self.model, mode=self.story.mode)
        self.notice = ""

    def save(self) -> None:
        if self.story.turns:
            self.story.save(self.store_dir)

    def view(self) -> dict:
        s, m = self.story, defs.mode_of(self.story.mode)
        return {
            "title": defs.TITLE, "model": s.model, "mode": s.mode, "pane": m["pane"],
            "modes": [{"key": k, "label": v["label"]} for k, v in defs.MODES.items()],
            "mode_locked": bool(s.turns) or s.state != WRITE,
            "state": s.state, "foresight": s.foresight, "notice": self.notice,
            "turns": [{"n": t.n, "author": t.author, "text": t.text,
                       "edited": bool(t.edited_from)} for t in s.turns],
            "candidates": [{"key": c["key"], "label": c["label"], "text": c["text"]}
                           for c in s.candidates],
            "directions": [{"key": d[0], "label": d[1]} for d in m["directions"]],
            "own": s.pending_own, "own_label": defs.OWN_LABEL,
            "min_chars": defs.MIN_USER_CHARS, "need_hint": defs.NEED_HINT,
            "foresight_prompt": defs.FORESIGHT_PROMPT, "lock_hint": defs.LOCK_HINT,
            "slow_seconds": defs.SLOW_WARN_SECONDS, "slow_hint": defs.SLOW_HINT,
            "stats": s.stats(), "can_undo": defs.ALLOW_UNDO and bool(s._undo),
        }

    # ---- 操作(RuleError は notice に入れて返す) ----
    def act(self, name: str, body: dict) -> None:
        s = self.story
        self.notice = ""
        try:
            if name == "submit":
                text = str(body.get("text", ""))
                if s.state == WRITE:
                    s.submit_user(text)
                elif s.state == FORESIGHT:
                    s.submit_own(text)
                else:
                    raise RuleError("いまは文を書く番ではありません")
            elif name == "pick":
                s.pick(int(body.get("i", 0)), edited=body.get("edited"))
            elif name == "cancel":
                self.cancel.set()
                s.abort_gen()
            elif name == "foresight":
                if s.state != WRITE:
                    raise RuleError("先書きの切替はターンの途中ではできません")
                s.foresight = not s.foresight
            elif name == "mode":
                if s.turns or s.state != WRITE:
                    raise RuleError(defs.MODE_LOCK_HINT)
                if body.get("mode") in defs.MODES:
                    s.mode = body["mode"]
            elif name == "undo":
                self.cancel.set()
                s.abort_gen()
                s.undo()
            elif name == "new":
                self.new()
                return
            else:
                raise RuleError("知らない操作です")
        except (RuleError, ValueError) as e:
            self.notice = str(e)
            return
        self.save()

    # ---- 生成(SSE の中で呼ぶ) ----
    def generate(self, emit) -> None:
        """GEN 状態なら3案を作り、流れる途中の文を emit(i, text) で送る。終わったら状態に反映する。"""
        with self.lock:
            if self.story.state != GEN:
                return
            text, mode = self.story.text(), self.story.mode
            self.cancel.clear()

        async def run():
            client = self.make_client()
            latest: dict[int, str] = {}
            sent: dict[int, str] = {}
            task = asyncio.ensure_future(
                gen_all(client, text, lambda i, s: latest.__setitem__(i, s), mode))
            def flush() -> None:
                for i, s in list(latest.items()):
                    if sent.get(i) != s:
                        emit(i, s)
                        sent[i] = s

            try:
                while not task.done():
                    if self.cancel.is_set():
                        task.cancel()
                        return None
                    flush()
                    await asyncio.wait({task}, timeout=defs.STREAM_FLUSH_SECONDS)
                flush()
                return task.result()
            except OSError:                       # 画面が閉じられた
                task.cancel()
                return None
            finally:
                if hasattr(client, "aclose"):
                    await client.aclose()

        cands = asyncio.run(run())
        with self.lock:
            if cands is None or self.story.state != GEN:
                self.story.abort_gen()
                return
            if all(not c.ok for c in cands) and any(c.error and c.error != "bad" for c in cands):
                self.notice = defs.SERVER_FAIL
            self.story.set_candidates([{"key": c.key, "label": c.label, "text": c.text if c.ok else "",
                                        "temp": c.temp, "ms": c.ms} for c in cands])
            self.save()


class Handler(BaseHTTPRequestHandler):
    sess: Session
    develop = False
    app = "89"
    feedback = HERE / "feedback"

    def log_message(self, *a) -> None:
        pass

    def _send(self, code: int, body: bytes, ctype: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _json(self, obj: dict, code: int = 200) -> None:
        self._send(code, json.dumps(obj, ensure_ascii=False).encode(), "application/json; charset=utf-8")

    @staticmethod
    def _safe(name: str) -> str:
        return "".join(c for c in name if c.isalnum() or c in "-_") or "log"

    def do_GET(self) -> None:
        path = urlparse(self.path).path
        if path == "/api/state":
            with self.sess.lock:
                return self._json(self.sess.view())
        if path == "/api/gen":
            return self._sse()
        if self.develop and path == "/devkit/dev.js":
            return self._send(200, (DEVKIT / "dev.js").read_bytes(), CTYPES[".js"])
        if self.develop and path.startswith("/devkit/log/"):
            f = self.feedback / (self._safe(path.rsplit("/", 1)[1]) + ".json")
            return self._send(200, f.read_bytes(), "application/json") if f.exists() \
                else self._send(404, b"{}", "application/json")
        name = "index.html" if path in ("/", "") else path.lstrip("/")
        f = (WEB / name).resolve()
        if WEB not in f.parents or not f.is_file():
            return self._send(404, b"not found", "text/plain")
        body = f.read_bytes()
        if self.develop and f.name == "index.html":
            tag = (f'<script src="/devkit/dev.js" data-app="{self.app}" '
                   f'data-save="/devkit/save" data-log="/devkit/log/"></script>')
            body = body.replace(b"</head>", tag.encode() + b"</head>")
        self._send(200, body, CTYPES.get(f.suffix, "application/octet-stream"))

    def do_POST(self) -> None:
        path = urlparse(self.path).path
        raw = self.rfile.read(int(self.headers.get("Content-Length") or 0) or 0)
        try:
            body = json.loads(raw or b"{}")
        except ValueError:
            return self._json({"error": "bad json"}, 400)
        if self.develop and path == "/devkit/save":
            self.feedback.mkdir(exist_ok=True)
            (self.feedback / (self._safe(str(body.get("id", "log"))) + ".json")).write_text(
                json.dumps(body, ensure_ascii=False), "utf-8")
            return self._json({"ok": True})
        if path.startswith("/api/"):
            name = path[5:]
            if name == "cancel":                  # 生成中の SSE 側が lock を持つので、取らずに止める
                self.sess.act(name, body)
            else:
                with self.sess.lock:
                    self.sess.act(name, body)
            with self.sess.lock:
                return self._json(self.sess.view())
        self._send(404, b"not found", "text/plain")

    def _sse(self) -> None:
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Cache-Control", "no-store")
        self.end_headers()

        def write(event: str, data: dict) -> None:
            self.wfile.write(f"event: {event}\ndata: {json.dumps(data, ensure_ascii=False)}\n\n".encode())
            self.wfile.flush()

        try:
            self.sess.generate(lambda i, s: write("partial", {"i": i, "text": s}))
            with self.sess.lock:
                write("done", self.sess.view())
        except OSError:
            self.sess.cancel.set()
            with self.sess.lock:
                self.sess.story.abort_gen()


def make_server(sess: Session, port: int, develop: bool = False) -> ThreadingHTTPServer:
    handler = type("H", (Handler,), {"sess": sess, "develop": develop})
    srv = ThreadingHTTPServer(("127.0.0.1", port), handler)
    srv.daemon_threads = True
    return srv


def serve(model: str, mode: str, port: int, develop: bool, open_browser: bool,
          fake: bool = False) -> None:
    make_client = (lambda: FakeClient(delay=0.15)) if fake else (lambda: OllamaClient(model))
    sess = Session(make_client, model, mode, defs.STORIES_DIR)
    srv = make_server(sess, port, develop)
    url = f"http://127.0.0.1:{port}/"
    print(f"{url}  ({'開発モード: 記録は ' + str(Handler.feedback) if develop else 'ふつう'}"
          f"{' / 偽モデル' if fake else ' / ' + model})  Ctrl-C で止める")
    if open_browser:
        import webbrowser
        webbrowser.open(url)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
