"""LLM クライアント。Ollama(HTTP+NDJSON)と、テスト・再生用の FakeClient。"""
from __future__ import annotations

import asyncio
import json
import re
import sys
import time
from collections import defaultdict, deque
from dataclasses import dataclass
from typing import AsyncIterator, Awaitable, Callable, Protocol

import httpx

import defs

Direction = tuple[str, str, float, str]      # (key, label, temp, instruction)


@dataclass
class Candidate:
    key: str
    label: str
    temp: float
    text: str = ""
    ms: int = 0
    ok: bool = False
    error: str = ""


class LLMClient(Protocol):
    async def ping(self) -> bool: ...
    def stream(self, story: str, direction: Direction,
               mode: str = defs.MODE_DEFAULT) -> AsyncIterator[str]: ...


# ---------- 後処理 ----------
def clean(text: str) -> str:
    """think タグ・前置き・括弧を剥がし、最初の一文だけ残す。"""
    text = re.sub(r"<think>.*?</think>", "", text, flags=re.S)
    text = re.sub(r"<think>.*", "", text, flags=re.S)
    text = text.strip().splitlines()[0] if text.strip() else ""
    for pat in defs.STRIP_PATTERNS:
        text = re.sub(pat, "", text)
    text = text.strip()
    end = text.find("。")
    if end >= 0:
        text = text[: end + 1]
    return text


def _bigrams(s: str) -> set[str]:
    return {s[i : i + 2] for i in range(len(s) - 1)}


def similar(a: str, b: str) -> bool:
    x, y = _bigrams(a), _bigrams(b)
    if not x or not y:
        return False
    return len(x & y) / min(len(x), len(y)) >= defs.SIMILAR_THRESHOLD


def trim_story(story: str) -> str:
    return story[-defs.CONTEXT_MAX_CHARS :]


# ---------- Ollama ----------
class OllamaClient:
    def __init__(self, model: str = defs.MODEL, url: str = defs.OLLAMA_URL):
        self.model, self.url = model, url
        self._http = httpx.AsyncClient(base_url=url, timeout=defs.REQUEST_TIMEOUT)

    async def ping(self) -> bool:
        try:
            r = await self._http.get("/api/tags", timeout=2.0)
            names = [m["name"] for m in r.json().get("models", [])]
            return any(n == self.model or n.split(":")[0] == self.model for n in names)
        except Exception:
            return False

    async def warmup(self) -> None:
        try:
            await self._http.post("/api/generate", json={
                "model": self.model, "prompt": "", "keep_alive": defs.KEEP_ALIVE,
            })
        except Exception:
            pass

    async def stream(self, story: str, direction: Direction,
                     mode: str = defs.MODE_DEFAULT) -> AsyncIterator[str]:
        _, _, temp, instruction = direction
        m = defs.mode_of(mode)
        body = {
            "model": self.model,
            "stream": True,
            "think": False,
            "keep_alive": defs.KEEP_ALIVE,
            "messages": [
                {"role": "system",
                 "content": m["system"].format(max_chars=m["max_chars"])},
                {"role": "user",
                 "content": m["user"].format(story=trim_story(story), direction=instruction,
                                          style=defs.style_hint(story))},
            ],
            "options": {"temperature": temp, "num_predict": defs.NUM_PREDICT,
                        "stop": ["\n"]},
        }
        async with self._http.stream("POST", "/api/chat", json=body) as r:
            r.raise_for_status()
            async for line in r.aiter_lines():
                if not line:
                    continue
                d = json.loads(line)
                chunk = d.get("message", {}).get("content", "")
                if chunk:
                    yield chunk
                if d.get("done"):
                    return

    async def aclose(self) -> None:
        await self._http.aclose()


