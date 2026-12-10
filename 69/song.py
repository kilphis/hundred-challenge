import marimo

__generated_with = "0.26.1"
app = marimo.App(width="medium", app_title="酔いどれ水夫の状態機械")


@app.cell
def _():
    import marimo as mo
    return (mo,)


@app.cell(hide_code=True)
def _(mo):
    mo.md(r"""
    # 酔いどれ水夫の状態機械

    紙(`IMG_0570.JPG`)の Node / Hub / Machine をそのまま打ったもの。
    歌の1行が1つの状態、**Early in the morning** が hub。
    hub は `switch` で「サビ(Way hay)」と「次の替え詞」を交互に選ぶ。
    **サイコロ**にすると、hub からの分かれ道を矢印の重み(確率)で選ぶ。矢印の太さと数字が重み。

    **出来事で押す**: 再生を止めた位置で出来事のボタンを押すと、その時刻に出来事が入り、曲が作り直される。

    - 横の遷移(嵐・落水者・暴れる・到着)はすぐには移らず**予約**になり、「待つ区切り」まで待つ
        - 節で待つ: 紙なら予約の行き先へ移る。サイコロなら行き先を命令せず、hub で振るサイコロの**重みを傾ける**だけ(外れることもある)
        - 行で待つ: 1行ごとに行き先へ跳ぶ(命令)。待ちは短いが、×3 の型が切れる
    - 縦の遷移(乗客)は待たずに、その場で歌い手が1人増える(声が重なる)

    オレンジの矢印 = いまの点から次に行きうる矢印。流れる矢印 = 予約中。
    """)
    return


@app.cell
def _():
    # hub からの矢印の重み(調整はここだけ)。キーは行き先の番号、"終" は歌を終える
    WEIGHTS = {"3": 2.0, "5": 1.0, "6": 1.0, "4": 1.0, "終": 0.5}
    # ゲームの出来事。横: 行き先(紙・行で待つとき)と、重みの傾き(サイコロで節を待つとき)。縦: その場で歌い手 +1
    出来事 = {
        "嵐": dict(軸="横", 行き先="3", 傾き={"3": 4.0}, 意味="サビ(Way hay)へ"),
        "落水者": dict(軸="横", 行き先="6", 傾き={"6": 4.0}, 意味="Put him in a long boat へ"),
        "暴れる": dict(軸="横", 行き先="5", 傾き={"5": 4.0}, 意味="Shave his belly へ"),
        "到着": dict(軸="横", 行き先="4", 傾き={"4": 3.0, "終": 4.0}, 終わる=True, 意味="締めの行 That's what we do へ。hub を歌って終わる"),
        "乗客": dict(軸="縦", 意味="歌い手 +1(待たない)"),
    }
    例の台本 = [("暴れる", 4.0), ("乗客", 14.0), ("嵐", 22.0), ("乗客", 30.0), ("到着", 45.0)]
    MAX_STEPS = 40  # サイコロで終わらないときの打ち切り(状態を訪れる回数)
    return MAX_STEPS, WEIGHTS, 例の台本, 出来事


@app.cell
def _(mo, 例の台本):
    get_台本, set_台本 = mo.state(list(例の台本))
    get_再開, set_再開 = mo.state(0.0)  # 台本を変えて曲を作り直したあと、再生器をどこから始めるか
    return get_再開, get_台本, set_再開, set_台本


@app.cell(hide_code=True)
def _(mo):
    mode = mo.ui.radio(["紙(交互)", "サイコロ"], value="サイコロ", label="hub の選び方", inline=True)
    seed = mo.ui.number(start=0, stop=9999, value=0, label="サイコロの種")
    区切り = mo.ui.radio(
        options={"節の終わり(hub を歌い終えたら)": "節", "行の終わり(1行ごと)": "行"},
        value="節の終わり(hub を歌い終えたら)",
        label="待つ区切り",
        inline=True,
    )
    音色 = mo.ui.radio(
        options={"楽団(楽器が旋律を弾く。乗客で楽器が加わる)": "楽団", "歌声(VOICEVOX)": "歌声"},
        value="楽団(楽器が旋律を弾く。乗客で楽器が加わる)",
        label="音色",
        inline=True,
    )
    mo.vstack([mo.hstack([mode, seed], justify="start", gap=2), 区切り, 音色])
    return mode, seed, 区切り, 音色


@app.cell(hide_code=True)
def _(RATE, get_再開, marks, mo, song, ticks, total):
    from player import Player  # anywidget。鳴らしながら、いま何歩目の何回目か・何秒かを返す

    player = mo.ui.anywidget(Player(song, RATE, marks, total, ticks, get_再開()))
    mo.vstack([mo.md(f"**全部を歌う**({total} 歩・{len(song) / RATE:.0f} 秒)。再生すると図の光が音について進む"), player])
    return (player,)


