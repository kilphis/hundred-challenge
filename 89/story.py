"""物語の状態機械・データ・保存。Textual は import しない(UI なしでテストするため)。

規則(設計書 3 節)はここで守る:
  - 案は GEN 状態でしか出ない。GEN に入れるのは、自分の文を確定した直後だけ。
  - 案を選んだ(または使わなかった)あとは WRITE に戻り、自分の文を書くまで進めない。
"""
from __future__ import annotations

import copy
import json
from dataclasses import asdict, dataclass, field
from datetime import datetime
from pathlib import Path

import defs

WRITE, FORESIGHT, GEN, PICK = "write", "foresight", "gen", "pick"


class RuleError(Exception):
    """規則に反する操作。"""


@dataclass
class Turn:
    n: int
    author: str                       # "user" | "ai"
    text: str
    edited_from: str | None = None
    candidates: list[dict] | None = None
    picked: int | None = None         # 1-3 AI案, 4 自分案
    own_proposal: str | None = None
    t: str = ""


@dataclass
class Story:
    id: str = field(default_factory=lambda: datetime.now().strftime("%Y%m%d-%H%M%S"))
    model: str = defs.MODEL
    foresight: bool = defs.FORESIGHT_DEFAULT
    mode: str = defs.MODE_DEFAULT
    turns: list[Turn] = field(default_factory=list)
    state: str = WRITE
    pending_own: str | None = None
    candidates: list[dict] = field(default_factory=list)
    _undo: list[tuple] = field(default_factory=list, repr=False)

    # ---- 参照 ----
    def text(self) -> str:
        return "".join(t.text for t in self.turns)

    def need_chars(self, text: str) -> int:
        return max(0, defs.MIN_USER_CHARS - len(text.strip()))

    def stats(self) -> dict:
        u = sum(len(t.text) for t in self.turns if t.author == "user")
        a = sum(len(t.text) for t in self.turns if t.author == "ai")
        return {
            "user_chars": u, "ai_chars": a,
            "user_ratio": u / (u + a) if u + a else 0.0,
            "ai_picked": sum(1 for t in self.turns if t.picked in (1, 2, 3)),
            "ai_edited": sum(1 for t in self.turns if t.edited_from),
            "own_picked": sum(1 for t in self.turns if t.picked == 4),
        }

    # ---- 操作 ----
    def _snap(self) -> None:
        self._undo.append((copy.deepcopy(self.turns), self.state, self.pending_own,
                           copy.deepcopy(self.candidates)))

    def _now(self) -> str:
        return datetime.now().astimezone().isoformat(timespec="seconds")

    def submit_user(self, text: str) -> str:
        """自分の文を確定。先書き ON なら FORESIGHT、OFF なら GEN へ。"""
        if self.state != WRITE:
            raise RuleError("いまは自分の文を書く番ではありません")
        text = text.strip()
        if self.need_chars(text):
            raise RuleError(defs.NEED_HINT.format(n=self.need_chars(text)))
        self._snap()
        self.turns.append(Turn(len(self.turns) + 1, "user", text, t=self._now()))
        self.pending_own = None
        self.state = FORESIGHT if self.foresight else GEN
        return self.state

    def submit_own(self, text: str) -> None:
        """先書き: 案を見る前の自分案。確定すると GEN へ。"""
        if self.state != FORESIGHT:
            raise RuleError("先書きの番ではありません")
        text = text.strip()
        if self.need_chars(text):
            raise RuleError(defs.NEED_HINT.format(n=self.need_chars(text)))
        self._snap()
        self.pending_own = text
        self.state = GEN

    def set_candidates(self, cands: list[dict]) -> None:
        """GEN の結果を受け取る。使える案が1つも無ければ WRITE に戻る(案は出ない)。"""
        if self.state != GEN:
            raise RuleError("いまは案が出る状態ではありません")
        self.candidates = cands
        if any(c.get("text") for c in cands) or self.pending_own:
            self.state = PICK
        else:
            self.state = WRITE

    def abort_gen(self) -> None:
        """生成を中止。案は出さず、自分の文を書く番に戻る。"""
        if self.state == GEN:
            self.candidates = []
            self.pending_own = None
            self.state = WRITE

    def pick(self, i: int, edited: str | None = None) -> Turn:
        """1-3: AI案、4: 自分案(先書き)。edited があれば書き換えた文。"""
        if self.state != PICK:
            raise RuleError("案を選べる状態ではありません")
        if i == 4:
            if not self.pending_own:
                raise RuleError("自分案がありません")
            base = self.pending_own
        elif 1 <= i <= len(self.candidates) and self.candidates[i - 1].get("text"):
            base = self.candidates[i - 1]["text"]
        else:
            raise RuleError("その案はありません")
        self._snap()
        edited = (edited or "").strip()
        changed = bool(edited) and edited != base
        if i == 4:
            author, text, edited_from = "user", (edited or base), (base if changed else None)
        elif changed:
            author, text, edited_from = "user", edited, base
        else:
            author, text, edited_from = "ai", base, None
        turn = Turn(len(self.turns) + 1, author, text, edited_from,
                    candidates=copy.deepcopy(self.candidates), picked=i,
                    own_proposal=self.pending_own, t=self._now())
        self.turns.append(turn)
        self.candidates, self.pending_own, self.state = [], None, WRITE
        return turn

    def undo(self) -> bool:
        if not defs.ALLOW_UNDO or not self._undo:
            return False
        self.turns, self.state, self.pending_own, self.candidates = self._undo.pop()
        return True

    # ---- 保存 ----
    def to_dict(self) -> dict:
        return {
            "version": 1, "id": self.id, "model": self.model,
            "settings": {"foresight": self.foresight, "mode": self.mode,
                         "min_user_chars": defs.MIN_USER_CHARS,
                         "ai_max_chars": defs.mode_of(self.mode)["max_chars"]},
            "turns": [asdict(t) for t in self.turns],
            "summary": {k: v for k, v in self.stats().items() if k != "user_ratio"},
        }

    @classmethod
    def from_dict(cls, d: dict) -> "Story":
        s = cls(id=d["id"], model=d.get("model", defs.MODEL),
                foresight=d.get("settings", {}).get("foresight", defs.FORESIGHT_DEFAULT),
                mode=d.get("settings", {}).get("mode", defs.MODE_DEFAULT))
        s.turns = [Turn(**t) for t in d["turns"]]
        return s

    def to_markdown(self) -> str:
        st = self.stats()
        first = (self.turns[0].text[:20] if self.turns else "無題")
        return (
            f"# {first}\n\n{self.id[:4]}-{self.id[4:6]}-{self.id[6:8]}  model: {self.model}  型: {defs.mode_of(self.mode)['label']}\n\n"
            f"{self.text()}\n\n## 内訳\n\n"
            "| | 字数 | 割合 |\n|---|---|---|\n"
            f"| あなた | {st['user_chars']} | {st['user_ratio']:.0%} |\n"
            f"| AI | {st['ai_chars']} | {1 - st['user_ratio']:.0%} |\n\n"
            f"AI 案を採用 {st['ai_picked']} 回 / 書き換え {st['ai_edited']} 回 / "
            f"自分案を選んだ {st['own_picked']} 回\n"
        )

    def save(self, directory: Path = defs.STORIES_DIR) -> Path:
        directory.mkdir(parents=True, exist_ok=True)
        p = directory / f"{self.id}.json"
        p.write_text(json.dumps(self.to_dict(), ensure_ascii=False, indent=2), "utf-8")
        p.with_suffix(".md").write_text(self.to_markdown(), "utf-8")
        return p


# ---- 再生 ----
def replay_plan(d: dict) -> list[tuple]:
    """保存 JSON から操作列を作る: ("user", 文) / ("own", 文) / ("pick", i, 書き換え文|None)。"""
    plan: list[tuple] = []
    for t in d["turns"]:
        if t.get("picked") is None:
            plan.append(("user", t["text"]))
            continue
        if t.get("own_proposal"):
            plan.append(("own", t["own_proposal"]))
        edited = t["text"] if (t.get("edited_from") or t["picked"] == 4) else None
        plan.append(("pick", t["picked"], edited))
    return plan


def replay_script(d: dict) -> dict[str, list[str]]:
    """FakeClient に渡す、方向キーごとの案の列。"""
    script: dict[str, list[str]] = {}
    for t in d["turns"]:
        for c in t.get("candidates") or []:
            script.setdefault(c["key"], []).append(c["text"])
    return script
