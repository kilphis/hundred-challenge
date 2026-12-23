import pytest

import defs
from story import GEN, PICK, WRITE, FORESIGHT, RuleError, Story, replay_plan, replay_script

LONG = "雨の駅で、ぼくは知らない切符を拾った。"
CANDS = [{"key": "calm", "text": "静かな案が続いた。"},
         {"key": "twist", "text": "意外な案が続いた。"},
         {"key": "vivid", "text": "具体的な案が続いた。"}]


def mk(foresight=False):
    s = Story(foresight=foresight)
    return s


def test_short_text_rejected():
    s = mk()
    with pytest.raises(RuleError):
        s.submit_user("うん")
    assert s.state == WRITE and not s.turns


def test_cannot_get_cands_in_a_row():
    s = mk()
    s.submit_user(LONG)
    assert s.state == GEN
    s.set_candidates(CANDS)
    assert s.state == PICK
    s.pick(1)
    assert s.state == WRITE
    with pytest.raises(RuleError):
        s.set_candidates(CANDS)            # 自分の文を挟まずに案は出ない
    with pytest.raises(RuleError):
        s.pick(2)


def test_ai_pick_and_ratio():
    s = mk()
    s.submit_user(LONG)
    s.set_candidates(CANDS)
    t = s.pick(2)
    assert t.author == "ai" and s.text().endswith("意外な案が続いた。")
    st = s.stats()
    assert st["ai_picked"] == 1 and 0 < st["user_ratio"] < 1


def test_edit_counts_as_user():
    s = mk()
    s.submit_user(LONG)
    s.set_candidates(CANDS)
    t = s.pick(1, edited="静かに書き換えた文がここに入る。")
    assert t.author == "user" and t.edited_from == "静かな案が続いた。"
    assert s.stats()["ai_chars"] == 0 and s.stats()["ai_edited"] == 1


def test_foresight_flow():
    s = mk(foresight=True)
    assert s.submit_user(LONG) == FORESIGHT
    with pytest.raises(RuleError):
        s.set_candidates(CANDS)            # 自分案を書くまで案は出ない
    s.submit_own("自分ならこう続ける、という一文。")
    assert s.state == GEN
    s.set_candidates(CANDS)
    t = s.pick(4)
    assert t.author == "user" and t.picked == 4 and s.stats()["own_picked"] == 1


def test_abort_and_empty():
    s = mk()
    s.submit_user(LONG)
    s.abort_gen()
    assert s.state == WRITE
    s.submit_user(LONG)
    s.set_candidates([{"key": "calm", "text": ""}])
    assert s.state == WRITE                # 案が1つも無ければ自分の番


def test_undo():
    s = mk()
    s.submit_user(LONG)
    s.set_candidates(CANDS)
    s.pick(1)
    assert s.undo() and s.state == PICK and len(s.turns) == 1


def test_save_and_replay(tmp_path):
    s = mk(foresight=True)
    s.submit_user(LONG)
    s.submit_own("自分ならこう続ける、という一文。")
    s.set_candidates(CANDS)
    s.pick(2)
    s.submit_user("ぼくは切符の行き先をもう一度確かめた。")
    p = s.save(tmp_path)
    assert p.with_suffix(".md").exists()
    import json
    d = json.loads(p.read_text("utf-8"))
    assert replay_plan(d) == [("user", LONG), ("own", "自分ならこう続ける、という一文。"),
                              ("pick", 2, None), ("user", "ぼくは切符の行き先をもう一度確かめた。")]
    assert replay_script(d)["twist"] == ["意外な案が続いた。"]
    assert Story.from_dict(d).text() == s.text()


def test_style_hint():
    assert defs.style_hint("私は抵抗があります。それは自然なことです。") == defs.STYLE_POLITE
    assert defs.style_hint("人は何を仕事と呼ぶのだろうか。それは問いである。") == defs.STYLE_PLAIN
    assert defs.style_hint("") == defs.STYLE_PLAIN
