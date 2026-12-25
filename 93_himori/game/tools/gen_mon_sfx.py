"""day93 モンスター・罠・薪・パーティの音 -> ../assets/sfx/mon_*.wav(26 個)。
  cd 70_hundred_challenge/93_himori/game/tools && uv run --no-project --with numpy --with scipy gen_mon_sfx.py
synthlib(asset1204/tools)を import して使う。gen_sfx.py・gen_wolf_sfx.py は import しない(狼の音を作り直さない)。
乱数は固定の種(焼き直しても同じ音)。聞けないので、末尾で長さ・ピーク・無音・クリップ・ループの継ぎ目を数値で検査して表示する。
声の作り: 高さの曲線 → のこぎり波 → フォルマント(帯域フィルタ 2 つ)+ 息。狼 (gen_wolf_sfx.py) の voice を写して使う。
"""
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ASSET1204_TOOLS = HERE.parents[2] / "asset1204" / "tools"  # 93_himori/game/tools -> 70_hundred_challenge/asset1204/tools
sys.path.insert(0, str(ASSET1204_TOOLS))
from synthlib import *  # noqa
from synthlib import SR, T

OUT = HERE.parent / "assets" / "sfx"


def R(seed):
    return np.random.default_rng(seed)


# ---------- 共通の部品 ----------
def contour(pts, d, smooth=0.03):
    t = np.linspace(0, 1, int(SR * d))
    xs, ys = zip(*pts)
    f = np.interp(t, xs, np.log(ys))
    k = max(1, int(SR * smooth))
    f = np.convolve(np.pad(f, k, mode="edge"), np.ones(2 * k + 1) / (2 * k + 1), "valid")
    return np.exp(f)


def voice(f, vib_depth=0.012, vib_rate=5.2, breath=0.05, formants=((520, 1.0), (1050, 0.5)), jitter=0.004, seed=1, core=0.25):
    """狼の voice の写し。f=高さの曲線(Hz の配列)"""
    r = R(seed)
    n = len(f)
    t = np.arange(n) / SR
    grow = np.clip(t / max(t[-1], 1e-6) * 2.2, 0, 1)
    slow = np.convolve(r.normal(0, 1, n), np.ones(int(SR * 0.06)) / (SR * 0.06), "same") * 8
    fr = f * (1 + vib_depth * grow * np.sin(2 * np.pi * vib_rate * t) + jitter * slow)
    ph = np.cumsum(fr) / SR
    src = 0.7 * (2 * (ph % 1) - 1) + 0.3 * np.sin(2 * np.pi * ph)
    out = np.zeros(n)
    for fc, g in formants:
        out += g * flt(src, fc * 0.75, fc * 1.3, 2)
    out += core * flt(src, hi=300, o=1)
    out += breath * flt(r.uniform(-1, 1, n), 900, 4200, 2) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.7 * t + 1))
    return out


def shape(n, a=0.1, r=0.3, pa=1.5, pr=1.2):
    """立ち上がり a・消え際 r(全体に対する割合)の形"""
    k = np.linspace(0, 1, n)
    return np.minimum(1, k / max(a, 1e-6)) ** pa * np.minimum(1, (1 - k) / max(r, 1e-6)) ** pr


def bloop(f0, f1, d, tau=0.08, g=1.0):
    """泡・ぬめりのぷくっ: 速く滑る正弦波"""
    return dec(osc(f0, d, "sine", to=f1, curve=0.6), tau, a=0.004) * g


def crackles(d, rate, seed, lo=1500, hi=7000, tau=0.006, decay=0.0):
    """ぱちぱち: ランダムな時刻の短いノイズ粒"""
    r = R(seed)
    n = int(SR * d)
    o = np.zeros(n)
    cnt = int(d * rate)
    for _ in range(cnt):
        i = int(r.uniform(0, 0.97) * n)
        L = int(SR * r.uniform(0.004, 0.02))
        seg = flt(r.uniform(-1, 1, L + 64), lo * r.uniform(0.7, 1.4), hi) [64:64 + L] * np.exp(-np.arange(L) / (SR * tau))
        amp = r.uniform(0.2, 1.0) * np.exp(-decay * i / n)
        o[i:i + L] += seg[: n - i] * amp if i + L > n else seg * amp
    return o


