"""Textual の headless テスト(画面は開かない)。"""
import json

import pytest
from textual.widgets import Input

import defs
from app import FutariApp
from ollama_client import FakeClient
from replay import drive, wait_until_idle
from story import GEN, PICK, WRITE, Story

S1 = "雨の駅で、ぼくは知らない切符を拾った。"
S2 = "ぼくは切符の行き先をもう一度確かめた。"
SCRIPT = {"calm": ["ホームの時計だけが遅れて針を進めた。", "改札の灯りが水たまりに揺れていた。"],
          "twist": ["切符にはぼくの名前が印刷されていた。", "隣の誰かが突然ぼくの名を呼んだ。"],
          "vivid": ["七番線の赤い傘の女性が手元を見つめた。", "紺色の制服の駅員が青い帽子を直した。"]}


def mkapp(tmp_path, foresight=False, delay=0.0):
    return FutariApp(client=FakeClient(SCRIPT, delay=delay), story=Story(foresight=foresight),
                     store_dir=tmp_path)


async def say(app, pilot, text):
    app.query_one("#input", Input).value = text
    await pilot.press("enter")
    await wait_until_idle(app, pilot)


async def test_one_turn(tmp_path):
    app = mkapp(tmp_path)
    async with app.run_test(size=(100, 32)) as pilot:
        await say(app, pilot, S1)
        assert app.story.state == PICK
        assert [c["text"] for c in app.story.candidates][1] == "切符にはぼくの名前が印刷されていた。"
        await pilot.press("1")
        assert app.story.state == WRITE
        assert app.story.text() == S1 + "ホームの時計だけが遅れて針を進めた。"
        await say(app, pilot, S2)
        assert app.story.state == PICK and len(app.story.turns) == 3
    assert list(tmp_path.glob("*.json")) and list(tmp_path.glob("*.md"))


async def test_short_text_and_lock(tmp_path):
    app = mkapp(tmp_path)
    async with app.run_test(size=(100, 32)) as pilot:
        await say(app, pilot, "うん")
        assert app.story.state == WRITE and not app.story.turns   # 短い文は通らない
        await say(app, pilot, S1)
        await pilot.press("2")
        assert app.story.state == WRITE
        await pilot.press("1")                                     # 自分の文を挟まずに選べない
        assert len(app.story.turns) == 2
        assert len(app.client.calls) == 3                          # 案の要求は1ターン分だけ


async def test_edit_pick(tmp_path):
    app = mkapp(tmp_path)
    async with app.run_test(size=(100, 32)) as pilot:
        await say(app, pilot, S1)
        await pilot.press("e", "3")
        assert app.query_one("#input", Input).value == "七番線の赤い傘の女性が手元を見つめた。"
        app.query_one("#input", Input).value = "具体的に自分で書き換えた文。"
        await pilot.press("enter")
        t = app.story.turns[-1]
        assert t.author == "user" and t.edited_from == "七番線の赤い傘の女性が手元を見つめた。"


async def test_foresight(tmp_path):
    app = mkapp(tmp_path, foresight=True)
    async with app.run_test(size=(100, 32)) as pilot:
        app.query_one("#input", Input).value = S1
        await pilot.press("enter")
        await pilot.pause()
        assert app.story.state == "foresight" and not app.client.calls   # 自分案が先
        await say(app, pilot, "自分ならこう続ける、という一文。")
        assert app.story.state == PICK
        await pilot.press("4")
        assert app.story.stats()["own_picked"] == 1


async def test_esc_cancels_generation(tmp_path):
    app = mkapp(tmp_path, delay=5.0)
    async with app.run_test(size=(100, 32)) as pilot:
        app.query_one("#input", Input).value = S1
        await pilot.press("enter")
        await pilot.pause(0.05)
        assert app.story.state == GEN
        await pilot.press("escape")
        await pilot.pause(0.05)
        assert app.story.state == WRITE


async def test_replay(tmp_path):
    a = mkapp(tmp_path, foresight=True)
    async with a.run_test(size=(100, 32)) as pilot:
        await say(a, pilot, S1)
        await say(a, pilot, "自分ならこう続ける、という一文。")
        await pilot.press("2")
        await say(a, pilot, S2)
    p = next(tmp_path.glob("*.json"))
    from replay import run_replay
    assert await run_replay(p) == 0


ESSAY = "AIが誰にでも使える時代に、人は何を自分の仕事と呼ぶのだろうか。"


async def test_essay_mode_switch_and_directions(tmp_path):
    client = FakeClient({})
    app = FutariApp(client=client, story=Story(), store_dir=tmp_path)
    async with app.run_test(size=(100, 32)) as pilot:
        await pilot.press("ctrl+o")
        assert app.story.mode == "essay"
        await pilot.press("ctrl+o")
        await pilot.press("ctrl+o")
        assert app.story.mode == "essay"             # 物語→小論文→物語→小論文
        await say(app, pilot, ESSAY)
        assert [k for k, _ in client.calls] == ["advance", "counter", "example"]
        assert [c["key"] for c in app.story.candidates] == ["advance", "counter", "example"]
        await pilot.press("1")
        await pilot.press("ctrl+o")                  # 書き出し後は切替できない
        assert app.story.mode == "essay" and app.notice == defs.MODE_LOCK_HINT
    saved = json.loads(next(tmp_path.glob("*.json")).read_text("utf-8"))
    assert saved["settings"]["mode"] == "essay"
    assert "型: 小論文" in next(tmp_path.glob("*.md")).read_text("utf-8")
    assert Story.from_dict(saved).mode == "essay"


def test_old_json_without_mode_is_story():
    d = json.loads(open("tests/fixtures/20261223-000000.json", encoding="utf-8").read())
    d["settings"].pop("mode", None)
    assert Story.from_dict(d).mode == "story"
