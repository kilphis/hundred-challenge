"""二人羽織の作文: Textual アプリ。

  uv run python app.py [--check] [--replay JSON] [--model NAME] [--mode story|essay]
"""
from __future__ import annotations

import argparse
import asyncio
import json
import sys
import time
from pathlib import Path

from rich.markup import escape
from textual import work
from textual.app import App, ComposeResult
from textual.binding import Binding
from textual.containers import VerticalScroll
from textual.widgets import Input, Static

import defs
from ollama_client import FakeClient, LLMClient, OllamaClient, gen_all
from screens import HelpScreen, SummaryScreen
from story import FORESIGHT, GEN, PICK, WRITE, RuleError, Story


class FutariApp(App):
    CSS_PATH = "app.tcss"
    ENABLE_COMMAND_PALETTE = False
    TITLE = defs.TITLE
    BINDINGS = [
        Binding("1", "pick(1)", "案1", show=False),
        Binding("2", "pick(2)", "案2", show=False),
        Binding("3", "pick(3)", "案3", show=False),
        Binding("4", "pick(4)", "自分案", show=False),
        Binding("e", "edit", "書き換え", show=False),
        Binding("escape", "cancel", "中止", show=False),
        Binding("ctrl+o", "toggle_mode", "型", show=False, priority=True),
        Binding("ctrl+p", "toggle_foresight", "先書き", show=False, priority=True),
        Binding("ctrl+z", "undo", "取り消し", show=False, priority=True),
        Binding("ctrl+d", "finish", "おわり", show=False, priority=True),
        Binding("ctrl+t", "toggle_theme", "テーマ", show=False, priority=True),
        Binding("question_mark", "help", "ヘルプ", show=False),
        Binding("ctrl+q", "quit", "終了", show=False, priority=True),
    ]

    def __init__(self, client: LLMClient | None = None, story: Story | None = None,
                 store_dir: Path | None = None) -> None:
        super().__init__()
        self.client: LLMClient = client or OllamaClient()
        self.story = story or Story()
        self.store_dir = store_dir or defs.STORIES_DIR
        self.partial: list[str] = ["", "", ""]
        self.notice = ""
        self.editing: int | None = None      # 書き換え中の案番号 / 待ち受け中は 0
        self.gen_started = 0.0
        self.server_ok = True

    # ---------- 画面 ----------
    def compose(self) -> ComposeResult:
        yield Static(id="status")
        with VerticalScroll(id="story-scroll"):
            yield Static(id="story")
        yield Static(id="cands")
        yield Input(id="input")
        yield Static(id="hint")

    async def on_mount(self) -> None:
        self.theme = "textual-light"
        self.query_one("#cands").border_title = "3案"
        self.set_interval(defs.STREAM_FLUSH_SECONDS, self._tick)
        self.server_ok = await self.client.ping()
        if not self.server_ok:
            self.notice = defs.SERVER_FAIL
        elif isinstance(self.client, OllamaClient):
            self._warmup()
        self.refresh_all()

    @work(group="warmup", exit_on_error=False)
    async def _warmup(self) -> None:
        await self.client.warmup()          # type: ignore[attr-defined]

    def _tick(self) -> None:
        if self.story.state == GEN:
            self.render_cands()

    def refresh_all(self) -> None:
        self.render_status()
        self.render_story()
        self.render_cands()
        self.setup_input()

    def render_status(self) -> None:
        self.query_one("#story-scroll").border_title = defs.mode_of(self.story.mode)["pane"]
        st = self.story.stats()
        u = round(st["user_ratio"] * 100) if self.story.turns else 0
        a = 100 - u if self.story.turns else 0
        fs = "ON" if self.story.foresight else "OFF"
        self.query_one("#status", Static).update(
            f"{defs.TITLE} ─ {self.story.model} ─ 型:{defs.mode_of(self.story.mode)['label']} ─ ターン {len(self.story.turns) + 1}"
            f" ─ 先書き:{fs} ─ あなた {u}% / AI {a}%")

    def render_story(self) -> None:
        lines = []
        for t in self.story.turns:
            who, col = ("あなた", defs.COLOR_USER) if t.author == "user" else ("AI", defs.COLOR_AI)
            lines.append(f"[{col}]▌{who:<4}[/] {escape(t.text)}")
        self.query_one("#story", Static).update("\n".join(lines) or "[dim](書き出しを1文書いてください)[/dim]")
        self.query_one("#story-scroll").scroll_end(animate=False)

    def render_cands(self) -> None:
        s = self.story
        rows: list[str] = []
        if s.state == GEN:
            for i, d in enumerate(defs.mode_of(s.mode)["directions"]):
                rows.append(f"{i + 1} {d[1]}   {escape(self.partial[i]) or '…'}")
            if s.pending_own:
                rows.append(f"4 {defs.OWN_LABEL}   [dim](書き済み。案が出るまで伏せます)[/dim]")
            if time.monotonic() - self.gen_started > defs.SLOW_WARN_SECONDS:
                rows.append(f"[b]{defs.SLOW_HINT}[/b]")
        elif s.state == PICK:
            for i, d in enumerate(defs.mode_of(s.mode)["directions"]):
                text = s.candidates[i].get("text") if i < len(s.candidates) else ""
                rows.append(f"{i + 1} {d[1]}   {escape(text) if text else defs.GEN_FAIL}")
            if s.pending_own:
                rows.append(f"4 {defs.OWN_LABEL}   {escape(s.pending_own)}")
        elif s.state == FORESIGHT:
            rows.append(defs.FORESIGHT_PROMPT)
        else:
            rows.append(defs.LOCK_HINT)
        if self.notice:
            rows.append(f"[b]{escape(self.notice)}[/b]")
        self.query_one("#cands", Static).update("\n".join(rows))

    def setup_input(self) -> None:
        s, inp = self.story, self.query_one("#input", Input)
        editing = self.editing is not None and self.editing > 0
        active = s.state in (WRITE, FORESIGHT) or editing
        inp.disabled = not active
        label = {WRITE: "あなたの文", FORESIGHT: "先書き(自分案)"}.get(s.state, "あなたの文")
        if editing:
            label = f"書き換え(案{self.editing})"
        n = s.need_chars(inp.value) if active else 0
        suffix = f" ({defs.NEED_HINT.format(n=n)})" if n and not editing else ""
        inp.border_title = label + suffix
        mode = "edit" if self.editing is not None else s.state
        self.query_one("#hint", Static).update(defs.HINTS[mode])
        if active:
            inp.focus()
        else:
            self.set_focus(None)

    def on_input_changed(self, _: Input.Changed) -> None:
        self.setup_input()

    # ---------- 入力の確定 ----------
    async def on_input_submitted(self, ev: Input.Submitted) -> None:
        text = ev.value.strip()
        inp = self.query_one("#input", Input)
        try:
            if self.editing:
                self.story.pick(self.editing, edited=text)
                self.editing = None
                self.after_pick()
            elif self.story.state == WRITE:
                self.story.submit_user(text)
                self.notice = ""
                if self.story.state == GEN:
                    self.start_gen()
            elif self.story.state == FORESIGHT:
                self.story.submit_own(text)
                self.notice = ""
                self.start_gen()
            else:
                return
        except RuleError as e:
            self.notice = str(e)
            self.refresh_all()
            return
        inp.value = ""
        self.save()
        self.refresh_all()

    def after_pick(self) -> None:
        self.notice = ""
        self.query_one("#input", Input).value = ""
        self.save()
        self.refresh_all()

    # ---------- 生成 ----------
    def start_gen(self) -> None:
        self.partial = ["", "", ""]
        self.gen_started = time.monotonic()
        self._generate(self.story.text())

    @work(group="gen", exclusive=True, exit_on_error=False)
    async def _generate(self, text: str) -> None:
        def on_update(i: int, s: str) -> None:
            self.partial[i] = s
        cands = await gen_all(self.client, text, on_update, self.story.mode)
        if all(not c.ok for c in cands) and any(c.error and c.error != "bad" for c in cands):
            self.notice = defs.SERVER_FAIL
        dicts = [{"key": c.key, "label": c.label, "text": c.text if c.ok else "",
                  "temp": c.temp, "ms": c.ms} for c in cands]
        if self.story.state == GEN:
            self.story.set_candidates(dicts)
            self.save()
        self.refresh_all()

    # ---------- キー ----------
    def action_pick(self, i: int) -> None:
        if self.story.state != PICK or self.editing is not None and self.editing > 0:
            return
        try:
            if self.editing == 0:                    # e のあとの番号: 取り込んで書き換え
                s = self.story
                base = s.pending_own if i == 4 else (s.candidates[i - 1].get("text") if i <= len(s.candidates) else "")
                if not base:
                    return
                self.editing = i
                inp = self.query_one("#input", Input)
                inp.disabled = False
                inp.value = base
                self.setup_input()
                inp.cursor_position = len(base)
                return
            self.story.pick(i)
        except RuleError as e:
            self.notice = str(e)
        else:
            self.after_pick()
            return
        self.refresh_all()

    def action_edit(self) -> None:
        if self.story.state == PICK and self.editing is None:
            self.editing = 0
            self.notice = "どの案を書き換えますか? 番号キーを押してください"
            self.refresh_all()

    def action_cancel(self) -> None:
        if self.editing is not None:
            self.editing = None
            self.notice = ""
            self.query_one("#input", Input).value = ""
        elif self.story.state == GEN:
            self.workers.cancel_group(self, "gen")
            self.story.abort_gen()
        self.refresh_all()

    def action_toggle_foresight(self) -> None:
        if self.story.state != WRITE:
            self.notice = "先書きの切替はターンの途中ではできません"
        else:
            self.story.foresight = not self.story.foresight
            self.notice = ""
        self.refresh_all()

    def action_toggle_mode(self) -> None:
        if self.story.turns or self.story.state != WRITE:
            self.notice = defs.MODE_LOCK_HINT
        else:
            keys = list(defs.MODES)
            self.story.mode = keys[(keys.index(self.story.mode) + 1) % len(keys)]
            self.notice = ""
        self.refresh_all()

    def action_undo(self) -> None:
        self.workers.cancel_group(self, "gen")
        if self.story.undo():
            self.editing = None
            self.query_one("#input", Input).value = ""
            self.save()
        self.refresh_all()

    def action_toggle_theme(self) -> None:
        self.theme = "textual-dark" if self.theme == "textual-light" else "textual-light"

    def action_help(self) -> None:
        if self.story.state == PICK:
            self.push_screen(HelpScreen())

    def action_finish(self) -> None:
        if not self.story.turns:
            self.exit()
            return
        self.workers.cancel_group(self, "gen")
        self.story.abort_gen()
        path = self.save()
        self.push_screen(SummaryScreen(self.story.stats(), str(path)),
                         lambda done: self.exit() if done else self.refresh_all())

    def save(self) -> Path | None:
        if not self.story.turns:
            return None
        return self.story.save(self.store_dir)