def lowpass_noise(d, hi, seed):
    return flt(R(seed).uniform(-1, 1, int(SR * d)), hi=hi, o=2)


# ---------- スライム ----------
def slime_move():
    """ぬちゃ: 低い泡が 2 つ(ぬ・ちゃ)+ 粘る湿ったノイズ"""
    r = R(1)
    wet = flt(r.uniform(-1, 1, int(SR * 0.4)), 300, 1600, 2) * shape(int(SR * 0.4), 0.25, 0.5) * (0.6 + 0.4 * np.sin(2 * np.pi * 28 * T(0.4)))
    return mix((0.0, bloop(140, 260, 0.2, 0.09), 0.9), (0.14, bloop(300, 120, 0.22, 0.1), 0.8), (0.02, wet, 0.5))


def slime_hit():
    """ぷるん: 揺れながら下がる弾み"""
    d = 0.4
    t = T(d)
    f = 260 * np.exp(-t / 0.18) + 110
    ph = np.cumsum(f * (1 + 0.12 * np.sin(2 * np.pi * 24 * t) * np.exp(-t / 0.15))) / SR
    x = np.sin(2 * np.pi * ph) * np.exp(-t / 0.13) * np.minimum(1, t / 0.003)
    pop = flt(R(2).uniform(-1, 1, int(SR * 0.02)), 500, 3000) * np.exp(-T(0.02) / 0.005)
    return mix((0, x, 1.0), (0, pop, 0.5))


def slime_die():
    """ぱしゃっと溶ける: 水が弾けるノイズ + 下がる泡 + 溶けて広がる湿った音"""
    r = R(3)
    splash = flt(r.uniform(-1, 1, int(SR * 0.18)), 700, 5500, 2) * np.exp(-T(0.18) / 0.05)
    melt = flt(r.uniform(-1, 1, int(SR * 0.7)), 200, 1400, 2) * shape(int(SR * 0.7), 0.05, 0.9, 0.7, 1.6) * (0.6 + 0.4 * np.sin(2 * np.pi * 19 * T(0.7)))
    parts = [(0, splash, 1.0), (0.05, melt, 0.6)]
    for k, (st, f0) in enumerate([(0.08, 420), (0.2, 330), (0.33, 250), (0.46, 180)]):
        parts.append((st, bloop(f0, f0 * 0.5, 0.14, 0.06), 0.55 - k * 0.08))
    return mix(*parts)


# ---------- コウモリ ----------
def bat_flap_loop():
    """羽ばたき(ループ 1 秒): 皮の羽がはたはた。5 回/秒。各回が 1/5 秒に収まり、継ぎ目は無音に近い"""
    n = SR
    o = np.zeros(n)
    r = R(10)
    for k in range(5):
        L = int(SR * 0.15)
        t = np.arange(L) / SR
        e = np.sin(np.pi * np.arange(L) / L) ** 2
        air = flt(r.uniform(-1, 1, L + 64), 350 + 40 * k, 2400 + 150 * (k % 2), 2)[64:] * e
        body = np.sin(2 * np.pi * (150 - 30 * t / 0.15) * t) * e * 0.35
        i = int(k * SR / 5)
        o[i:i + L] += (air + body) * (0.85 + 0.15 * (k % 2))
    return o


def bat_screech():
    """キィ: 高い鋭い声、細かく震える。2 声"""
    def one(d, f0, f1, seed):
        f = contour([(0, f0), (0.25, f1), (1.0, f1 * 0.85)], d)
        x = voice(f, vib_depth=0.04, vib_rate=32, breath=0.05, formants=((3200, 1.0), (5200, 0.5)), seed=seed, core=0.0)
        return x * shape(len(x), 0.05, 0.4, 1.0, 1.0)
    return mix((0, one(0.28, 3100, 4800, 11), 1.0), (0.22, one(0.22, 3600, 5400, 12), 0.8))


