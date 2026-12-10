# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "scipy"]
# ///
"""効果音を合成して sfx/ に WAV(16bit・モノラル・44100Hz)で書き出す。  uv run tools/gen_sfx.py [名前の一部]"""
import sys, wave
from pathlib import Path
import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "sfx"
R = np.random.default_rng(1204)
T = lambda d: np.arange(int(SR * d)) / SR


def osc(f, d, kind="sine", to=None, vib=0.0, vr=6, curve=1.0):
    """f から to まで滑らせた波。kind: sine / sq / saw / tri"""
    t = T(d)
    fr = f * ((to or f) / f) ** ((t / d) ** curve) * (1 + vib * np.sin(2 * np.pi * vr * t))
    p = np.cumsum(fr) / SR
    s = np.sin(2 * np.pi * p)
    return {"sine": s, "sq": np.tanh(4 * s), "saw": 2 * (p % 1) - 1, "tri": 2 * np.abs(2 * (p % 1) - 1) - 1}[kind]


def nz(d):
    return R.uniform(-1, 1, int(SR * d))


def flt(x, lo=None, hi=None, o=2):
    """lo より上・hi より下だけを残す"""
    if lo and hi:
        return sosfilt(butter(o, [lo, hi], "band", fs=SR, output="sos"), x)
    return sosfilt(butter(o, lo or hi, "high" if lo else "low", fs=SR, output="sos"), x)


def dec(x, tau, a=0.002):
    """立ち上がり a 秒、そのあと tau 秒で 1/e に減る"""
    t = np.arange(len(x)) / SR
    return x * np.minimum(1, t / a) * np.exp(-np.maximum(0, t - a) / tau)


def swell(x, peak=0.5):
    """ふくらんで消える"""
    k = np.linspace(0, 1, len(x))
    return x * np.where(k < peak, (k / peak) ** 2, ((1 - k) / (1 - peak)) ** 1.5)


def bell(f, d, tau=0.25, idx=2.0, ratio=3.5):
    t = T(d)
    return dec(np.sin(2 * np.pi * f * t + idx * np.exp(-t / (tau * 0.4)) * np.sin(2 * np.pi * f * ratio * t)), tau)


def mix(*parts):
    """(開始秒, 波, 音量) を重ねる"""
    n = max(int(s * SR) + len(x) for s, x, _ in parts)
    o = np.zeros(n)
    for s, x, g in parts:
        i = int(s * SR)
        o[i:i + len(x)] += x * g
    return o


def rv(x, d=0.5, w=0.25):
    """残響"""
    ir = nz(d) * np.exp(-T(d) / (d / 5))
    wet = fftconvolve(x, flt(ir, hi=5000))
    wet /= np.abs(wet).max() + 1e-9
    o = np.zeros(len(wet)); o[:len(x)] = x / (np.abs(x).max() + 1e-9)
    return o + wet * w


N = lambda m: 440 * 2 ** ((m - 69) / 12)  # MIDI 番号 → Hz
arp = lambda ms, step, d=0.3, tau=0.15, f=bell: mix(*[(i * step, f(N(m), d, tau), 1) for i, m in enumerate(ms)])
chip = lambda f, d, tau: dec(osc(f, d, "sq"), tau)
drop = lambda f, g, d, tau: dec(osc(f, d, to=g, curve=.4), tau)
step = lambda lo, hi, tau: mix((0, dec(flt(nz(.12), lo, hi), tau), 1), (0, drop(140, 60, .1, .02), .5))
boom = lambda d, f, hi: rv(mix((0, dec(flt(nz(d), hi=hi), d * .28), 1), (0, drop(f, f * .25, d, d * .25), 1.3), (0, dec(flt(nz(.08), 1500), .02), .6)), d * .7, .3)
whoosh = lambda d, lo, hi, p=.4: swell(flt(nz(d), lo, hi), p)