# ---------- CLI ----------
async def check(model: str, mode: str = defs.MODE_DEFAULT) -> int:
    c = OllamaClient(model)
    if not await c.ping():
        print(f"NG: Ollama に届かない、またはモデル {model} が無い")
        await c.aclose()
        return 1
    print(f"OK: Ollama 到達 / モデル {model} あり")
    if "--quick" in sys.argv:
        await c.aclose()
        return 0
    opening = {"story": "雨の駅で、ぼくは知らない切符を拾った。",
               "essay": "AIが誰にでも使える時代に、人は何を自分の仕事と呼ぶのだろうか。"}[mode]
    cands = await gen_all(c, opening, mode=mode)
    for x in cands:
        print(f"  {x.label}: {x.text or defs.GEN_FAIL}")
    await c.aclose()
    return 0 if any(x.ok for x in cands) else 1


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="画面なしで接続と3案を確かめる")
    ap.add_argument("--quick", action="store_true", help="--check で接続だけ確かめる")
    ap.add_argument("--replay", metavar="JSON", help="保存した物語を画面なしで再生する")
    ap.add_argument("--model", default=defs.MODEL)
    ap.add_argument("--mode", default=defs.MODE_DEFAULT, choices=list(defs.MODES),
                    help="型: story(物語) / essay(小論文)")
    ap.add_argument("--web", action="store_true", help="ブラウザ版を起動する")
    ap.add_argument("--port", type=int, default=8089, help="--web のポート")
    ap.add_argument("--develop", action="store_true", help="--web で開発モード(操作の記録・メモ欄)")
    ap.add_argument("--open", action="store_true", help="--web でブラウザを開く")
    ap.add_argument("--fake", action="store_true", help="--web で偽のモデルを使う(動作確認用)")
    a = ap.parse_args()
    if a.web:
        from web import serve
        return serve(a.model, a.mode, a.port, a.develop, a.open, a.fake)
    if a.check:
        sys.exit(asyncio.run(check(a.model, a.mode)))
    if a.replay:
        from replay import run_replay
        sys.exit(asyncio.run(run_replay(Path(a.replay))))
    app = FutariApp(client=OllamaClient(a.model), story=Story(model=a.model, mode=a.mode))
    app.run()


if __name__ == "__main__":
    main()