@app.cell(hide_code=True)
def _(get_台本, mo, player, set_再開, set_台本, 例の台本, 出来事):
    _t = round(player.value["t"], 1)

    def 台本を(f):
        # 台本を書き換え、作り直した曲をいまの時刻から再開させる
        def on_click(_):
            set_再開(_t)
            set_台本(f)

        return on_click

    def 足す(名前):
        return 台本を(lambda ev: sorted(ev + [(名前, _t)], key=lambda e: e[1]))

    _ボタン = [mo.ui.button(label=f"{名} @ {_t:.1f}秒", tooltip=d["意味"], on_click=足す(名)) for 名, d in 出来事.items()]
    _台本 = "、".join(f"{n} {t:.1f}秒" for n, t in get_台本()) or "(なし)"
    mo.vstack(
        [
            mo.md("**出来事**(再生を止めた位置に入る)"),
            mo.hstack(_ボタン, justify="start"),
            mo.hstack(
                [
                    mo.ui.button(label="全部消す", on_click=台本を(lambda ev: [])),
                    mo.ui.button(label="例に戻す", on_click=台本を(lambda ev: list(例の台本))),
                    mo.md(f"台本: {_台本}"),
                ],
                justify="start",
            ),
        ]
    )
    return


@app.cell(hide_code=True)
def _(DiceHub, Hub, WEIGHTS, cut, full_log, make_song, mo, mode, nodes_from, player, total, 出来事, 出来事ログ, 区切り):
    t = player.value["t"]
    _step, _k = player.value["pos"]  # 再生器が送ってくる [歩, 何回目]
    _dice = mode.value == "サイコロ"
    _色相 = {"1": 200, "2": 45, "3": 350, "4": 150, "5": 280, "6": 25}  # 状態ごとの色相(番号の丸・帯・通った道)

    _now = next((e for e in full_log if e["歩"] == _step and e["k"] == _k), None) if _step < total else None
    _done = {e["状態"] for e in full_log if e["歩"] < _step}
    # 予約中 = 命令が済んで、まだ実行されていない(上書きで消えたもの・曲のあとに来たものは除く)
    _予約 = [
        e for e in 出来事ログ
        if e["軸"] == "横" and e["命令"] <= t and (e["実行"] is None or t < e["実行"])
        and e["結果"] != "曲が終わったあと" and not (e["消えた"] is not None and e["消えた"] <= t)
    ]
    _傾け = _dice and 区切り.value == "節"  # 予約が行き先ではなく重みの傾きになる
    # 図に描く傾き: 予約中ならその傾き(矢印が流れる)、なければいま効いている傾き(↑ の印だけ)
    _効いている = [e for e in 出来事ログ if e["軸"] == "横" and e["実行"] is not None and e["実行"] <= t]
    _流す = _傾け and bool(_予約)
    if _流す:
        _傾き = 出来事[_予約[-1]["名前"]]["傾き"]
    elif _傾け and _効いている:
        _傾き = 出来事[_効いている[-1]["名前"]]["傾き"]
    else:
        _傾き = {}
    # 行で待って跳んだ矢印(紙の図に無い矢印)だけ、実行後に灰色の点線で残す
    _跳び = [e for e in 出来事ログ if e.get("着") and e["元"] != "2" and e["実行"] <= t]

    def 図():
        # 状態遷移図を HTML(カード)+ SVG(矢印)で描く。座標は 960×520 の中で決め、% に直して置く
        start = make_song(dict(WEIGHTS) if _dice else None)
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
        now = _now["状態"] if _now is not None else None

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
            w = {k: v * _傾き.get(k, 1) for k, v in hub.weights.items()}
            s = sum(w.values())
            for to, v in w.items():
                p = v / s
                tilt = to in _傾き
                cls = ("flow" if _流す else "tilt") if tilt else ("hot" if hot_hub else "")
                lab = f"<b>{p:.0%}</b>{' ↑' if tilt else ''}<small>w{v:g}</small>"
                edge(hub.name, to, cls, lab, 1.2 + 9 * p, dy=-9 if to != "終" else 0, lcls="hot" if tilt else "")
        else:
            edge(hub.name, hub.chorus.name, "hot" if hot_hub else "", "switch=True", dy=-9)
            for i, v in enumerate(hub.verses, 1):
                edge(hub.name, v.name, ("hot " if hot_hub else "") + "dash", f"替え詞{i}", dy=-9)
            edge(hub.name, "終", ("hot " if hot_hub else "") + "dash", "尽きた")
        # 行で待って跳んだ矢印(紙の図に無い矢印)
        for e in _跳び:
            edge(e["元"], e["着"], "jump", f'{e["名前"]} {e["実行"]:.1f}s', 1.4)
        # 行き先を予約しているとき: 流れる光の矢印
        if not _傾け and now is not None:
            for e in _予約:
                あと = f'あと {e["実行"] - t:.1f}s' if e["実行"] is not None else "区切り待ち"
                src = now if 区切り.value == "行" else hub.name  # 節で待つときは hub を歌い終えてから移る
                edge(src, e["行き先"], "flow", f'予約 {e["名前"]} · {あと}', 3.2, dy=-9 if src == hub.name else 0, lcls="hot")

        goals = (set(_傾き) if _流す else set()) if _傾け else {e["行き先"] for e in _予約}

        def state(name):
            if name == now:
                return "now"
            if name in goals:
                return "goal"
            return "done" if name in _done else ""

        cards = []
        for n in nodes:
            x, y = pos[n.name]
            st = f'left:{x / W * 100:.2f}%;top:{y / H * 100:.2f}%;--nh:{_色相[n.name]}'
            if n is hub:
                cards.append(f'<div class="hub {state(n.name)}" style="{st}"><b class="no">{n.name}</b><span class="ly">{n.line}</span></div>')
                continue
            dots = "".join(
                f'<s class="{"on" if n.name == now and j <= _k else ""}"></s>' for j in range(n.repeat)
            ) if n.repeat > 1 else ""
            cards.append(
                f'<div class="nd {state(n.name)}" style="{st}"><b class="no">{n.name}</b>'
                f'<span class="ly">{n.line}</span><i class="rep">{dots}</i></div>'
            )
        end_on = "now" if (_step >= total and not cut) else ("goal" if "終" in goals else "")
        x, y = pos["終"]
        cards.append(f'<div class="end {end_on}" style="left:{x / W * 100:.2f}%;top:{y / H * 100:.2f}%">終</div>')
        svg = (
            f'<svg viewBox="0 0 {W} {H}" preserveAspectRatio="none"><defs>'
            '<marker id="mk-dim" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" markerUnits="userSpaceOnUse" orient="auto"><path d="M0,1 L9,5 L0,9 z" fill="rgba(255,255,255,.45)"/></marker>'
            '<marker id="mk-hot" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="9" markerHeight="9" markerUnits="userSpaceOnUse" orient="auto"><path d="M0,1 L9,5 L0,9 z" fill="hsl(32 95% 62%)"/></marker>'
            f'</defs>{"".join(paths)}</svg>'
        )
        return f'<div class="stage">{svg}{"".join(labels)}{"".join(cards)}</div>'

    def 帯():
        # 時間の帯: 上に出来事(▼命令 → 実行の線と待ち秒)、下に歌った行と歌い手の点。光る線がいまの時刻
        end = full_log[-1]["終"]
        T = max([end] + [e["命令"] for e in 出来事ログ]) + 0.5
        W, L, R = 960, 10, 10
        x = lambda s: L + s * (W - L - R) / T
        g = []
        for e in full_log:
            x0, x1 = x(e["始"]), x(e["終"])
            h = _色相[e["状態"]]
            g.append(f'<rect x="{x0:.1f}" y="92" width="{max(1, x1 - x0 - 2):.1f}" height="24" rx="4" fill="hsl({h} 65% 58% / .55)" stroke="hsl({h} 80% 75% / .6)" stroke-width=".6"/>')
            if e["k"] == 0:
                g.append(f'<text x="{x0 + 5:.1f}" y="108" class="bn">{e["状態"]}</text>')
            for j in range(e["歌い手"]):
                g.append(f'<circle cx="{x0 + 5 + j * 5:.1f}" cy="124" r="1.6" fill="rgba(245,242,234,.6)"/>')
        for i, e in enumerate(出来事ログ):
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
        g.append(f'<line x1="{x(t):.1f}" y1="4" x2="{x(t):.1f}" y2="134" class="ph"/>')
        return f'<svg class="band" viewBox="0 0 {W} 152">{"".join(g)}</svg>'

    _表 = [
        {
            "出来事": e["名前"],
            "命令(秒)": f'{e["命令"]:.1f}',
            "実行(秒)": f'{e["実行"]:.1f}' if e["実行"] is not None else "—",
            "待ち(秒)": f'{e["待ち"]:.1f}' if e["待ち"] is not None else "—",
            "結果": e["結果"],
        }
        for e in 出来事ログ
    ]
    if _now is not None:
        _いま = (
            f'<span class="k">NOW</span><b>{_now["状態"]}. {_now["行"]}</b>'
            f'<span class="m">{_now["k"] + 1} 回目 · 歌い手 {_now["歌い手"]} 人</span>'
        )
    else:
        _いま = f'<span class="k">NOW</span><b>{"上限で打ち切り" if cut else "終わり"}</b>'
    if _予約:
        _いま += '<span class="rv">予約中 ' + "、".join(
            f'{e["名前"]}(サイコロを傾ける)' if _傾け else f'{e["名前"]} → {e["行き先"]}' for e in _予約
        ) + "</span>"
    _道 = "".join(
        f'<i style="--nh:{_色相[e["状態"]]}">{e["状態"]}</i>' for e in full_log if e["k"] == 0
    ) + ('<i class="x">…</i>' if cut else '<i class="x">終</i>')

    _css = """
    <style>
    .d69{--h:205;--hot:hsl(32 95% 62%);--ink:#f5f2ea;--mute:rgba(245,242,234,.62);
      --sans:"Avenir Next","SF Pro Display","Hiragino Sans",sans-serif;--serif:"Didot","Hiragino Mincho ProN",serif;
      position:relative;overflow:hidden;border-radius:20px;padding:18px 20px 16px;color:var(--ink);font-family:var(--sans);
      background:
        radial-gradient(60% 60% at 18% 12%,hsl(var(--h) 85% 40% / .55),transparent 62%),
        radial-gradient(55% 55% at 88% 86%,hsl(calc(var(--h) + 55) 85% 42% / .4),transparent 62%),
        radial-gradient(40% 40% at 64% 8%,hsl(calc(var(--h) - 45) 90% 50% / .25),transparent 62%),
        #07070d;}
    .d69::after{content:"";position:absolute;inset:0;pointer-events:none;
      background:radial-gradient(120% 90% at 50% 45%,transparent 55%,rgba(0,0,0,.5));}
    .d69 .head{display:flex;align-items:baseline;gap:14px;flex-wrap:wrap;margin:2px 4px 6px}
    .d69 .head .k{font-size:11px;letter-spacing:.22em;color:var(--hot)}
    .d69 .head b{font:italic 400 22px var(--serif);letter-spacing:-.01em;text-shadow:0 0 .35em hsl(32 100% 62% / .55)}
    .d69 .head .m{font-size:12px;letter-spacing:.08em;color:var(--mute)}
    .d69 .head .rv{margin-left:auto;font-size:12px;letter-spacing:.06em;color:hsl(32 100% 80%);padding:3px 10px;border-radius:99px;
      border:1px solid hsl(32 95% 65% / .55);background:hsl(32 90% 50% / .12);animation:d69pulse 1.6s ease-in-out infinite}
    .d69 svg.band{width:100%;display:block;margin-bottom:4px}
    .d69 .band .bn{font:600 11px var(--sans);fill:rgba(255,255,255,.92)}
    .d69 .band .et{font:500 11px var(--sans);fill:var(--ink)} .d69 .band .wt{fill:var(--mute)}
    .d69 .band .ax{font:400 10px var(--sans);fill:var(--mute);text-anchor:middle;letter-spacing:.06em}
    .d69 .band .ph{stroke:hsl(32 95% 62%);stroke-width:2;filter:drop-shadow(0 0 4px hsl(32 95% 60%))}
    .d69 .stage{position:relative;container-type:inline-size;aspect-ratio:960/520;margin-top:4px}
    .d69 .stage svg{position:absolute;inset:0;width:100%;height:100%;overflow:visible}
    .d69 .stage path{fill:none;stroke:rgba(255,255,255,.28);stroke-linecap:round}
    .d69 .stage path.ret{stroke:rgba(255,255,255,.12)}
    .d69 .stage path.dash{stroke-dasharray:3 6}
    .d69 .stage path.hot{stroke:hsl(32 95% 62% / .9)}
    .d69 .stage path.tilt{stroke:hsl(32 95% 62% / .8)}
    .d69 .stage path.jump{stroke:rgba(255,255,255,.4);stroke-dasharray:5 6}
    .d69 .stage path.flow{stroke:var(--hot);stroke-dasharray:12 10;animation:d69flow .7s linear infinite;
      filter:drop-shadow(0 0 5px hsl(32 95% 60%))}
    .d69 .nd,.d69 .hub,.d69 .end,.d69 .lb{position:absolute;transform:translate(-50%,-50%)}
    .d69 .nd{width:26%;display:flex;align-items:center;gap:1cqw;padding:1cqw 1.2cqw;border-radius:1.5cqw;font-size:1.45cqw;
      background:linear-gradient(160deg,rgba(255,255,255,.12),rgba(255,255,255,.03));border:1px solid rgba(255,255,255,.16);
      backdrop-filter:blur(12px) saturate(1.4);box-shadow:0 1.6cqw 3.2cqw rgba(0,0,0,.4),inset 0 1px 0 rgba(255,255,255,.2)}
    .d69 .no{flex:none;display:grid;place-items:center;width:2.7cqw;height:2.7cqw;border-radius:50%;font:600 1.3cqw/1 var(--sans);
      color:hsl(var(--nh) 90% 84%);background:hsl(var(--nh) 70% 55% / .22);border:1px solid hsl(var(--nh) 80% 70% / .7)}
    .d69 .ly{font-family:var(--serif);font-style:italic;line-height:1.22}
    .d69 .rep{display:flex;gap:.4cqw;margin-left:auto;padding-left:.4cqw}
    .d69 .rep s{width:.75cqw;height:.75cqw;border-radius:50%;background:rgba(255,255,255,.2)}
    .d69 .rep s.on{background:var(--hot);box-shadow:0 0 .9cqw var(--hot)}
    .d69 .done{border-color:hsl(var(--h) 80% 75% / .45);background:linear-gradient(160deg,hsl(var(--h) 70% 55% / .22),hsl(var(--h) 60% 40% / .06))}
    .d69 .now{border-color:hsl(32 95% 72% / .95);background:linear-gradient(160deg,hsl(32 90% 55% / .42),hsl(32 90% 38% / .12));
      animation:d69glow 1.6s ease-in-out infinite}
    .d69 .now .ly{text-shadow:0 0 .4em hsl(32 100% 62% / .8)}
    .d69 .goal{border:1.5px dashed var(--hot);animation:d69pulse 1s ease-in-out infinite}
    .d69 .hub{width:13%;aspect-ratio:1;border-radius:50%;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:.6cqw;
      text-align:center;font-size:1.35cqw;padding:1cqw;box-sizing:border-box;
      background:radial-gradient(circle at 35% 30%,hsl(45 85% 62% / .38),hsl(45 60% 28% / .14) 70%);border:1px solid hsl(45 85% 70% / .55);
      backdrop-filter:blur(12px);box-shadow:0 1.6cqw 3.2cqw rgba(0,0,0,.4),inset 0 1px 0 rgba(255,255,255,.25)}
    .d69 .hub.now{background:radial-gradient(circle at 35% 30%,hsl(32 95% 62% / .6),hsl(32 80% 35% / .2) 70%)}
    .d69 .end{width:3.6%;aspect-ratio:1;border-radius:50%;display:grid;place-items:center;font-size:1.3cqw;
      border:1px solid rgba(255,255,255,.3);background:rgba(255,255,255,.06)}
    .d69 .lb{font:500 1.05cqw/1.2 var(--sans);letter-spacing:.04em;white-space:nowrap;padding:.25cqw .7cqw;border-radius:99px;
      color:var(--mute);background:rgba(10,12,22,.72);border:1px solid rgba(255,255,255,.14);display:flex;gap:.5cqw;align-items:baseline}
    .d69 .lb b{color:var(--ink);font-weight:600} .d69 .lb small{font-size:.85cqw;opacity:.7}
    .d69 .lb.hot{color:hsl(32 100% 82%);border-color:hsl(32 95% 65% / .6);background:hsl(32 60% 12% / .8)}
    .d69 .path{display:flex;flex-wrap:wrap;gap:4px;margin:8px 4px 0;align-items:center}
    .d69 .path i{font:600 11px/1 var(--sans);font-style:normal;padding:4px 7px;border-radius:99px;
      background:hsl(var(--nh) 70% 55% / .2);border:1px solid hsl(var(--nh) 80% 70% / .45);color:hsl(var(--nh) 90% 86%)}
    .d69 .path i.x{background:none;border-color:rgba(255,255,255,.25);color:var(--mute)}
    @keyframes d69flow{to{stroke-dashoffset:-22}}
    @keyframes d69glow{0%,100%{box-shadow:0 0 1.6cqw hsl(32 95% 55% / .45),inset 0 1px 0 rgba(255,255,255,.3)}
      50%{box-shadow:0 0 3.4cqw hsl(32 95% 55% / .8),inset 0 1px 0 rgba(255,255,255,.3)}}
    @keyframes d69pulse{50%{opacity:.55}}
    </style>
    """
    _板 = f'{_css}<div class="d69"><div class="head">{_いま}</div>{帯()}{図()}<div class="path">{_道}</div></div>'
    mo.vstack([mo.Html(_板), mo.ui.table(_表, selection=None, label="出来事の記録(命令 → 実行)")])
    return