SFX = {
    # --- 画面操作
    "ui_click": lambda: mix((0, dec(osc(1800, .05, to=900), .012), 1), (0, dec(flt(nz(.02), 3000), .004), .4)),
    "ui_hover": lambda: dec(osc(1300, .05), .014),
    "ui_ok": lambda: arp([76, 83], .06, .25, .09),
    "ui_cancel": lambda: arp([74, 67], .06, .25, .08),
    "ui_error": lambda: mix((0, chip(160, .12, .08), 1), (.12, chip(130, .2, .1), 1)),
    "ui_open": lambda: mix((0, dec(osc(300, .18, to=900), .08), 1), (0, whoosh(.18, 800, 5000), .3)),
    "ui_close": lambda: mix((0, dec(osc(900, .16, to=300), .07), 1), (0, whoosh(.16, 800, 4000, .2), .3)),
    "ui_toggle": lambda: mix((0, dec(osc(600, .03), .01), 1), (.035, dec(osc(1100, .05), .014), 1)),
    "ui_type": lambda: mix((0, dec(flt(nz(.04), 1800, 6000), .006), 1), (0, drop(420, 200, .04, .009), .7)),
    "ui_page": lambda: mix((0, whoosh(.22, 1500, 9000, .3), 1), (.15, dec(flt(nz(.05), 900, 4000), .012), .7)),
    # --- 手に入れる・育つ
    "get_coin": lambda: mix((0, chip(N(83), .07, .06), .7), (.07, chip(N(88), .4, .14), .7)),
    "get_gem": lambda: rv(arp([88, 92, 95, 100], .045, .4, .16), .5, .25),
    "get_item": lambda: arp([72, 76, 79, 84], .06, .3, .12),
    "get_key": lambda: rv(mix(*[(i * .05, bell(f, .3, .1, 3, 2.76), 1) for i, f in enumerate([2300, 2900, 2500, 3400])]), .4, .2),
    "get_heal": lambda: rv(mix(*[(i * .07, dec(osc(N(m), .6), .25, .03), 1) for i, m in enumerate([67, 71, 74, 79, 83])]), .7, .35),
    "get_power": lambda: mix(*[(i * .05, chip(N(60 + i * 3), .09, .07), 1) for i in range(8)]),
    "get_levelup": lambda: rv(mix(*[(i * .09, chip(N(m), .12 if i < 5 else .7, .1 if i < 5 else .3), .7) for i, m in enumerate([67, 72, 76, 79, 76, 84])]), .5, .2),
    # --- 動き
    "move_jump": lambda: dec(osc(220, .22, "tri", to=640, curve=.7), .11),
    "move_jump2": lambda: mix((0, dec(osc(330, .18, "tri", to=980), .08), 1), (0, whoosh(.18, 2000, 8000), .25)),
    "move_land": lambda: mix((0, drop(170, 50, .18, .05), 1), (0, dec(flt(nz(.12), hi=1400), .03), .6)),
    "move_dash": lambda: whoosh(.3, 500, 4500, .25),
    "move_step_grass": lambda: step(1500, 6000, .025),
    "move_step_stone": lambda: step(700, 3000, .01),
    "move_step_wood": lambda: mix((0, step(250, 900, .02), 1), (0, dec(osc(210, .08), .02), .8)),
    "move_step_snow": lambda: mix((0, swell(flt(nz(.16), 1000, 3500), .3), 1), (.03, swell(flt(nz(.08), 3000, 7000), .4), .4)),
    "move_splash": lambda: rv(mix((0, dec(flt(nz(.5), 500, 4000), .12), 1), *[(R.uniform(.05, .35), drop(f, f * 2, .07, .02), .3) for f in R.uniform(500, 1400, 9)]), .4, .2),
    "move_warp": lambda: rv(mix((0, swell(osc(200, .6, to=2400, vib=.05, vr=18), .6), 1), (0, swell(osc(300, .6, to=3600, vib=.05, vr=14), .6), .5)), .5, .4),
    # --- 戦い
    "hit_light": lambda: mix((0, dec(flt(nz(.12), 400, 5000), .025), 1), (0, drop(260, 70, .12, .035), 1)),
    "hit_heavy": lambda: mix((0, dec(np.tanh(3 * flt(nz(.3), hi=2500)), .06), 1), (0, drop(190, 35, .35, .1), 1.5)),
    "hit_crit": lambda: rv(mix((0, dec(np.tanh(4 * flt(nz(.3), hi=3500)), .05), 1), (0, drop(220, 35, .35, .09), 1.4), (.01, bell(1900, .5, .15, 4, 1.41), .5)), .5, .25),
    "hit_block": lambda: rv(mix((0, bell(820, .4, .09, 5, 1.41), 1), (0, bell(2310, .3, .05, 3, 2.3), .6), (0, dec(flt(nz(.05), 2000), .01), .6)), .3, .2),
    "atk_slash": lambda: mix((0, whoosh(.2, 2000, 9000, .25), 1), (.02, swell(osc(3000, .15, to=1400), .3), .12)),
    "atk_slash_big": lambda: mix((0, whoosh(.4, 500, 5000, .35), 1), (.05, whoosh(.3, 3000, 10000, .4), .5), (0, swell(osc(160, .4, to=60), .3), .5)),
    "atk_arrow": lambda: mix((0, dec(osc(190, .18, "tri", vib=.1, vr=40), .05), 1), (.02, whoosh(.25, 2500, 8000, .15), .6)),
    "atk_gun": lambda: rv(mix((0, dec(np.tanh(6 * nz(.2)), .035), 1), (0, drop(300, 50, .2, .04), 1.2)), .5, .3),
    "atk_laser": lambda: dec(osc(2400, .28, "saw", to=180, curve=.6), .12),
    "atk_charge": lambda: np.linspace(0, 1, int(SR * 1.2)) ** 1.5 * (osc(110, 1.2, "saw", to=880, vib=.02, vr=20) * .5 + osc(220, 1.2, to=1760)),
    "boom_small": lambda: boom(.5, 130, 1800),
    "boom_big": lambda: boom(1.4, 80, 900),
    "magic_fire": lambda: mix((0, swell(flt(nz(.8), 150, 1600), .2) * (1 + .5 * flt(nz(.8), hi=25) * 12), 1), (0, whoosh(.4, 800, 5000, .2), .5)),
    "magic_ice": lambda: rv(mix(*[(i * .03, bell(f, .4, .1, 2, 2.76), .6) for i, f in enumerate(R.uniform(1800, 5200, 10))]), .7, .35),
    "magic_thunder": lambda: rv(mix((0, dec(np.tanh(8 * nz(.12)), .03), 1), (.06, dec(np.tanh(6 * flt(nz(.9), hi=700)), .25), 1), (.1, dec(nz(.05), .01), .7)), .9, .35),
    "dead_enemy": lambda: mix((0, dec(osc(520, .4, "sq", to=55, vib=.08, vr=24), .18), 1), (.02, dec(flt(nz(.3), 500, 4000), .07), .6)),
    # --- 世界の物
    "obj_door": lambda: rv(mix((0, swell(osc(95, .5, "saw", to=140, vib=.06, vr=13), .6), .35), (.48, step(150, 900, .04), 1.2)), .4, .2),
    "obj_chest": lambda: rv(mix((0, step(300, 1200, .03), 1), (.1, swell(osc(120, .3, "saw", to=220, vib=.05, vr=15), .5), .2), (.38, arp([79, 84, 88, 91], .06, .4, .18), .6)), .5, .25),
    "obj_switch": lambda: mix((0, step(600, 2500, .012), 1), (.07, step(300, 1500, .02), 1)),
    "obj_drop": lambda: rv(drop(700, 1500, .12, .035), .6, .35),
    "obj_glass": lambda: rv(mix((0, dec(flt(nz(.15), 3000), .03), 1), *[(abs(R.normal(0, .12)), bell(f, .3, .06, 2, 1.9), .35) for f in R.uniform(2500, 7500, 22)]), .3, .15),
    "obj_wood": lambda: mix((0, dec(osc(310, .15), .03), 1), (0, dec(osc(770, .1), .014), .5), (0, dec(flt(nz(.03), 1000), .005), .4)),
    "obj_stone": lambda: swell(flt(nz(.7), 80, 600) * (1 + 8 * flt(nz(.7), hi=40)), .4),
    # --- 勝ち負け・進行
    "game_count": lambda: chip(N(72), .16, .09),
    "game_start": lambda: rv(chip(N(84), .7, .28), .4, .2),
    "game_correct": lambda: rv(mix((0, bell(N(79), .25, .14), 1), (.11, bell(N(84), .7, .28), 1)), .4, .2),
    "game_wrong": lambda: mix((0, chip(N(46), .2, .3), 1), (0, chip(N(47) * 1.01, .2, .3), .7), (.24, chip(N(46), .45, .25), 1), (.24, chip(N(47) * 1.01, .45, .25), .7)),
    "game_win": lambda: rv(mix(*[(s, chip(N(m), d, .25), .5) for s, m, d in [(0, 72, .14), (.14, 72, .14), (.28, 72, .14), (.42, 76, .3), (.72, 74, .15), (.87, 76, .15), (1.02, 79, 1), (1.02, 72, 1), (1.02, 76, 1)]]), .7, .25),
    "game_lose": lambda: rv(mix(*[(i * .24, dec(osc(N(m), .7 if i == 3 else .3, "tri", vib=.01), .3), 1) for i, m in enumerate([67, 66, 65, 60])]), .7, .3),
    "game_timeup": lambda: mix(*[(i * .13, bell(N(88), .2, .07, 4), 1) for i in range(8)]),
    "game_drumroll": lambda: mix(*[(i * .045, dec(flt(nz(.1), 180, 5000), .03), .4 + i / 45) for i in range(40)], (1.8, boom(.5, 130, 4000), 1)),
    # --- 会話の文字送り(1文字ごとに鳴らす)
    "voice_low": lambda: dec(flt(osc(150, .07, "sq"), hi=1500), .03),
    "voice_mid": lambda: dec(flt(osc(290, .06, "sq"), hi=2400), .025),
    "voice_high": lambda: dec(flt(osc(520, .055, "tri"), hi=4000), .025),
    "voice_robot": lambda: dec(osc(240, .07, "saw") * osc(57, .07, "sq"), .04),
}
# 連続成功で1音ずつ上がる(combo_1 〜 combo_8)
for i, m in enumerate([72, 74, 76, 77, 79, 81, 83, 84]):
    SFX[f"combo_{i+1}"] = lambda m=m: mix((0, bell(N(m), .35, .13), 1), (0, bell(N(m + 12), .25, .06), .35))


def main():
    key = sys.argv[1] if len(sys.argv) > 1 else ""
    OUT.mkdir(exist_ok=True)
    for name, fn in SFX.items():
        if key not in name:
            continue
        x = fn()
        x = x - x.mean()
        x = x / (np.abs(x).max() + 1e-9) * (0.5 if name.startswith(("ui_", "voice_", "move_step")) else 0.8)
        # 末尾の聞こえない部分を切って、5ms で消す
        loud = np.nonzero(np.abs(x) > 0.002)[0]
        x = x[:min(len(x), loud[-1] + 400)]
        f = min(len(x), 220); x[-f:] *= np.linspace(1, 0, f)
        assert np.isfinite(x).all(), name
        with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((x * 32767).astype("<i2").tobytes())
    print(len(list(OUT.glob("*.wav"))), "files")


main()