def bat_die():
    """キー…と力なく落ちる + ぱさっ"""
    d = 0.55
    f = contour([(0, 4200), (0.15, 4600), (1.0, 700)], d)
    x = voice(f, vib_depth=0.05, vib_rate=26, breath=0.1, formants=((2800, 1.0), (4800, 0.4)), seed=13, core=0.0)
    x *= shape(len(x), 0.04, 0.5, 1.0, 1.3)
    flop = flt(R(14).uniform(-1, 1, int(SR * 0.12)), 200, 1500, 2) * np.exp(-T(0.12) / 0.03)
    thud = osc(110, 0.12, "sine", to=55) * np.exp(-T(0.12) / 0.04)
    return mix((0, x, 0.8), (0.5, flop, 0.7), (0.5, thud, 0.7))


# ---------- ゴブリン ----------
def goblin_grunt():
    """ぐぬ: 低くこもる、鼻にかかる 2 音"""
    f = contour([(0, 150), (0.4, 125), (0.55, 140), (1.0, 95)], 0.38)
    x = voice(f, vib_depth=0.01, breath=0.1, formants=((420, 1.0), (850, 0.5)), jitter=0.012, seed=20)
    x = flt(x, hi=3000, o=2)
    x *= shape(len(x), 0.12, 0.35, 1.0, 1.0) * (1 - 0.5 * np.exp(-((np.linspace(0, 1, len(x)) - 0.48) / 0.05) ** 2))
    return reverb(x, R(21), d=0.25, w=0.08)


def goblin_laugh():
    """ひひひ: 「い」の母音(高いフォルマント)で短く 4 回、少しずつ低く"""
    parts = []
    for k in range(4):
        d = 0.11
        f = contour([(0, 420 - 18 * k), (0.5, 520 - 20 * k), (1.0, 440 - 20 * k)], d)
        x = voice(f, vib_depth=0.02, breath=0.3, formants=((320, 1.0), (2300, 0.8)), seed=30 + k, core=0.05)
        x *= shape(len(x), 0.15, 0.5, 1.0, 1.0)
        parts.append((k * 0.15, x, 1.0 - 0.08 * k))
    return reverb(mix(*parts), R(34), d=0.3, w=0.1)


def goblin_stab():
    """突き: ヒュッと風を切り、ドスッと当たる"""
    r = R(40)
    L = int(SR * 0.14)
    sw = flt(r.uniform(-1, 1, L + 64), 900, 5000, 2)[64:] * np.sin(np.pi * np.linspace(0, 1, L) ** 0.7) ** 2
    thud = osc(130, 0.16, "sine", to=60) * np.exp(-T(0.16) / 0.05)
    tick = flt(r.uniform(-1, 1, int(SR * 0.03)), 1800, 7000, 2) * np.exp(-T(0.03) / 0.007)
    return mix((0, sw, 0.8), (0.11, thud, 1.0), (0.11, tick, 0.7))


def goblin_die():
    """やられ声: 「ぎゃあ」と上ずってから下へ崩れ、倒れる音"""
    d = 0.8
    f = contour([(0, 200), (0.1, 330), (0.3, 290), (1.0, 70)], d)
    x = voice(f, vib_depth=0.03, vib_rate=8, breath=0.2, formants=((600, 1.0), (1150, 0.6)), jitter=0.01, seed=50)
    x *= shape(len(x), 0.04, 0.45, 1.0, 1.1)
    fall = flt(R(51).uniform(-1, 1, int(SR * 0.15)), 150, 1200, 2) * np.exp(-T(0.15) / 0.05)
    thud = osc(100, 0.2, "sine", to=45) * np.exp(-T(0.2) / 0.06)
    return mix((0, x, 1.0), (0.7, fall, 0.5), (0.7, thud, 0.7))


