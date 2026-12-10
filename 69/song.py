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
    # 中身は別ファイル: 数値と文言 defs.py / 状態機械 machine.py / 音 sound.py・band.py / 図 board.py / 再生器 player.py
    import random

    from axes import 三つの軸
    from board import いまを見る, 板
    from defs import MAX_STEPS, WEIGHTS, 例の台本, 出来事, 天気, 天気_初め, 天気の楽器, 応えの節, 拍の窓, 声_上限
    from machine import Machine, make_song
    from player import Player  # anywidget。鳴らしながら、いま何歩目の何回目か・何秒かを返す
    from sound import RATE, 録音, 長さ
    return MAX_STEPS, Machine, Player, RATE, WEIGHTS, make_song, random, いまを見る, 例の台本, 出来事, 天気, 天気_初め, 天気の楽器, 応えの節, 拍の窓, 声_上限, 三つの軸, 板, 録音, 長さ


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
        options={
            "楽団 + 作業中は応えだけ歌う": "応え",
            "楽団 + 作業中は全部歌う(呼びかけは音頭取り)": "全部",
            "歌声だけ(前の形。天気・作業は効かない)": "歌声",
        },
        value="楽団 + 作業中は応えだけ歌う",
        label="音色",
        inline=True,
    )
    楽団 = mo.ui.radio(
        options={"海(手風琴・弓・笛)": "海", "ケルト(ホイッスル・フィドル・パイプス・ハープ・ブズーキ・ボーラン)": "ケルト"},
        value="海(手風琴・弓・笛)",
        label="楽団",
        inline=True,
    )
    mo.vstack([mo.hstack([mode, seed], justify="start", gap=2), 区切り, 楽団, 音色])
    return mode, seed, 区切り, 楽団, 音色


@app.cell(hide_code=True)
def _(Player, RATE, get_再開, marks, mo, song, ticks, total):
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
    _押した = list(player.value.get("presses", []))  # 再生器で鳴らしながら押した時刻(前の「引く」は置き換える)
    _台本 = "、".join(f"{n} {t:.1f}秒" for n, t in get_台本()) or "(なし)"
    mo.vstack(
        [
            mo.md("**出来事**(再生を止めた位置に入る)"),
            mo.hstack(_ボタン, justify="start"),
            mo.hstack(
                [
                    mo.ui.button(label="全部消す", on_click=台本を(lambda ev: [])),
                    mo.ui.button(label="例に戻す", on_click=台本を(lambda ev: list(例の台本))),
                    mo.ui.button(
                        label=f"押した「引く」{len(_押した)} 回を台本に入れる",
                        disabled=not _押した,
                        on_click=台本を(lambda ev: sorted([e for e in ev if e[0] != "引く"] + [("引く", t) for t in _押した], key=lambda e: e[1])),
                    ),
                    mo.md(f"台本: {_台本}"),
                ],
                justify="start",
            ),
        ]
    )
    return



@app.cell(hide_code=True)
def _(cut, full_log, mo, mode, player, total, いまを見る, 出来事ログ, 区切り, 板):
    _様 = いまを見る(full_log, 出来事ログ, player.value["t"], player.value["pos"], mode.value == "サイコロ", 区切り.value, cut, total)
    _html, _表 = 板(_様)
    mo.vstack([mo.Html(_html), mo.ui.table(_表, selection=None, label="出来事の記録(命令 → 実行)")])
    return


@app.cell(hide_code=True)
def _(full_log, mo, player, 三つの軸, 出来事ログ, 天気, 天気の楽器, 音色):
    mo.Html(三つの軸(full_log, 出来事ログ, player.value["t"], 天気, 天気の楽器, 音色.value))
    return


@app.cell
def _(MAX_STEPS, Machine, WEIGHTS, get_台本, make_song, mode, random, seed, 出来事, 区切り, 天気, 天気_初め, 応えの節, 拍の窓, 声_上限, 録音, 長さ, 楽団, 音色):
    # 台本どおりに最後まで走らせる。各行の sing が 再生 を呼ぶので、回し終えるとテープに全曲が入っている
    _rec = 録音(音色.value, 楽団.value)
    _weights = dict(WEIGHTS) if mode.value == "サイコロ" else None
    _m = Machine(make_song(_weights, random.Random(seed.value)), get_台本(), 出来事, 区切り.value, 長さ, MAX_STEPS, _rec.再生,
                 天気=天気_初め, 天気_上限=len(天気) - 1, 応え=応えの節, 窓=拍の窓, 声_上限=声_上限)
    while _m.step():
        pass
    cut = _m.cut  # 上限で打ち切ったか
    full_log = _m.log
    出来事ログ = _m.記録
    total = full_log[-1]["歩"] + 1
    song = _rec.曲()
    # 再生器が再生位置 → [歩, 何回目] を引く表と、図を描き直したい時刻(出来事の命令・実行)
    marks = [[e["歩"], e["k"], e["始"]] for e in full_log]
    ticks = sorted({e["命令"] for e in 出来事ログ} | {e["実行"] for e in 出来事ログ if e["実行"] is not None})
    return cut, full_log, marks, song, ticks, total, 出来事ログ


if __name__ == "__main__":
    app.run()