@app.cell
def _(再生):
    class Node:
        def __init__(self, line, repeat=1, name="", tune="verse"):
            self.line = line
            self.repeat = repeat
            self.hub = None
            self.name = name  # 図に出す番号(紙の丸数字)。紙には無い
            self.tune = tune  # どの節で歌うか(TUNES / VOCALS の名前)。紙には無い

        def sing(self, k, 歌い手=1):
            # 直し4: 紙は repeat 回まとめて歌うが、行の区切りで割り込めるよう1行ずつ歌う
            再生(self.tune, k, 歌い手)  # 紙では print(self.line)
            return self.line

        def go(self):
            return self.hub

    class Hub(Node):
        def __init__(self, line, chorus, verses, name=""):
            super().__init__(line, name=name, tune="hub")
            self.chorus = chorus
            self.verses = verses
            self.switch = True  # 直し1: 紙では「:」で省略。無いと最初の go で AttributeError
            self._left = iter(verses)  # 直し2: next() はリストに使えない(TypeError)。iter を通す

        def go(self):
            if self.switch:
                self.switch = False
                return self.chorus
            self.switch = True
            return next(self._left, None)

    class DiceHub(Hub):
        # 紙の Hub の switch(交互)を、重みつきのサイコロに替えたもの。紙には無い
        def __init__(self, line, chorus, verses, weights, rng=None, name=""):
            super().__init__(line, chorus, verses, name=name)
            self.weights = weights  # {行き先の番号: 重み}
            self.rng = rng

        def odds(self):
            # 行き先の番号 → 確率。図の太さと数字にも使う
            total = sum(self.weights.values())
            return {k: w / total for k, w in self.weights.items() if w > 0}

        def go(self):
            odds = self.odds()
            pick = self.rng.choices(list(odds), weights=list(odds.values()))[0]
            by = {n.name: n for n in (self.chorus, *self.verses)}
            return by.get(pick)  # "終" は None = 歌い終わり

    class Machine:
        # 紙の Machine に「時計」と「出来事の台本」を足したもの。
        # 横の出来事は予約に入り、区切り(節 = hub の終わり / 行 = 各行の終わり)で実行される
        def __init__(self, start, 台本=(), 出来事=None, 区切り="節", 長さ=None, 上限=40):
            self.current = start
            self.k = 0  # いまの状態の何回目か
            self.歩 = 0  # 状態を訪れた回数(0 から)
            self.t = 0.0
            self.歌い手 = 1
            self.区切り = 区切り
            self.出来事 = 出来事 or {}
            self.長さ = 長さ
            self.上限 = 上限
            self.nodes = {}
            todo = [start]
            while todo:
                n = todo.pop()
                if n is None or n.name in self.nodes:
                    continue
                self.nodes[n.name] = n
                todo += [n.chorus, *n.verses] if isinstance(n, Hub) else [n.hub]
            self.hub = next(n for n in self.nodes.values() if isinstance(n, Hub))
            self.台本 = sorted(台本, key=lambda e: e[1])
            self.予約 = None
            self.締め = None  # 到着で向かった行。歌い終えたら hub で終わる
            self.終わる = False
            self.傾き = {}  # サイコロの hub にいま効いている傾き
            self.cut = False
            self.log = []  # 歌った行
            self.記録 = []  # 出来事の命令と実行

        def _受ける(self, t0, t1):
            # この行の間 [t0, t1) に来た出来事を受け取る。縦はその場で、横は予約に
            増える = []
            while self.台本 and self.台本[0][1] < t1:
                名前, te = self.台本.pop(0)
                d = self.出来事[名前]
                e = dict(名前=名前, 軸=d["軸"], 命令=te, 実行=None, 待ち=None, 結果="", 行き先=d.get("行き先"), 元=None, 着=None, 消えた=None)
                self.記録.append(e)
                if d["軸"] == "縦":
                    e.update(実行=te, 待ち=0.0, 結果=f"歌い手 {self.歌い手 + len(増える) + 1} 人に(その場で)")
                    増える.append(te - t0)
                else:
                    if self.予約 is not None:
                        self.予約.update(結果=f"{名前} に上書きされた", 消えた=te)
                    e["結果"] = "予約中"
                    self.予約 = e
            return 増える

        def _命令(self, now, t):
            # 予約の行き先へ移す(紙で節を待つとき・行で待つとき)。移らなかったら None
            e, self.予約 = self.予約, None
            to = self.nodes[e["行き先"]]
            e.update(実行=round(t, 2), 待ち=t - e["命令"], 元=now.name)
            if to is now:
                e["結果"] = "もうその行にいる(そのまま続ける)"
                return None
            e.update(着=to.name, 結果=f"{now.name} → {to.name} に移った")
            self.hub.switch = to is not self.hub.chorus  # サビへ跳んだら次は替え詞、替え詞へ跳んだら次はサビ(紙の hub)
            self.終わる = False
            self.締め = to if self.出来事[e["名前"]].get("終わる") else None
            return to

        def _振る(self):
            # サイコロの hub を、いま効いている傾きで振る。戻り値は (行き先, 確率の表)
            base = self.hub.weights
            self.hub.weights = {k: v * self.傾き.get(k, 1) for k, v in base.items()}
            p = self.hub.odds()
            to = self.hub.go()
            self.hub.weights = base
            return to, p

        def _傾けて振る(self, t):
            # サイコロの hub で節を待つとき: 行き先は命令せず、重みを傾けて振る。
            # 傾きは次の横の出来事が来るまで効き続ける(嵐も到着が近いのも、続く状態なので)
            e, self.予約 = self.予約, None
            self.傾き = self.出来事[e["名前"]]["傾き"]
            to, p = self._振る()
            got = to.name if to else "終"
            当たり = "当たり" if got in self.傾き else "外れ"
            e.update(実行=round(t, 2), 待ち=t - e["命令"], 元=self.hub.name, 着=got,
                     結果=f"サイコロ → {got}({当たり}。傾けた " + "・".join(f"{k} {p[k]:.0%}" for k in self.傾き) + "。以後も傾いたまま)")
            return to

        def _おしまい(self, why):
            if self.予約 is not None:
                self.予約["結果"] = why
            for 名前, te in self.台本:
                self.記録.append(dict(名前=名前, 軸=self.出来事[名前]["軸"], 命令=te, 実行=None, 待ち=None, 結果="曲が終わったあと", 行き先=None, 元=None, 着=None, 消えた=None))
            return False

        def step(self):
            n, t0 = self.current, self.t
            t1 = t0 + self.長さ(n.tune, self.k)
            前 = self.歌い手
            増える = self._受ける(t0, t1)
            self.歌い手 += len(増える)
            声 = 前 if not 増える else (前, self.歌い手, 増える[0])
            self.log.append(dict(状態=n.name, k=self.k, 歩=self.歩, 行=n.sing(self.k, 声), 始=round(t0, 3), 終=round(t1, 3), 歌い手=self.歌い手))
            self.t = t1
            最後 = self.k + 1 >= n.repeat
            nxt = False  # False = まだ決まっていない
            if self.予約 is not None and self.区切り == "行":
                nxt = self._命令(n, t1) or False
            if nxt is False and not 最後:
                self.k += 1
                return True
            if nxt is False:
                if n is self.締め:
                    self.終わる = True
                if n is self.hub and self.予約 is not None:
                    nxt = self._傾けて振る(t1) if isinstance(n, DiceHub) else self._命令(n, t1)
                elif n is self.hub and self.終わる:
                    nxt = None
                elif isinstance(n, DiceHub):
                    nxt = self._振る()[0]
                else:
                    nxt = n.go()
            self.current, self.k = nxt, 0
            self.歩 += 1
            if self.current is None:
                return self._おしまい("区切りの前に曲が終わった")
            if self.歩 >= self.上限:
                self.cut = True
                return self._おしまい("上限で打ち切り")
            return True
    return DiceHub, Hub, Machine, Node


