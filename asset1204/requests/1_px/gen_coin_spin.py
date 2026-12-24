"""回るコイン(16x16 / 8 コマ / 縦軸まわり)を作る。この小さなフォルダに書き出す。
  uv run --no-project --with pillow --with numpy gen_coin_spin.py [プレビュー画像の出力先]
色は共通パレットの文字だけ: c 線 / e f g 縁の陰影 / p 金 / q 光 / o 影 / b 白(きらめき)
円柱のコインを角度 θ(0,45,...,315 度)で見たときの形を、1 ドットずつ式で決めている。
"""
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent.parent / "tools"))
from pixlib import *  # noqa: E402,F401

N = 8          # コマ数
S = 16         # 1 コマの大きさ
R = 7.7        # コインの半径(ドット)
T = 4.0        # コインの厚み(真横から見たときの幅)
CX = CY = S / 2


def body_half(t, rx, h):
    """行 t(-1..1)での体の半幅。面の楕円の半幅 + 厚みの半分"""
    w = math.sqrt(max(0.0, 1 - t * t))
    return rx * w + h


def render(k, glint=False):
    th = 2 * math.pi * k / N
    c, s = math.cos(th), math.sin(th)
    if abs(c) < 1e-9:
        c = 0.0
    rx = R * abs(c)
    h = T * abs(s) / 2
    # 見えている面の中心(表は θ<90 で左へ寄る。裏は逆)
    fc = CX - (T / 2) * s if c >= 0 else CX + (T / 2) * s
    body = [[False] * S for _ in range(S)]
    face = [[False] * S for _ in range(S)]
    for y in range(S):
        t = (y + 0.5 - CY) / R
        if abs(t) > 1:
            continue
        bh = body_half(t, rx, h)
        w = math.sqrt(1 - t * t)
        for x in range(S):
            dx = x + 0.5 - CX
            if abs(dx) <= bh:
                body[y][x] = True
            if rx > 0.3 and abs(x + 0.5 - fc) <= rx * w:
                face[y][x] = True
    # 真横の角を丸める(四角い棒に見えないよう、上下端の 1 ドットを削る)
    ys = [y for y in range(S) if any(body[y])]
    if rx < 1.5 and ys:
        for y in (ys[0], ys[-1]):
            xs = [x for x in range(S) if body[y][x]]
            if len(xs) > 2:
                body[y][xs[0]] = body[y][xs[-1]] = False

    def inb(m, x, y):
        return 0 <= x < S and 0 <= y < S and m[y][x]

    cv = Canvas(S, S)
    for y in range(S):
        for x in range(S):
            if not body[y][x]:
                continue
            edge = any(not inb(body, x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if edge:
                cv.px(x, y, "c")
                continue
            if face[y][x]:
                nb = ((1, 0), (-1, 0), (0, 1), (0, -1))
                fedge = any(not inb(face, x + dx, y + dy) for dx, dy in nb) or any(not inb(body, x + dx * 2, y + dy * 2) for dx, dy in nb)
                u = (x + 0.5 - fc) / max(rx, 1e-6)      # 面の中の横位置 -1..1
                v = (y + 0.5 - CY) / R                  # 縦位置 -1..1
                if fedge:
                    col = "q" if (u * -0.6 + v * -0.8) > -0.1 else "f"   # 左上は明るい縁、右下は沈んだ縁
                elif abs(u * rx) <= 1.05 and abs(v) <= 0.5:
                    col = "f"                                              # 中央の縦の刻印
                else:
                    col = "p"
                cv.px(x, y, col)
            else:
                # 縁(厚みの側面)。光は左から: 左の縁は金、右の縁は暗い
                col = "p" if (x + 0.5 - CX) < 0 else "f"
                if y + 0.5 - CY < -R * 0.55:
                    col = "q" if col == "p" else "g"
                cv.px(x, y, col)
    if glint and c > 0.9:
        cv.px(4, 3, "b")
    return cv


def main():
    frames = [render(k, glint=(k == 0)) for k in range(N)]
    items = [(f"f{k}", f) for k, f in enumerate(frames)]
    msgs = lint(items)
    for m in msgs:
        print(m)
    save_sheet(frames, HERE / "coin_spin.png")
    save_gif(frames, HERE / "coin_spin.gif", fps=10, scale=8)
    save_meta(HERE / "coin_spin.json", name="coin_spin", frame_w=S, frame_h=S, frames=N, fps=10, loop=True)
    if len(sys.argv) > 1:
        contact_sheet(items, sys.argv[1], scale=10, cols=8)
    print("ok", [f.w for f in frames], "lint:", len(msgs))


if __name__ == "__main__":
    main()
