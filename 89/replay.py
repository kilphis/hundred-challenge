"""保存した物語(JSON)の再生。FakeClient が記録の案を返し、Pilot が記録の入力を打つ。"""
from __future__ import annotations

import json
from pathlib import Path

from ollama_client import FakeClient
from story import GEN, PICK, Story, replay_plan, replay_script


async def drive(app, pilot, plan: list[tuple]) -> None:
    """操作列(story.replay_plan の形)を実画面の操作として打つ。"""
    from textual.widgets import Input
    for step in plan:
        if step[0] in ("user", "own"):
            app.query_one("#input", Input).value = step[1]
            await pilot.press("enter")
            await wait_until_idle(app, pilot)
        else:
            _, i, edited = step
            if edited:
                await pilot.press("e", str(i))
                app.query_one("#input", Input).value = edited
                await pilot.press("enter")
            else:
                await pilot.press(str(i))
        await pilot.pause()


async def wait_until_idle(app, pilot, limit: int = 200) -> None:
    for _ in range(limit):
        await pilot.pause(0.02)
        if app.story.state != GEN:
            return


async def run_replay(path: Path) -> int:
    from app import FutariApp
    d = json.loads(path.read_text("utf-8"))
    store = Path(__import__("tempfile").mkdtemp())
    app = FutariApp(client=FakeClient(replay_script(d)),
                    story=Story(foresight=d["settings"]["foresight"],
                                mode=d["settings"].get("mode", "story")), store_dir=store)
    async with app.run_test(size=(100, 32)) as pilot:
        await drive(app, pilot, replay_plan(d))
    got, want = app.story.text(), Story.from_dict(d).text()
    print("一致" if got == want else f"不一致\n  再生: {got}\n  元  : {want}")
    return 0 if got == want else 1
