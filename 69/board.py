# 状態遷移図と時間の帯を描く(HTML + SVG)。見た目は board.css
from dataclasses import dataclass, field
from pathlib import Path

from defs import WEIGHTS, 出来事, 色相
from machine import DiceHub, Hub, make_song, nodes_from

CSS = "<style>" + (Path(__file__).parent / "board.css").read_text() + "</style>"


@dataclass
class 様子:
    # 再生位置 t での「いま」。図・帯・見出しはこれだけを見て描く
    log: list  # 歌った行(Machine.log)
    記録: list  # 出来事の命令と実行(Machine.記録)
    t: float
    step: int
    k: int
    dice: bool
    区切り: str
    cut: bool
    total: int
    now: dict | None = None
    done: set = field(default_factory=set)
    予約: list = field(default_factory=list)
    傾け: bool = False
    傾き: dict = field(default_factory=dict)
    流す: bool = False
    跳び: list = field(default_factory=list)


def いまを見る(log, 記録, t, pos, dice, 区切り, cut, total):
    step, k = pos  # 再生器が送ってくる [歩, 何回目]
    様 = 様子(log, 記録, t, step, k, dice, 区切り, cut, total)
    様.now = next((e for e in log if e["歩"] == step and e["k"] == k), None) if step < total else None
    様.done = {e["状態"] for e in log if e["歩"] < step}
    # 予約中 = 命令が済んで、まだ実行されていない(上書きで消えたもの・曲のあとに来たものは除く)
    様.予約 = [
        e for e in 記録
        if e["軸"] == "横" and e["命令"] <= t and (e["実行"] is None or t < e["実行"])
        and e["結果"] != "曲が終わったあと" and not (e["消えた"] is not None and e["消えた"] <= t)
    ]
    様.傾け = dice and 区切り == "節"  # 予約が行き先ではなく重みの傾きになる
    # 図に描く傾き: 予約中ならその傾き(矢印が流れる)、なければいま効いている傾き(↑ の印だけ)
    効いている = [e for e in 記録 if e["軸"] == "横" and e["実行"] is not None and e["実行"] <= t]
    様.流す = 様.傾け and bool(様.予約)
    if 様.流す:
        様.傾き = 出来事[様.予約[-1]["名前"]]["傾き"]
    elif 様.傾け and 効いている:
        様.傾き = 出来事[効いている[-1]["名前"]]["傾き"]
    # 行で待って跳んだ矢印(紙の図に無い矢印)だけ、実行後に灰色の点線で残す
    様.跳び = [e for e in 記録 if e.get("着") and e["元"] != "2" and e["実行"] <= t]
    return 様