# ---------- 水の精 ----------
def spirit_voice():
    """ふわふわした声: 澄んだ高めの声が揺れ、残響に溶ける"""
    d = 1.3
    f = contour([(0, 420), (0.3, 560), (0.55, 500), (1.0, 640)], d, smooth=0.08)
    parts = []
    for k, det in enumerate((1.0, 1.007, 0.994)):
        t = np.arange(len(f)) / SR
        ph = np.cumsum(f * det * (1 + 0.025 * np.sin(2 * np.pi * (4.2 + k * 0.5) * t))) / SR
        x = np.sin(2 * np.pi * ph) + 0.35 * np.sin(4 * np.pi * ph) + 0.12 * np.sin(6 * np.pi * ph)
        parts.append((0, x, 1 / 3))
    x = mix(*parts)
    x += 0.04 * flt(R(60).uniform(-1, 1, len(x)), 1500, 6000, 2)
    x *= shape(len(x), 0.4, 0.5, 1.5, 1.4)
    return reverb(delay(x, 0.17, 0.5, 0.4, 3), R(61), d=1.2, w=0.35)


def spirit_splash():
    """水を浴びせる: ザッと広がるしぶき + 細かい水玉"""
    r = R(70)
    n = int(SR * 0.6)
    sh = flt(r.uniform(-1, 1, n), 1200, 8000, 2) * shape(n, 0.06, 0.8, 0.6, 1.7)
    low = flt(r.uniform(-1, 1, n), 150, 700, 2) * shape(n, 0.1, 0.6, 1.0, 1.5) * 0.5
    parts = [(0, sh, 0.9), (0, low, 0.6)]
    for k in range(9):
        st = 0.08 + k * 0.045 + r.uniform(0, 0.02)
        f0 = r.uniform(1200, 2600)
        parts.append((st, bloop(f0, f0 * 1.6, 0.06, 0.02), 0.25))
    return mix(*parts)


def spirit_die():
    """弾ける: ぽんと膨らんで、きらきらした水玉になって散る"""
    r = R(80)
    pop = bloop(300, 1800, 0.12, 0.05)
    burst = flt(r.uniform(-1, 1, int(SR * 0.3)), 2000, 9000, 2) * np.exp(-T(0.3) / 0.07)
    parts = [(0, pop, 0.9), (0.06, burst, 0.6)]
    for k, f in enumerate([2093, 1760, 1568, 1319, 1047, 880]):
        parts.append((0.1 + k * 0.07, bell(f, 0.3, 0.12), 0.35 - k * 0.03))
    return reverb(mix(*parts), R(81), d=0.6, w=0.2)


# ---------- トロル ----------
def troll_roar():
    """咆哮 2.5 秒: 低い喉の声が膨らみ、割れながら吠え、うなって消える"""
    d = 2.5
    f = contour([(0, 55), (0.12, 85), (0.35, 120), (0.55, 100), (0.8, 78), (1.0, 52)], d, smooth=0.06)
    n = len(f)
    t = np.arange(n) / SR
    x = voice(f, vib_depth=0.02, vib_rate=4.5, breath=0.3, formants=((380, 1.0), (760, 0.8), (1500, 0.3)), jitter=0.02, seed=90, core=0.5)
    rough = 0.6 + 0.4 * (np.sin(2 * np.pi * 27 * t) > -0.1)  # 喉のガラガラ
    x = np.tanh(2.2 * x * rough)
    x *= shape(n, 0.12, 0.4, 1.3, 1.3)
    x = flt(x, 45, 4500, 2)
    return reverb(x, R(91), d=0.9, w=0.15)


def troll_step():
    """ドスン: 地面が揺れる低音"""
    r = R(100)
    thud = osc(80, 0.45, "sine", to=30, curve=0.5) * np.exp(-T(0.45) / 0.13)
    body = lowpass_noise(0.35, 220, 101) * np.exp(-T(0.35) / 0.07)
    rumble = osc(38, 0.8, "sine") * np.exp(-T(0.8) / 0.25) * (1 + 0.3 * np.sin(2 * np.pi * 9 * T(0.8)))
    grit = flt(r.uniform(-1, 1, int(SR * 0.08)), 600, 3000, 2) * np.exp(-T(0.08) / 0.015)
    x = mix((0, thud, 1.0), (0, body, 1.2), (0.01, rumble, 0.5), (0, grit, 0.3))
    return np.tanh(2.2 * x)  # 歪ませて倍音を足す(小さいスピーカーでも低音の「ドス」が聞こえるように)