# ---------- テスト・再生用 ----------
class FakeClient:
    """script: {方向キー: [返す文, ...]}。尽きたら既定文。delay は1チャンクごとの待ち。"""

    def __init__(self, script: dict[str, list[str]] | None = None, delay: float = 0.0):
        self.queues: dict[str, deque[str]] = defaultdict(deque)
        for k, v in (script or {}).items():
            self.queues[k].extend(v)
        self.delay = delay
        self.calls: list[tuple[str, str]] = []      # (方向キー, 渡された本文)

    async def ping(self) -> bool:
        return True

    async def stream(self, story: str, direction: Direction,
                     mode: str = defs.MODE_DEFAULT) -> AsyncIterator[str]:
        key = direction[0]
        self.calls.append((key, story))
        q = self.queues[key]
        text = q.popleft() if q else f"{direction[1]}の案が続いた{len(self.calls)}。"
        half = max(1, len(text) // 2)
        for part in (text[:half], text[half:]):
            if self.delay:
                await asyncio.sleep(self.delay)
            yield part


# ---------- 3案の生成 ----------
OnUpdate = Callable[[int, str], None]       # (案の番号 0..2, 流れている途中の文)


async def gen_candidate(client: LLMClient, story: str, d: Direction,
                        on_delta: Callable[[str], None] | None = None,
                        avoid: list[str] | None = None,
                        mode: str = defs.MODE_DEFAULT) -> Candidate:
    max_chars = defs.mode_of(mode)["max_chars"]
    cand = Candidate(key=d[0], label=d[1], temp=d[2])
    t0 = time.monotonic()
    for attempt in range(1 + defs.RETRY_ON_BAD):
        raw = ""
        try:
            async for chunk in client.stream(story, d, mode):
                raw += chunk
                if on_delta:
                    on_delta(clean(raw) or raw.strip()[:max_chars])
        except asyncio.CancelledError:
            raise
        except Exception as e:                     # 接続失敗・タイムアウト
            cand.error = f"{type(e).__name__}"
            break
        text = clean(raw)
        bad = (not text or len(text) > max_chars
               or any(similar(text, a) for a in (avoid or [])))
        if not bad:
            cand.text, cand.ok = text, True
            break
        cand.error = "bad"
    cand.ms = int((time.monotonic() - t0) * 1000)
    return cand


async def gen_all(client: LLMClient, story: str, on_update: OnUpdate | None = None,
                  mode: str = defs.MODE_DEFAULT) -> list[Candidate]:
    """3方向を生成。PARALLEL=False なら逐次。近い案は後のほうを再要求。"""
    dirs = defs.mode_of(mode)["directions"]
    def mk(i: int):
        return (lambda s: on_update(i, s)) if on_update else None

    if defs.PARALLEL:
        res = await asyncio.gather(*[gen_candidate(client, story, d, mk(i), mode=mode)
                                     for i, d in enumerate(dirs)])
        out = list(res)
        # 近い案が出たら、後ろのほうを避ける指定つきで引き直す(1回)
        for i in range(1, len(out)):
            prior = [c.text for c in out[:i] if c.ok]
            if out[i].ok and any(similar(out[i].text, p) for p in prior):
                out[i] = await gen_candidate(client, story, dirs[i], mk(i), avoid=prior, mode=mode)
        return out
    out: list[Candidate] = []
    for i, d in enumerate(dirs):
        out.append(await gen_candidate(client, story, d, mk(i), mode=mode,
                                       avoid=[c.text for c in out if c.ok]))
    return out


async def _ping_main() -> int:
    c = OllamaClient()
    if not await c.ping():
        print(f"NG: {defs.OLLAMA_URL} に届かない、またはモデル {defs.MODEL} が無い")
        await c.aclose()
        return 1
    story = "雨の駅で、ぼくは知らない切符を拾った。"
    for run in ("初回", "2回目"):
        t0 = time.monotonic()
        cands = await gen_all(c, story)
        print(f"[{run}] {time.monotonic() - t0:.1f}s")
        for x in cands:
            print(f"  {x.label}: {x.text or defs.GEN_FAIL} ({x.ms}ms)")
    await c.aclose()
    return 0


if __name__ == "__main__":
    if "--ping" in sys.argv:
        sys.exit(asyncio.run(_ping_main()))
    print("uv run python ollama_client.py --ping")