@app.cell
def _(DiceHub, Hub, Node):
    def make_song(weights=None, rng=None):
        # weights が None なら紙どおり(交互)、あればサイコロの hub
        n1 = Node("What will we do with a drunken sailor?", repeat=3, name="1", tune="sailor")  # 歌声
        n3 = Node("Way hay and up she rises", repeat=3, name="3", tune="chorus")  # 歌声
        n4 = Node("That's what we do with a drunken sailor", repeat=3, name="4", tune="thats")  # 歌声
        n5 = Node("Shave his belly with a rusty razor", repeat=3, name="5", tune="shave")  # 歌声
        n6 = Node("Put him in a long boat till he's sober", repeat=3, name="6", tune="longboat")  # 歌声
        if weights is None:
            hub = Hub("Early in the morning", chorus=n3, verses=[n5, n6, n4], name="2")
        else:
            hub = DiceHub("Early in the morning", chorus=n3, verses=[n5, n6, n4], weights=weights, rng=rng, name="2")
        for n in (n1, n3, n4, n5, n6):
            n.hub = hub
        return n1

    return (make_song,)


@app.cell
def _(Hub, MAX_STEPS, Machine, WEIGHTS, get_台本, make_song, mode, np, seed, テープ, 出来事, 区切り, 長さ):
    import random

    # 台本どおりに最後まで走らせる。各行の sing が 再生 を呼ぶので、回し終えるとテープに全曲が入っている
    テープ.clear()
    _weights = dict(WEIGHTS) if mode.value == "サイコロ" else None
    _m = Machine(make_song(_weights, random.Random(seed.value)), get_台本(), 出来事, 区切り.value, 長さ, MAX_STEPS)
    while _m.step():
        pass
    cut = _m.cut  # 上限で打ち切ったか
    full_log = _m.log
    出来事ログ = _m.記録
    total = full_log[-1]["歩"] + 1
    song = np.concatenate(テープ)
    # 再生器が再生位置 → [歩, 何回目] を引く表と、図を描き直したい時刻(出来事の命令・実行)
    marks = [[e["歩"], e["k"], e["始"]] for e in full_log]
    ticks = sorted({e["命令"] for e in 出来事ログ} | {e["実行"] for e in 出来事ログ if e["実行"] is not None})


    def nodes_from(start):
        # start から go の行き先をたどって、全部の状態を集める(図はコードから作る)
        seen, todo = [], [start]
        while todo:
            n = todo.pop(0)
            if n is None or n in seen:
                continue
            seen.append(n)
            if isinstance(n, Hub):
                todo += [n.chorus, *n.verses]
            else:
                todo.append(n.hub)
        return seen
    return cut, full_log, marks, nodes_from, song, ticks, total, 出来事ログ


