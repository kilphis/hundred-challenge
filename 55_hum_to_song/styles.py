"""曲調の定義。1つの Style が1つの曲調。増やすときは STYLES に1組コピーして書き換える。

型は 1マス = 16分音符、16マスで1小節。16の倍数なら何小節ぶんでも書ける(最後の小節だけ変える、など)。
  ドラム  x 鳴らす / . 休み
  ベース  x ルート / 5 五度 / 8 1オクターブ上 / - のばす / . 休み
  コード  x 全部の音 / 1 2 3 下から1音ずつ / 4 いちばん下の1オクターブ上 / - のばす / . 休み
  (2音のコードは 3 がいちばん下の1オクターブ上)
"""
from dataclasses import dataclass


@dataclass
class Tone:
    partials: tuple          # 倍音の強さ(1倍, 2倍, 3倍…)。多いほど明るい音
    adsr: tuple              # 立ち上がり, 減衰, 持続の高さ, 余韻(秒)
    gain: float
    gm: int                  # MIDI の楽器番号(General MIDI, 0始まり)
    vib: tuple = None        # 揺れ(Hz, 半音)
    detune: tuple = (1.0,)   # 少しずらして重ねると厚くなる
    bend: tuple = None       # 出だしのしゃくり(何半音下から, 何秒で戻る)
    click: float = 0.0       # 撥・爪が当たる「カッ」の強さ
    breath: float = 0.0      # 息の音の強さ


@dataclass
class Style:
    label: str
    drums: dict
    bass: str
    comp: str                # コードの刻み
    melody_tone: Tone
    chord_tone: Tone
    bass_tone: Tone
    vol: dict
    echo: tuple = None       # やまびこ(何マス後, 返りの強さ)。メロディとコードにかかる
    # 以下は音階を差し替える曲調だけ。None なら鼻歌の長調・短調のまま
    scale: tuple = None      # 音階(中心からの半音)
    scale_from: dict = None  # 音階の中心 = 鼻歌の主音 + 何半音か(長調/短調ごと)
    chords: list = None      # コード候補(中心からの半音, 種類, 名前, 好まれやすさ)。種類は arrange.QUALITY
    moves: dict = None       # 続きやすい進行
    melody_shift: int = 0    # メロディを鳴らすときに上げる半音(絵と JSON は鼻歌の高さのまま)


def saw(n, falloff=1.0):
    return tuple(1 / k ** falloff for k in range(1, n + 1))