def 図(様):
    # 状態遷移図を HTML(カード)+ SVG(矢印)で描く。座標は 960×520 の中で決め、% に直して置く
    start = make_song(dict(WEIGHTS) if 様.dice else None)
    nodes = nodes_from(start)
    hub = next(n for n in nodes if isinstance(n, Hub))
    right = [hub.chorus, *hub.verses]
    others = [n for n in nodes if n is not hub and n not in right]
    W, H, CW, R = 960, 520, 250, 62  # 幅・高さ・カードの幅・hub の半径
    pos = {hub.name: (420, H / 2)}
    for i, n in enumerate(others):
        pos[n.name] = (135, H / 2 + (i - (len(others) - 1) / 2) * 120)
    for i, n in enumerate(right):
        pos[n.name] = (740, 52 + i * (H - 150) / max(1, len(right) - 1))
    pos["終"] = (565, H - 30)  # hub の右下。右の列のカードの裏を矢印が通らないように
    now = 様.now["状態"] if 様.now is not None else None

    def side(name, s):
        x, y = pos[name]
        half = R if name == hub.name else (17 if name == "終" else CW / 2)
        return x + s * half, y

    def curve(a, b, dy=0):
        # a → b の3次ベジェ。左右に並ぶなら向かい合う辺どうし、同じ列なら右へ膨らませて戻る
        (ax, _), (bx, _) = pos[a], pos[b]
        if ax == bx:
            (x0, y0), (x1, y1) = side(a, 1), side(b, 1)
            c1, c2 = (x0 + 120, y0), (x1 + 120, y1)
        else:
            s = 1 if ax < bx else -1
            (x0, y0), (x1, y1) = side(a, s), side(b, -s)
            y0, y1 = y0 + dy, y1 + dy
            dx = (x1 - x0) * 0.5
            c1, c2 = (x0 + dx, y0), (x1 - dx, y1)
        pts = [(x0, y0), c1, c2, (x1, y1)]
        u = 0.6  # ラベルを置く位置(曲線の 6 割)
        lx = sum(c * p[0] for c, p in zip([(1 - u) ** 3, 3 * (1 - u) ** 2 * u, 3 * (1 - u) * u**2, u**3], pts))
        ly = sum(c * p[1] for c, p in zip([(1 - u) ** 3, 3 * (1 - u) ** 2 * u, 3 * (1 - u) * u**2, u**3], pts))
        d = f"M{x0:.1f},{y0:.1f} C{c1[0]:.1f},{c1[1]:.1f} {c2[0]:.1f},{c2[1]:.1f} {x1:.1f},{y1:.1f}"
        return d, lx, ly

    paths, labels = [], []

    def edge(a, b, cls="", label="", width=1.6, dy=0, lcls=""):
        d, lx, ly = curve(a, b, dy)
        mk = "hot" if any(c in cls for c in ("hot", "tilt", "flow")) else "dim"
        paths.append(f'<path d="{d}" class="{cls}" style="stroke-width:{width:.1f}" marker-end="url(#mk-{mk})"/>')
        if label:
            labels.append(f'<div class="lb {lcls}" style="left:{lx / W * 100:.2f}%;top:{ly / H * 100:.2f}%">{label}</div>')

    # 状態 → hub(戻り)。いまの状態から出る矢印は琥珀色
    for n in nodes:
        if n is hub or n.hub is None:
            continue
        ret = n in right
        edge(n.name, hub.name, ("hot" if n.name == now else ("ret" if ret else "")), dy=9 if ret else 0)
    # hub → 行き先
    hot_hub = now == hub.name
    if isinstance(hub, DiceHub):
        w = {k: v * 様.傾き.get(k, 1) for k, v in hub.weights.items()}
        s = sum(w.values())
        for to, v in w.items():
            p = v / s
            tilt = to in 様.傾き
            cls = ("flow" if 様.流す else "tilt") if tilt else ("hot" if hot_hub else "")
            lab = f"<b>{p:.0%}</b>{' ↑' if tilt else ''}<small>w{v:g}</small>"
            edge(hub.name, to, cls, lab, 1.2 + 9 * p, dy=-9 if to != "終" else 0, lcls="hot" if tilt else "")
    else:
        edge(hub.name, hub.chorus.name, "hot" if hot_hub else "", "switch=True", dy=-9)
        for i, v in enumerate(hub.verses, 1):
            edge(hub.name, v.name, ("hot " if hot_hub else "") + "dash", f"替え詞{i}", dy=-9)
        edge(hub.name, "終", ("hot " if hot_hub else "") + "dash", "尽きた")
    # 行で待って跳んだ矢印(紙の図に無い矢印)
    for e in 様.跳び:
        edge(e["元"], e["着"], "jump", f'{e["名前"]} {e["実行"]:.1f}s', 1.4)
    # 行き先を予約しているとき: 流れる光の矢印
    if not 様.傾け and now is not None:
        for e in 様.予約:
            あと = f'あと {e["実行"] - 様.t:.1f}s' if e["実行"] is not None else "区切り待ち"
            src = now if 様.区切り == "行" else hub.name  # 節で待つときは hub を歌い終えてから移る
            edge(src, e["行き先"], "flow", f'予約 {e["名前"]} · {あと}', 3.2, dy=-9 if src == hub.name else 0, lcls="hot")

    goals = (set(様.傾き) if 様.流す else set()) if 様.傾け else {e["行き先"] for e in 様.予約}

    def state(name):
        if name == now:
            return "now"
        if name in goals:
            return "goal"
        return "done" if name in 様.done else ""

    cards = []
    for n in nodes:
        x, y = pos[n.name]
        st = f'left:{x / W * 100:.2f}%;top:{y / H * 100:.2f}%;--nh:{色相[n.name]}'
        if n is hub:
            cards.append(f'<div class="hub {state(n.name)}" style="{st}"><b class="no">{n.name}</b><span class="ly">{n.line}</span></div>')
            continue
        dots = "".join(
            f'<s class="{"on" if n.name == now and j <= 様.k else ""}"></s>' for j in range(n.repeat)
        ) if n.repeat > 1 else ""
        cards.append(
            f'<div class="nd {state(n.name)}" style="{st}"><b class="no">{n.name}</b>'
            f'<span class="ly">{n.line}</span><i class="rep">{dots}</i></div>'
        )
    end_on = "now" if (様.step >= 様.total and not 様.cut) else ("goal" if "終" in goals else "")
    x, y = pos["終"]
    cards.append(f'<div class="end {end_on}" style="left:{x / W * 100:.2f}%;top:{y / H * 100:.2f}%">終</div>')
    svg = (
        f'<svg viewBox="0 0 {W} {H}" preserveAspectRatio="none"><defs>'
        '<marker id="mk-dim" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" markerUnits="userSpaceOnUse" orient="auto"><path d="M0,1 L9,5 L0,9 z" fill="rgba(255,255,255,.45)"/></marker>'
        '<marker id="mk-hot" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="9" markerHeight="9" markerUnits="userSpaceOnUse" orient="auto"><path d="M0,1 L9,5 L0,9 z" fill="hsl(32 95% 62%)"/></marker>'
        f'</defs>{"".join(paths)}</svg>'
    )
    return f'<div class="stage">{svg}{"".join(labels)}{"".join(cards)}</div>'