def troll_windup():
    """棍棒を振りかぶる: 風が重く立ち上がり、きしむ"""
    d = 0.95
    n = int(SR * d)
    t = np.arange(n) / SR
    r = R(110)
    # 風: 帯域の中心が上がっていく(通過帯をブロックごとに動かす)
    wind = np.zeros(n)
    B = int(SR * 0.05)
    for i in range(0, n, B):
        k = i / n
        c = 180 + 1300 * k ** 1.5
        seg = flt(r.uniform(-1, 1, B + 256), c * 0.6, c * 1.5, 2)[128:128 + B]
        wind[i:i + len(seg)] = seg[: n - i]
    wind *= shape(n, 0.9, 0.08, 1.8, 1.0)
    creak = flt(osc(70, d, "saw", to=95, vib=0.02, vr=11) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t)), 80, 600, 2) * shape(n, 0.6, 0.3, 1.2, 1.0)
    return mix((0, wind, 1.0), (0, creak, 0.5))


def troll_slam():
    """叩きつけ: 重い衝撃(超低音 + 割れる木と地面 + 長い尾)"""
    r = R(120)
    boom = osc(95, 0.7, "sine", to=26, curve=0.45) * np.exp(-T(0.7) / 0.2)
    crack = flt(r.uniform(-1, 1, int(SR * 0.2)), 500, 6000, 2) * np.exp(-T(0.2) / 0.03)
    dirt = lowpass_noise(0.6, 700, 121) * np.exp(-T(0.6) / 0.12)
    rumble = osc(42, 1.3, "sine") * np.exp(-T(1.3) / 0.4) * (1 + 0.4 * np.sin(2 * np.pi * 11 * T(1.3)))
    x = mix((0, boom, 1.2), (0, crack, 0.8), (0, dirt, 1.0), (0.02, rumble, 0.6))
    return np.tanh(2.6 * x)  # 歪ませて倍音を足す(小さいスピーカー対策)


def troll_die():
    """やられ: 長いうめきが低く沈み、巨体が倒れる"""
    d = 1.6
    f = contour([(0, 130), (0.1, 150), (0.5, 90), (1.0, 38)], d, smooth=0.05)
    x = voice(f, vib_depth=0.03, vib_rate=5, breath=0.25, formants=((400, 1.0), (800, 0.7)), jitter=0.02, seed=130, core=0.5)
    t = np.arange(len(x)) / SR
    x = np.tanh(1.8 * x * (0.7 + 0.3 * (np.sin(2 * np.pi * 22 * t) > 0)))
    x *= shape(len(x), 0.05, 0.6, 1.0, 1.2)
    x = flt(x, 40, 3500, 2)
    fall = mix((0, osc(70, 0.6, "sine", to=25, curve=0.5) * np.exp(-T(0.6) / 0.18), 1.2),
               (0, lowpass_noise(0.5, 400, 131) * np.exp(-T(0.5) / 0.1), 1.0))
    return reverb(mix((0, x, 0.8), (1.35, fall, 1.0)), R(132), d=0.9, w=0.12)


# ---------- 罠・薪 ----------
def trap_spike():
    """棘が出る: シュッ + 金属のチン + 地面のコツ"""
    r = R(140)
    sh = flt(r.uniform(-1, 1, int(SR * 0.1)), 2500, 9000, 2) * np.exp(-T(0.1) / 0.025)
    ring = (np.sin(2 * np.pi * 1850 * T(0.35)) + 0.5 * np.sin(2 * np.pi * 3100 * T(0.35))) * np.exp(-T(0.35) / 0.08)
    knock = osc(180, 0.1, "sine", to=90) * np.exp(-T(0.1) / 0.03)
    return mix((0, sh, 0.9), (0.02, ring, 0.35), (0.0, knock, 0.8))


