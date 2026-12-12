# /// script
# requires-python = ">=3.11"
# ///
"""うたふ用の配信。共通の _devkit/serve.py に、YouTube の字幕を取る口を足しただけ。

  GET /api/captions/<動画ID>  … yt-dlp で英語の字幕(VTT)を取って {"kind","lang","vtt"} を返す。
                               人が付けた字幕を先に、なければ自動字幕。取ったものは cache/ に置く
ブラウザからは YouTube の字幕を直接取れない(CORS)ので、ローカルの yt-dlp を使う。

  GET /api/songs             … songs/ にある曲を {動画ID: 曲} でまとめて返す
  PUT /api/songs/<動画ID>    … 曲(JSON)を songs/<動画ID>.json に書く。記号・時刻・歌詞の保存先(git に入れる)
ブラウザの localStorage は端末・ポート・履歴の削除で消えるので、曲の本体はここに置く。
"""
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "_devkit"))
import serve  # noqa: E402

CACHE = HERE / "cache"
SONGS = HERE / "songs"
VID = r"[A-Za-z0-9_-]{11}"
LANGS = ["en-US", "en-GB", "en", "en-orig"]  # この順に使う。"en.*" にすると翻訳トラックまで取りに行って 429 になる


def _ytdlp(vid: str, auto: bool, out: Path) -> None:
    cmd = ["yt-dlp", "--skip-download", "--sub-format", "vtt", "--sub-langs", ",".join(LANGS),
           "-o", str(out / "%(id)s"), "--write-auto-subs" if auto else "--write-subs",
           f"https://www.youtube.com/watch?v={vid}"]
    subprocess.run(cmd, capture_output=True, timeout=60)


def fetch_captions(vid: str) -> tuple[int, bytes, str]:
    CACHE.mkdir(exist_ok=True)
    cached = CACHE / f"{vid}.json"
    if cached.exists():
        return 200, cached.read_bytes(), "application/json"
    for auto in (False, True):
        with tempfile.TemporaryDirectory() as d:
            _ytdlp(vid, auto, Path(d))
            for lang in LANGS:
                f = Path(d) / f"{vid}.{lang}.vtt"
                if f.exists():
                    body = json.dumps({"kind": "auto" if auto else "manual", "lang": lang,
                                       "vtt": f.read_text(encoding="utf-8")}, ensure_ascii=False).encode()
                    cached.write_bytes(body)
                    return 200, body, "application/json"
    return 404, b'{"error":"no captions"}', "application/json"


_orig_get = serve.Handler.do_GET


def do_GET(self):
    path = self.path.split("?")[0]
    if path == "/api/songs":
        songs = {f.stem: json.loads(f.read_text(encoding="utf-8")) for f in sorted(SONGS.glob("*.json"))} if SONGS.exists() else {}
        return self._send(200, json.dumps(songs, ensure_ascii=False).encode(), "application/json")
    m = re.fullmatch(rf"/api/captions/({VID})", path)
    if m:
        code, body, ctype = fetch_captions(m.group(1))
        return self._send(code, body, ctype)
    return _orig_get(self)


def do_PUT(self):
    m = re.fullmatch(rf"/api/songs/({VID})", self.path.split("?")[0])
    if not m:
        return self._send(404, b"", "text/plain")
    try:
        song = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
        assert isinstance(song, dict) and isinstance(song.get("lines"), list) and song.get("vid") == m.group(1)
    except (ValueError, AssertionError):
        return self._send(400, b'{"error":"bad song"}', "application/json")
    SONGS.mkdir(exist_ok=True)
    (SONGS / f"{m.group(1)}.json").write_text(json.dumps(song, ensure_ascii=False, indent=1), encoding="utf-8")
    self._send(200, b'{"ok":true}', "application/json")


serve.Handler.do_GET = do_GET
serve.Handler.do_PUT = do_PUT

if __name__ == "__main__":
    serve.main()
