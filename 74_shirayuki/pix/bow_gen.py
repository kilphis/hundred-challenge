"""bow(お辞儀)用のパッチ(patches/bow_*.txt)と anims/bow.toml を作る。
uv run --no-project --with numpy bow_gen.py

作りかた(腰の行 55 を支点に、上体を右へ折る):
- 胴(c p k w): 1 行ごとに右へずらす(腰は 0、上へ行くほど大きく。曲線 u**P)。頭が下がるぶん、
  胴のまんなか(34〜49 行・同じ縦じまの繰り返しなので消えても分からない)から数行を抜いて縮める
- 頭(h t T f e): 1 枚の塊のまま平行移動する。目は止める(同じ段に入れて、段の途中で割らない)。
  上ほど前へ倒れるよう、段を 2 つだけ付ける(髪の行・顔の行)。首(22 行から下)は胴の曲線にそのまま乗せる
- 腕(s S n N と、胴の外に出ていた裾の端): 肩から垂らしたまま、肩のずれだけ右へ、肩が下がるぶん下へ。
  手は 3 割だけ遅れる(後ろへ残る)。奥の腕 s は胴の後ろ、手前の腕 S は胴の前に描く
- 髪先(t T): 頭が下がっているあいだ 1 ドット長く垂らす。戻るコマでも 1 コマ長いまま残す(遅れて垂れる)
- 脚・靴は触らない(地面の行のまま)
コマの最後(6)は元の絵(ops なし)。"""
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
rd = lambda p: np.array([list(l) for l in (HERE / p).read_text().splitlines() if l and not l.startswith("#")], "<U1")
base, reg = rd("base.txt"), rd("regions.txt")
H, W = base.shape
GR = 22                      # 右へ足す余白(grow)
WW = W + GR
PATCH = HERE / "patches"
WAIST = 55                   # 腰の行(シャツの裾 w)
NECK0 = 22                   # 胴(首の脇の襟・ヘッドホン)が始まる行
DROP_FROM, DROP_TO = 34, 49  # 縮めるときに抜く行の範囲
P = 1.4                      # 曲線のきつさ(上ほど大きく曲がる)
LAG_HAND = 0.3               # 手が肩のずれに遅れる割合

# コマごとの値: 首の右ずれ Xn, 抜く行数 m, 頭の段(髪の行 T2・顔の行 T1), 髪先の伸び ext, 長さ hold
FRAMES = [
    dict(Xn=4,  m=1, T1=0, T2=1, ext=0, hold=1),
    dict(Xn=10, m=4, T1=1, T2=3, ext=1, hold=1),
    dict(Xn=16, m=8, T1=3, T2=5, ext=1, hold=3),
    dict(Xn=11, m=5, T1=2, T2=3, ext=1, hold=1),
    dict(Xn=5,  m=2, T1=0, T2=1, ext=1, hold=1),
    None,        # 元の絵に戻る
]

UPPER = set("htTfepcsSknNw")
cl, cr = [f(np.nonzero(reg[50] == "c")[0]) for f in (min, max)]   # 行 50 の胴の幅(腕の外の裾を分ける)


def drop_rows(m):
    if m == 0:
        return []
    span = DROP_TO - DROP_FROM + 1
    return sorted({DROP_FROM + int((i + 0.5) * span / m) for i in range(m)})