def trap_ward():
    """結界石が光る: 低い「ぼっ」と、澄んだ和音がせり上がってきらめく"""
    parts = [(0, osc(220, 0.5, "sine", to=440) * swell(np.ones(int(SR * 0.5)), 0.5), 0.4)]
    for k, f in enumerate([note("G5"), note("D6"), note("G6"), note("B6")]):
        parts.append((0.08 + k * 0.1, bell(f, 0.8, 0.3, idx=1.2), 0.45 - k * 0.05))
    sh = flt(R(150).uniform(-1, 1, int(SR * 0.7)), 4000, 11000, 2) * swell(np.ones(int(SR * 0.7)), 0.4)
    parts.append((0.1, sh, 0.12))
    return reverb(mix(*parts), R(151), d=0.8, w=0.25)


def wood_throw():
    """薪をくべる: ごとっと置いて、ぱちぱちと火が移る"""
    thunk = mix((0, osc(150, 0.2, "sine", to=70) * np.exp(-T(0.2) / 0.05), 1.0), (0, dec(osc(420, 0.1, "tri"), 0.02), 0.4))
    sc = flt(R(160).uniform(-1, 1, int(SR * 0.12)), 200, 2500, 2) * np.exp(-T(0.12) / 0.03)
    cr = crackles(0.8, 22, 161, decay=1.5)
    return mix((0, thunk, 1.0), (0, sc, 0.4), (0.12, cr, 0.7))


def wood_pick():
    """薪を拾う: 木と木のコツ、乾いた擦れ"""
    r = R(170)
    parts = []
    for st, f, g in [(0.0, 330, 1.0), (0.09, 270, 0.7)]:
        parts.append((st, mix((0, dec(osc(f, 0.12, "tri"), 0.025), 1.0), (0, dec(flt(r.uniform(-1, 1, int(SR * 0.05)), 1500, 6000), 0.008), 0.5)), g))
    rub = flt(r.uniform(-1, 1, int(SR * 0.22)), 600, 4000, 2) * shape(int(SR * 0.22), 0.3, 0.6, 1.0, 1.0)
    parts.append((0.02, rub, 0.35))
    return mix(*parts)


def fire_flare():
    """薪を入れて火が一気に上がる: ぼっ(低)+ ごうっと伸び上がる炎 + ぱちぱち"""
    d = 1.2
    n = int(SR * d)
    r = R(180)
    roar = np.zeros(n)
    B = int(SR * 0.04)
    for i in range(0, n, B):
        k = i / n
        c = 300 + 1500 * np.sin(np.pi * min(1, k * 1.4)) ** 1.5
        seg = flt(r.uniform(-1, 1, B + 256), c * 0.4, c * 1.8, 2)[128:128 + B]
        roar[i:i + len(seg)] = seg[: n - i]
    roar *= shape(n, 0.15, 0.8, 0.8, 1.6)
    whump = osc(95, 0.4, "sine", to=45) * np.exp(-T(0.4) / 0.1)
    return mix((0, roar, 1.0), (0, whump, 0.9), (0.1, crackles(1.0, 30, 181, decay=1.2), 0.7))


# ---------- パーティ ----------
def party_swap():
    """勇者 ↔ 魔法使い: 風の切り替えと、上がる 2 音"""
    sw = flt(R(190).uniform(-1, 1, int(SR * 0.2)), 800, 6000, 2) * np.sin(np.pi * np.linspace(0, 1, int(SR * 0.2))) ** 2
    return mix((0, sw, 0.45), (0.03, dec(osc(note("E5"), 0.2, "tri"), 0.06), 0.6), (0.12, dec(osc(note("B5"), 0.3, "tri"), 0.09), 0.6),
               (0.12, bell(note("B6"), 0.3, 0.1, idx=1.0), 0.2))


def party_down():
    """倒れる: 下がる音 + ばたっ"""
    fall = dec(osc(note("G4"), 0.7, "tri", to=note("C3"), curve=0.7), 0.3, a=0.01)
    thud = osc(100, 0.25, "sine", to=45) * np.exp(-T(0.25) / 0.07)
    cl = flt(R(200).uniform(-1, 1, int(SR * 0.1)), 300, 2500, 2) * np.exp(-T(0.1) / 0.03)
    return mix((0, fall, 0.7), (0.5, thud, 1.0), (0.5, cl, 0.5))