@app.cell
def _():
    # 旋律の定義(調整はここだけ)。D ドリアン、1拍 = 4分音符。(音名, 拍)
    # 1行を3回歌うとき、1回目・2回目・3回目で節が変わる(A → G → A で上がって終わる)
    TEMPO = 104  # 1分あたりの4分音符の数。day67 の歌声(踏み鳴らしの持ち場 bpm=104)に合わせる
    KEY = -5  # 合成の音を何半音動かすか。day67 の歌声は D ドリアンを5半音下げた A ドリアン(transpose=-5)
    TUNES = {
        "verse": [  # What shall we do with the drun-ken sai-lor
            [("A4", .5), ("A4", .25), ("A4", .25), ("A4", .5), ("A4", .25), ("A4", .25), ("A4", .5), ("D4", .5), ("F4", .5), ("A4", .5)],
            [("G4", .5), ("G4", .25), ("G4", .25), ("G4", .5), ("G4", .25), ("G4", .25), ("G4", .5), ("C4", .5), ("E4", .5), ("G4", .5)],
            [("A4", .5), ("A4", .25), ("A4", .25), ("A4", .5), ("A4", .25), ("A4", .25), ("A4", .5), ("B4", .5), ("C5", .5), ("D5", .5)],
        ],
        "chorus": [  # Way hay and up she ri-ses
            [("A4", 1), ("A4", 1), ("A4", .5), ("D4", .5), ("F4", .5), ("A4", .5)],
            [("G4", 1), ("G4", 1), ("G4", .5), ("C4", .5), ("E4", .5), ("G4", .5)],
            [("A4", 1), ("A4", 1), ("A4", .5), ("B4", .5), ("C5", .5), ("D5", .5)],
        ],
        "hub": [  # Ear-ly in the mor-ning
            [("C5", .5), ("A4", .5), ("G4", .5), ("E4", .5), ("D4", 1), ("D4", 1)],
        ],
    }
    # 伴奏の根音(行ごと)。1回目 D、2回目 C、3回目 D、hub は C → D
    BASS = {"verse": ["D3", "C3", "D3"], "chorus": ["D3", "C3", "D3"], "hub": ["D3"]}
    for _t in ("sailor", "longboat", "thats", "shave"):
        BASS[_t] = BASS["verse"]

    # 歌声(VOICEVOX)。VOCALS にある tune の状態は、合成の代わりに wav から行を切り出して鳴らす(いまは全部の状態)
    # wav の中身: 32拍のループ。前半16拍 = 音頭取り(1行4拍 ×3 + Early in the morning)、後半16拍 = 大勢が同じ節で応える
    # (wav, 何行目から)。1・6・hub は day67 の録音、3・4・5 は tools/gen_lines.py で作ったもの
    SINGER = "青山龍星"  # 音頭取りの声。ほか 玄野武宏 / 麒ヶ島宗麟 / 剣崎雌雄、"crowd" で大勢(後半を使う)
    # 乗客で歌い手が増えるとき、重なっていく順(先頭は SINGER)。最大5人
    VOICES = ["青山龍星", "玄野武宏", "麒ヶ島宗麟", "剣崎雌雄", "crowd"]
    VOCALS = {
        "sailor": ("from67/vocal/en/{who}_stomp.wav", 0),  # 状態1
        "hub": ("from67/vocal/en/{who}_stomp.wav", 3),  # 状態2 = 4行目の Early in the morning
        "chorus": ("vocal/wayhay_{who}.wav", 0),  # 状態3
        "thats": ("vocal/thats_{who}.wav", 0),  # 状態4
        "shave": ("vocal/shave_{who}.wav", 0),  # 状態5
        "longboat": ("from67/vocal/en/verses/longboat_{who}.wav", 0),  # 状態6
    }
    VOCAL_GAIN = 4.0  # 合成の音量に揃える倍率(歌は息継ぎで隙間があるので、RMS を揃えると大きめになる)
    return BASS, KEY, SINGER, TEMPO, TUNES, VOCALS, VOCAL_GAIN, VOICES


