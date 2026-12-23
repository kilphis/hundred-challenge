"""サマリー画面とヘルプ画面。"""
from __future__ import annotations

from textual.app import ComposeResult
from textual.binding import Binding
from textual.containers import Vertical
from textual.screen import ModalScreen
from textual.widgets import Static

import defs


class HelpScreen(ModalScreen[None]):
    BINDINGS = [Binding("escape,question_mark,enter,q", "dismiss", "閉じる")]

    def compose(self) -> ComposeResult:
        yield Vertical(Static(defs.HELP_TEXT), id="help-box")

    def action_dismiss(self) -> None:          # type: ignore[override]
        self.dismiss(None)


class SummaryScreen(ModalScreen[bool]):
    """おわりの内訳。Enter/q で終了(True)、Esc で続ける(False)。"""
    BINDINGS = [Binding("enter,q", "finish", "終了"), Binding("escape", "back", "つづける")]

    def __init__(self, stats: dict, path: str) -> None:
        super().__init__()
        self.stats, self.path = stats, path

    def compose(self) -> ComposeResult:
        s = self.stats
        body = (
            f"[b]おわり[/b]\n\n"
            f"あなた  {s['user_chars']} 字  ({s['user_ratio']:.0%})\n"
            f"AI      {s['ai_chars']} 字  ({1 - s['user_ratio']:.0%})\n\n"
            f"AI 案を採用 {s['ai_picked']} 回 / 書き換え {s['ai_edited']} 回 / "
            f"自分案を選んだ {s['own_picked']} 回\n\n"
            f"保存: {self.path}\n\n[dim]Enter:終了  Esc:つづける[/dim]"
        )
        yield Vertical(Static(body), id="summary-box")

    def action_finish(self) -> None:
        self.dismiss(True)

    def action_back(self) -> None:
        self.dismiss(False)