def party_revive():
    """立ち上がる: 低い鼓動 → 上がる 4 音のきらめき"""
    parts = [(0, osc(90, 0.15, "sine", to=60) * np.exp(-T(0.15) / 0.05), 0.9), (0.2, osc(100, 0.15, "sine", to=65) * np.exp(-T(0.15) / 0.05), 0.9)]
    for k, nm in enumerate(["C5", "E5", "G5", "C6"]):
        parts.append((0.4 + k * 0.1, bell(note(nm), 0.8, 0.28, idx=1.4), 0.5))
    parts.append((0.4, flt(R(210).uniform(-1, 1, int(SR * 0.7)), 5000, 12000, 2) * swell(np.ones(int(SR * 0.7)), 0.3), 0.12))
    return reverb(mix(*parts), R(211), d=0.7, w=0.2)


SFX = [
    # (名前, 関数, ピーク, 尾を切るフェード ms, ループ秒 or None)
    ("mon_slime_move", slime_move, 0.8, 15, None),
    ("mon_slime_hit", slime_hit, 0.8, 15, None),
    ("mon_slime_die", slime_die, 0.8, 20, None),
    ("mon_bat_flap_loop", bat_flap_loop, 0.5, 0, 1.0),
    ("mon_bat_screech", bat_screech, 0.7, 15, None),
    ("mon_bat_die", bat_die, 0.7, 15, None),
    ("mon_goblin_grunt", goblin_grunt, 0.8, 15, None),
    ("mon_goblin_laugh", goblin_laugh, 0.75, 15, None),
    ("mon_goblin_stab", goblin_stab, 0.8, 10, None),
    ("mon_goblin_die", goblin_die, 0.8, 20, None),
    ("mon_spirit_voice", spirit_voice, 0.7, 40, None),
    ("mon_spirit_splash", spirit_splash, 0.8, 20, None),
    ("mon_spirit_die", spirit_die, 0.75, 30, None),
    ("mon_troll_roar", troll_roar, 0.8, 40, None),
    ("mon_troll_step", troll_step, 0.8, 30, None),
    ("mon_troll_windup", troll_windup, 0.75, 10, None),
    ("mon_troll_slam", troll_slam, 0.8, 40, None),
    ("mon_troll_die", troll_die, 0.8, 40, None),
    ("mon_trap_spike", trap_spike, 0.8, 15, None),
    ("mon_trap_ward", trap_ward, 0.7, 40, None),
    ("mon_wood_throw", wood_throw, 0.75, 20, None),
    ("mon_wood_pick", wood_pick, 0.7, 15, None),
    ("mon_fire_flare", fire_flare, 0.8, 30, None),
    ("mon_party_swap", party_swap, 0.7, 15, None),
    ("mon_party_down", party_down, 0.75, 20, None),
    ("mon_party_revive", party_revive, 0.7, 40, None),
]


def longest_internal_silence(x, thr=0.004):
    """先頭・末尾を除いた、音の途中の最長の無音(秒)"""
    loud = np.nonzero(np.abs(x) > thr)[0]
    if len(loud) < 2:
        return 0.0
    return float(np.diff(loud).max() / SR)


def main():
    rows = []
    for name, fn, peak, fade, loop in SFX:
        x = np.asarray(fn(), float)
        if loop:
            L = int(SR * loop)
            x = x[:L] if len(x) >= L else np.pad(x, (0, L - len(x)))
        x = normalize(x, peak)
        if not loop:  # 残響の尾の無音を切る(0.004 を下回ったあと 0.1 秒だけ残す)。頭は短くフェードイン
            loud = np.nonzero(np.abs(x) > 0.004)[0]
            x = x[: min(len(x), loud[-1] + int(SR * 0.1))]
            x[:48] *= np.linspace(0, 1, 48)
        write_wav(OUT / f"{name}.wav", x, fade_ms=fade)
        print(report(x, name), f"途中の最長無音 {longest_internal_silence(x):.2f}s")
        rows.append(name)
    print(f"{len(rows)} 個を {OUT} に書いた")


if __name__ == "__main__":
    main()