def 帯(様):
    # 時間の帯: 上に出来事(▼命令 → 実行の線と待ち秒)、下に歌った行と歌い手の点。光る線がいまの時刻
    end = 様.log[-1]["終"]
    T = max([end] + [e["命令"] for e in 様.記録]) + 0.5
    W, L, R = 960, 10, 10
    x = lambda s: L + s * (W - L - R) / T
    g = []
    for e in 様.log:
        x0, x1 = x(e["始"]), x(e["終"])
        h = 色相[e["状態"]]
        g.append(f'<rect x="{x0:.1f}" y="92" width="{max(1, x1 - x0 - 2):.1f}" height="24" rx="4" fill="hsl({h} 65% 58% / .55)" stroke="hsl({h} 80% 75% / .6)" stroke-width=".6"/>')
        if e["k"] == 0:
            g.append(f'<text x="{x0 + 5:.1f}" y="108" class="bn">{e["状態"]}</text>')
        for j in range(e["歌い手"]):
            g.append(f'<circle cx="{x0 + 5 + j * 5:.1f}" cy="124" r="1.6" fill="rgba(245,242,234,.6)"/>')
    for i, e in enumerate(様.記録):
        y = 22 + (i % 3) * 20
        xc = x(e["命令"])
        col = "hsl(32 95% 62%)" if e["軸"] == "横" else "hsl(195 90% 65%)"
        g.append(f'<polygon points="{xc - 4:.1f},{y - 8} {xc + 4:.1f},{y - 8} {xc:.1f},{y}" fill="{col}"/>')
        g.append(f'<line x1="{xc:.1f}" y1="{y}" x2="{xc:.1f}" y2="92" stroke="{col}" stroke-opacity=".5" stroke-width="1" stroke-dasharray="2 3"/>')
        if e["実行"] is not None and e["実行"] > e["命令"]:
            xe = x(e["実行"])
            g.append(f'<path d="M{xc:.1f},{y} H{xe:.1f} V92" fill="none" stroke="{col}" stroke-width="1.6"/>')
            g.append(f'<text x="{xe + 4:.1f}" y="{y + 4}" class="et">{e["名前"]} <tspan class="wt">待ち {e["待ち"]:.1f}s</tspan></text>')
        else:
            g.append(f'<text x="{xc + 6:.1f}" y="{y + 4}" class="et">{e["名前"]} <tspan class="wt">{e["結果"]}</tspan></text>')
    for s in range(0, int(T) + 1, 10):
        g.append(f'<text x="{x(s):.1f}" y="146" class="ax">{s}s</text>')
    g.append(f'<line x1="{x(様.t):.1f}" y1="4" x2="{x(様.t):.1f}" y2="134" class="ph"/>')
    return f'<svg class="band" viewBox="0 0 {W} 152">{"".join(g)}</svg>'


def 板(様):
    # 見出し(いま・予約)+ 帯 + 図 + 通った道。戻り値は (HTML, 出来事の表)
    表 = [
        {
            "出来事": e["名前"],
            "命令(秒)": f'{e["命令"]:.1f}',
            "実行(秒)": f'{e["実行"]:.1f}' if e["実行"] is not None else "—",
            "待ち(秒)": f'{e["待ち"]:.1f}' if e["待ち"] is not None else "—",
            "結果": e["結果"],
        }
        for e in 様.記録
    ]
    if 様.now is not None:
        いま = (
            f'<span class="k">NOW</span><b>{様.now["状態"]}. {様.now["行"]}</b>'
            f'<span class="m">{様.now["k"] + 1} 回目 · 歌い手 {様.now["歌い手"]} 人</span>'
        )
    else:
        いま = f'<span class="k">NOW</span><b>{"上限で打ち切り" if 様.cut else "終わり"}</b>'
    if 様.予約:
        いま += '<span class="rv">予約中 ' + "、".join(
            f'{e["名前"]}(サイコロを傾ける)' if 様.傾け else f'{e["名前"]} → {e["行き先"]}' for e in 様.予約
        ) + "</span>"
    道 = "".join(
        f'<i style="--nh:{色相[e["状態"]]}">{e["状態"]}</i>' for e in 様.log if e["k"] == 0
    ) + ('<i class="x">…</i>' if 様.cut else '<i class="x">終</i>')
    return f'{CSS}<div class="d69"><div class="head">{いま}</div>{帯(様)}{図(様)}<div class="path">{道}</div></div>', 表