@app.cell
def _(BASS, KEY, SINGER, TEMPO, TUNES, VOCALS, VOCAL_GAIN, VOICES, mo, 音色):
    import wave

    import band  # 楽団の合成(楽器・重なり方の定義は band.py の上)
    from functools import lru_cache

    import numpy as np

    RATE = 22050
    _semi = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    _声の順 = [SINGER] + [w for w in VOICES if w != SINGER]

    def hz(name):
        return 440.0 * 2 ** ((_semi[name[0]] + 12 * (int(name[1]) - 4) + KEY) / 12)

    def tone(f, sec, amps):
        # 倍音を足した音(手回しオルガン風)。頭は速く立ち上がり、尻は少し減衰
        t = np.arange(round(RATE * sec)) / RATE
        w = sum(a * np.sin(2 * np.pi * f * (k + 1) * t) for k, a in enumerate(amps))
        env = np.minimum(1, t / 0.01) * np.exp(-1.5 * t) * np.minimum(1, (sec - t) / 0.03)
        return w * env

    def bass_audio(kind, k, n):
        b = tone(hz(BASS[kind][k % len(BASS[kind])]), n / RATE, [1, .3])[:n]
        return 0.6 * np.pad(b, (0, n - len(b)))

    def 長さ(kind, k):
        # 1行の秒数(サンプル単位で鳴らす音と一致させる)。歌声は1行4拍
        beat = 60 / TEMPO
        if kind in VOCALS:
            return round(4 * beat * RATE) / RATE
        return sum(round(RATE * d * beat) for _, d in TUNES[kind][k % len(TUNES[kind])]) / RATE

    def line_audio(kind, k):
        notes = TUNES[kind][k % len(TUNES[kind])]
        beat = 60 / TEMPO
        mel = np.concatenate([tone(hz(n), d * beat, [1, .5, .3, .15]) for n, d in notes])
        return mel + bass_audio(kind, k, len(mel))

    @lru_cache(maxsize=None)
    def load_wav(path):
        # 44.1kHz の16bitモノラルを読み、隣り合う2つを平均して RATE(22.05kHz)に落とす
        with wave.open(path) as w:
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float64) / 32768
        return (x[0::2] + x[1::2])[: len(x) // 2] / 2

    _PRE = 0.04  # 行の頭の子音が拍より少し前に出ているので、その分だけ手前から切る(秒)

    def voice_audio(kind, k, who):
        # wav の (first + k) 行目を4拍ぶん切り出す。大勢なら後半16拍から
        path, first = VOCALS[kind]
        x = load_wav(str(mo.notebook_dir() / path.format(who=who)))
        beat = 60 / TEMPO
        n = round(4 * beat * RATE)
        start = round(((16 if who == "crowd" else 0) + 4 * (first + k % 3)) * beat * RATE - _PRE * RATE)
        return np.take(x, np.arange(start, start + n), mode="wrap")  # 1行目の手前はループの末尾に回り込んでいる

    def vocal_audio(kind, k, 人数=1):
        # 歌い手を人数ぶん重ねる。人が増えると少しずつ大きくなる(人数の 0.6 乗)
        who = _声の順[: max(1, min(人数, len(_声の順)))]
        voice = sum(voice_audio(kind, k, w) for w in who) / len(who) ** 0.4
        return VOCAL_GAIN * voice + bass_audio(kind, k, len(voice))

    テープ = []  # 再生 した音をここに貯める(ノートブックは音をサーバで鳴らせないので、録って最後にまとめて渡す)

    def 一行(tune, k, 人数, take=0):
        if 音色.value == "楽団":
            n = round(4 * 60 / TEMPO * RATE)
            return band.render_line(tune, k, 人数, TUNES, BASS, hz, TEMPO, RATE, n, take)
        return vocal_audio(tune, k, 人数) if tune in VOCALS else line_audio(tune, k)

    def 再生(tune, k, 歌い手=1):
        # 歌い手 = 人数、または (前, 後, 行の頭から何秒で増えたか)。途中で増えたら 0.25 秒で混ぜ替える
        take = len(テープ) % 3  # 楽団は同じ行でも3通りの揺れを順に使う(繰り返し疲れを減らす)
        if isinstance(歌い手, tuple):
            前, 後, at = 歌い手
            a, b = 一行(tune, k, 前, take), 一行(tune, k, 後, take)
            w = np.clip((np.arange(len(a)) / RATE - at) / 0.25, 0, 1)
            テープ.append(a * (1 - w) + b * w)
        else:
            テープ.append(一行(tune, k, 歌い手, take))
    return RATE, np, テープ, 再生, 長さ


if __name__ == "__main__":
    app.run()