def compose(fr):
    Xn, m, T1, T2, ext = fr["Xn"], fr["m"], fr["T1"], fr["T2"], fr["ext"]
    Dr = drop_rows(m)
    m = len(Dr)
    top_d = NECK0 + m

    def S(yd):   # 腰 0 → 襟の行 Xn になめらかに
        u = max(0.0, (WAIST - yd) / (WAIST - top_d))
        return round(Xn * u ** P)

    layers = {k: (np.full((H, WW), ".", "<U1"), np.full((H, WW), ".", "<U1")) for k in ("far", "torso", "near", "head")}

    def put(layer, y, x, ch, r):
        if 0 <= y < H and 0 <= x < WW:
            layers[layer][0][y, x] = ch
            layers[layer][1][y, x] = r

    # ---- 胴 ----
    below = lambda y: sum(1 for d in Dr if d > y)
    for y in range(NECK0, WAIST + 1):
        if y in Dr:
            continue
        yd = y + below(y)
        for x in range(W):
            r = reg[y, x]
            if r in "pcw" or (r == "k" and cl <= x <= cr):
                put("torso", yd, x + S(yd), base[y, x], r)
    # 胴の左右の輪郭('2')。腕が離れたあとも縁が立つように、行ごとの両端を輪郭色にする
    tc, tr = layers["torso"]
    for y in range(H):
        xs = np.nonzero(tr[y] != ".")[0]
        if len(xs) and y >= 24:
            tc[y, xs.min()] = "2"
            if y >= 28:
                tc[y, xs.max()] = "2"

    # ---- 腕 ----
    sh = S(28 + m)
    for y in range(24, 60):
        ax = round(sh * (1 - LAG_HAND * (y - 24) / 35))
        for x in range(W):
            r = reg[y, x]
            left = r in "sn" or (r == "k" and x < cl and 51 <= y <= 54)
            right = r in "SN" or (r == "k" and x > cr and 51 <= y <= 54)
            if left:
                put("far", y + m, x + ax, base[y, x], r)
            elif right:
                put("near", y + m, x + ax, base[y, x], r)

    # ---- 頭 ----
    for y in range(0, WAIST):
        for x in range(W):
            r = reg[y, x]
            if r not in "htTfe":
                continue
            if y >= NECK0:
                dx = S(y + m)
            else:
                dx = Xn + (T2 if y <= 9 else T1)
            put("head", y + m, x + dx, base[y, x], r)
    # 髪先を ext ドット長く垂らす(列ごとの一番下を複製)
    hc, hr = layers["head"]
    for _ in range(ext):
        for x in range(WW):
            ys = [y for y in range(H) if hr[y, x] in "tT"]
            if ys and y + 1 < H and hr[max(ys) + 1, x] == ".":
                hc[max(ys) + 1, x] = hc[max(ys), x]
                hr[max(ys) + 1, x] = hr[max(ys), x]

    col = np.full((H, WW), ".", "<U1")
    rg = np.full((H, WW), ".", "<U1")
    for k in ("far", "torso", "near", "head"):
        c, r = layers[k]
        mk = c != "."
        col[mk], rg[mk] = c[mk], r[mk]
    return col, rg


NAME = {"h": "hair", "t": "tipL", "T": "tipR", "f": "face", "e": "eye", "p": "phones", "c": "body",
        "s": "sleeveL", "S": "sleeveR", "k": "hem", "n": "handL", "N": "handR", "w": "shirt"}


def save(name, g):
    (PATCH / f"{name}.txt").write_text("\n".join("".join(r) for r in g) + "\n")


def write_all():
    # 消す絵: 元の腕・上体を全部消す(脚 j と靴 o は残す)
    clear = np.full((H, WW), ".", "<U1")
    clear[:, :W][np.isin(reg, list(UPPER))] = "_"
    save("bow_clear", clear)
    ops_per = []
    for n, fr in enumerate(FRAMES, 1):
        if fr is None:
            ops_per.append([])
            continue
        col, rg = compose(fr)
        ops = ['  { patch = "bow_clear", x = 0, y = 0 }']
        for r, nm in NAME.items():
            mk = rg == r
            if not mk.any():
                continue
            ys, xs = np.nonzero(mk)
            y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
            g = np.where(mk, col, ".")[y0:y1 + 1, x0:x1 + 1]
            save(f"bow_{nm}_{n}", g)
            ops.append(f'  {{ patch = "bow_{nm}_{n}", x = {x0}, y = {y0}, region = "{r}" }}')
        ops_per.append(ops)
    head = f"""# お辞儀 6 コマ(右向き・1 回きり)。上体を腰から右へ折って止め、戻る
# 傾き(首の右ずれ): 4 → 10 → 16(止める・3 コマぶん) → 11 → 5 → 0(元の絵)。1 コマにつき 5〜7 ドット
#   頭は塊のまま動かす(目は止める)。胴は腰から上を 1 行ずつずらし、数行を抜いて縮める。腕は肩から垂らす
#   髪先は頭が下がっている間 1 ドット長く垂れ、戻るコマでも 1 コマ長いまま(遅れて垂れる)。足は動かさない
# 検査: 傾きは 1 コマ数ドットなので、体(1px)・先端(1px)・止める(目はずれるが塊のまま)は外す。
#   代わりに [動き] の行で「頭が 1 塊で動き、足は止まっている」ことを確かめた。地面・色・部位は外していない
# 絵は bow_gen.py(pix/ 直下)が作る。このファイルも同じスクリプトが書く
grow = [0, 0, {GR}, 0]
fps = 8
guides = {{ eye = 13, waist = 56 }}
skip = ["体", "先端", "止める"]
[check]
max_body = 16
max_tip = 16
"""
    body = ""
    for n, (fr, ops) in enumerate(zip(FRAMES, ops_per), 1):
        hold = fr["hold"] if fr else 1
        body += f"\n# {n}\n[[frame]]\nhold = {hold}\nops = [\n" + ",\n".join(ops) + "\n]\n" if ops else f"\n# {n} 元の絵\n[[frame]]\nhold = {hold}\nops = []\n"
    (HERE / "anims" / "bow.toml").write_text(head + body)


if __name__ == "__main__":
    write_all()
    print("ok")
