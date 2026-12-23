"""ブラウザ版のサーバー(web.py)。実際に HTTP で叩く。モデルは FakeClient。"""
import json
import threading
import urllib.request

import pytest

import defs
from ollama_client import FakeClient
from web import Session, make_server

S1 = "雨の駅で、ぼくは知らない切符を拾った。"
SCRIPT = {"calm": ["ホームの時計だけが遅れて針を進めた。"], "twist": ["切符にはぼくの名前が印刷されていた。"],
          "vivid": ["七番線の赤い傘の女性が手元を見つめた。"]}


@pytest.fixture
def srv(tmp_path):
    sess = Session(lambda: FakeClient(SCRIPT), "fake", "story", tmp_path)
    server = make_server(sess, 0)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    yield f"http://127.0.0.1:{server.server_address[1]}", tmp_path
    server.shutdown()


def post(base, name, body=None):
    req = urllib.request.Request(f"{base}/api/{name}", json.dumps(body or {}).encode(),
                                 {"Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(req))


def gen(base):
    """SSE を最後まで読み、done の view を返す。"""
    events = []
    with urllib.request.urlopen(f"{base}/api/gen") as r:
        ev = None
        for line in r.read().decode().splitlines():
            if line.startswith("event: "):
                ev = line[7:]
            elif line.startswith("data: "):
                events.append((ev, json.loads(line[6:])))
    return events


def test_pages_served(srv):
    base, _ = srv
    assert "二人羽織" in urllib.request.urlopen(base + "/").read().decode()
    assert urllib.request.urlopen(base + "/app.js").status == 200
    with pytest.raises(urllib.error.HTTPError):
        urllib.request.urlopen(base + "/../web.py")


def test_one_turn_and_rules(srv):
    base, tmp = srv
    v = post(base, "submit", {"text": "うん"})                       # 短すぎる
    assert v["state"] == "write" and "あと" in v["notice"]
    v = post(base, "submit", {"text": S1})
    assert v["state"] == "gen"
    ev = gen(base)
    assert ev[-1][0] == "done" and any(e == "partial" for e, _ in ev)
    v = ev[-1][1]
    assert v["state"] == "pick" and [c["text"] for c in v["candidates"]][1] == SCRIPT["twist"][0]
    assert "書く" not in v["notice"]
    assert post(base, "submit", {"text": S1})["notice"]              # 案を選ぶまで書けない
    v = post(base, "pick", {"i": 1})
    assert v["state"] == "write" and [t["author"] for t in v["turns"]] == ["user", "ai"]
    assert list(tmp.glob("*.json")) and list(tmp.glob("*.md"))
    assert gen(base)[-1][1]["state"] == "write"                      # 書く番に案は出ない(再取得でも)


def test_edit_cancel_undo_mode(srv):
    base, _ = srv
    post(base, "submit", {"text": S1})
    gen(base)
    v = post(base, "pick", {"i": 2, "edited": "切符には、ぼくの名前の綴りが違って印刷されていた。"})
    assert v["turns"][-1]["author"] == "user" and v["turns"][-1]["edited"]
    assert post(base, "mode", {"mode": "essay"})["notice"] == defs.MODE_LOCK_HINT
    v = post(base, "undo")
    assert len(v["turns"]) == 1 and v["state"] == "pick"
    post(base, "pick", {"i": 3})
    post(base, "submit", {"text": "ぼくは切符の行き先をもう一度確かめた。"})
    assert post(base, "cancel")["state"] == "write"                  # 生成中止 → 自分の文を書く番
    assert post(base, "new")["turns"] == []
    assert post(base, "mode", {"mode": "essay"})["mode"] == "essay"