STYLES = {
    "standard": Style(
        label="標準",
        drums={"kick":  "x.......x.x.....",
               "snare": "....x.......x...",
               "hat":   "x.x.x.x.x.x.x.x."},
        bass="x-----x-x---x-5-",
        comp="x---------------",
        melody_tone=Tone(saw(10), (0.012, 0.08, 0.7, 0.09), 0.3, gm=80, vib=(5.0, 0.12)),
        chord_tone=Tone(saw(6, 2.0), (0.06, 0.3, 0.6, 0.25), 0.2, gm=89, detune=(0.997, 1.003)),
        bass_tone=Tone(saw(4, 1.5), (0.005, 0.35, 0.0, 0.05), 0.6, gm=33),
        vol={"melody": 0.55, "chord": 0.16, "bass": 0.45, "kick": 0.9, "snare": 0.35, "hat": 0.10},
    ),
    "dance": Style(               # 4つ打ち。ベースは裏拍、コードは食い気味に刻む
        label="ダンス",
        drums={"kick": "x...x...x...x...",
               "clap": "....x.......x..." * 3 + "....x.......x.xx",
               "open": "..x...x...x...x.",
               "hat":  "xx.xxx.xxx.xxx.x"},
        bass="..x-..x-..x-..8-",
        comp="x-.x-.x-.x-.x-x-",
        melody_tone=Tone(saw(14, 0.9), (0.005, 0.12, 0.6, 0.08), 0.26, gm=81, detune=(0.996, 1.004)),
        chord_tone=Tone(saw(10, 1.2), (0.005, 0.15, 0.4, 0.08), 0.2, gm=90, detune=(0.994, 1.006)),
        bass_tone=Tone(saw(8, 1.1), (0.004, 0.25, 0.3, 0.04), 0.5, gm=38),
        vol={"melody": 0.45, "chord": 0.20, "bass": 0.45, "kick": 1.0, "clap": 0.35, "open": 0.14, "hat": 0.07},
        echo=(3, 0.25),
    ),
    "reggae": Style(              # 裏拍だけ短く刻むオルガンと、3拍目に落とすドラム
        label="レゲエ",
        drums={"kick": "........x.......",
               "rim":  "........x......." * 3 + "........x..x..x.",
               "hat":  "x.x.x.x.x.x.x.x."},
        bass="x--.x-..x--.5-x-",
        comp="..x...x...x...x.",
        melody_tone=Tone((1, 0.0, 0.33, 0.0, 0.2, 0.0, 0.1), (0.02, 0.1, 0.8, 0.08), 0.4, gm=22, vib=(5.5, 0.15)),
        chord_tone=Tone((1, 0.8, 0.5, 0.3, 0.0, 0.2), (0.004, 0.2, 0.7, 0.05), 0.25, gm=16),
        bass_tone=Tone((1, 0.25), (0.01, 0.6, 0.5, 0.06), 0.8, gm=32),
        vol={"melody": 0.45, "chord": 0.30, "bass": 0.60, "kick": 0.9, "rim": 0.35, "hat": 0.08},
        echo=(6, 0.3),
    ),
    "ballad": Style(              # コードを1音ずつほどいて弾く。ドラムは控えめ
        label="バラード",
        drums={"kick": "x.........x.....",
               "rim":  "........x.......",
               "hat":  "....x.......x..."},
        bass="x-------5-------",
        comp="1-2-3-4-3-2-3-2-",
        melody_tone=Tone((1, 0.4, 0.15, 0.06), (0.03, 0.3, 0.75, 0.25), 0.45, gm=73, vib=(4.5, 0.15)),
        chord_tone=Tone((1, 0.35, 0.12, 0.08, 0.03), (0.004, 0.7, 0.1, 0.6), 0.4, gm=4),
        bass_tone=Tone((1, 0.3, 0.1), (0.02, 0.9, 0.3, 0.15), 0.6, gm=32),
        vol={"melody": 0.50, "chord": 0.32, "bass": 0.38, "kick": 0.45, "rim": 0.16, "hat": 0.05},
        echo=(4, 0.3),
    ),
    "kabuki": Style(              # 都節音階に揃え直す。笛・三味線・鳴り物
        label="歌舞伎",
        drums={"odaiko":   "x.....x.........",
               "kan":      "........x.......",
               "tsuzumi":  "....x.....x.x...",
               "shime":    "x.x.x.x.x.x.xxx.",
               "hyoshigi": "." * 56 + "x...x.x."},          # 4小節ごとに拍子木
        bass="x-------5-------",
        comp="x-..1.3.2-..3.1.",
        # 笛: 倍音が少なく息が多い。出だしを下からしゃくり、深くゆっくり揺らす
        melody_tone=Tone((1, 0.22, 0.1, 0.04), (0.04, 0.3, 0.8, 0.18), 0.42, gm=77,
                         vib=(5.0, 0.3), bend=(1.0, 0.07), breath=0.5),
        # 三味線: 倍音が多くすぐ消える。撥の当たり + さわりのうなり
        chord_tone=Tone(saw(18, 0.7), (0.002, 0.16, 0.0, 0.12), 0.25, gm=106,
                        detune=(0.996, 1.004), click=0.6),
        # 太棹の低い三味線
        bass_tone=Tone(saw(10, 0.9), (0.002, 0.35, 0.0, 0.15), 0.5, gm=106, click=0.4),
        vol={"melody": 0.55, "chord": 0.30, "bass": 0.30, "odaiko": 1.0, "kan": 0.45,
             "tsuzumi": 0.55, "shime": 0.18, "hyoshigi": 0.6},
        echo=(6, 0.22),
        # 都節: 長調なら主音の長3度上、短調なら5度上を中心にすると、鼻歌の音をいちばん多く残せる
        scale=(0, 1, 5, 7, 8),
        scale_from={"major": 4, "minor": 7},
        chords=[(0, "5th", "一", 1.0), (0, "4th", "一'", 0.8), (5, "5th", "四", 0.7),
                (7, "4th", "五", 0.7), (8, "4th", "六", 0.6), (1, "5th", "二", 0.5)],
        moves={("五", "一"): 0.4, ("二", "一"): 0.5, ("四", "一"): 0.3},
        melody_shift=12,
    ),
}
