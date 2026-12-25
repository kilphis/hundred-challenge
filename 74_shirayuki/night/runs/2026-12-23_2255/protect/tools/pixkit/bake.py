"""アニメのデータ(pix/anims/<名前>.toml)からコマを作り、記事の決まりで検査し、焼く。

uv run --no-project --with pillow --with numpy tools/pixkit/bake.py idle          # 焼く+検査
uv run --no-project --with pillow --with numpy tools/pixkit/bake.py idle --ascii 2 # 2コマ目を文字の絵で出す
出力:
  game/anim/<名前>.png / .json   … Godot が流すスプライトシート(横一列)とコマの時間
  pix/out/<名前>.gif              … 4倍・ループの確認用
  pix/out/<名前>_check.png        … 上段: 各コマ+基準線(地面・腰・目)、下段: 前のコマとの差
  pix/out/<名前>_lint.txt         … 検査の結果(標準出力にも出す)
"""
import json
import sys
import tomllib

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from core import PIX, ROOT, build, chars_of, palette, parts, read_grid, render, scaled

PAD = 2                     # コマのまわりの透明の余白
GAME = ROOT / "game" / "anim"
OUT = PIX / "out"
S = 4                       # 確認画像の倍率
BG = (69, 69, 79, 255)


def bbox_center(reg, chars):
    ys, xs = np.nonzero(np.isin(reg, list(chars)))
    if len(ys) == 0:
        return None
    return np.array([(xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2])


def cells(reg, chars):
    return {(y, x) for y, x in zip(*np.nonzero(np.isin(reg, list(chars))))}


def lint(frames, cfg, ground, names):
    msgs = []
    chk = cfg["check"]
    pal = palette()
    used = set()
    for i, (col, reg) in enumerate(frames):
        u = set(np.unique(col)) - {"."}
        bad = u - set(pal)
        if bad:
            msgs.append(f"[色] {names[i]}: 色の表に無い文字 {sorted(bad)}")
        used |= u
        if "?" in reg:
            msgs.append(f"[部位] {names[i]}: 部位が '?' のドットが {(reg == '?').sum()} 個")
    if len(used) > chk["max_colors"]:
        msgs.append(f"[色] 全体で {len(used)} 色(上限 {chk['max_colors']})")

    body = chars_of("body", cfg)
    n = len(frames)
    for i in range(n):
        j = (i + 1) % n
        (ca, ra), (cb, rb) = frames[i], frames[j]
        seam = f"{names[i]}→{names[j]}" + ("(継ぎ目)" if j == 0 else "")
        ba, bb = bbox_center(ra, body), bbox_center(rb, body)
        d_body = bb - ba
        if np.abs(d_body).max() > chk["max_body"] + 1e-6:
            msgs.append(f"[体] {seam}: 体が {d_body.tolist()} px 動いた(上限 {chk['max_body']})")
        # 先端: 体に対して
        for r in chars_of("tips", cfg):
            a, b = bbox_center(ra, r), bbox_center(rb, r)
            if a is None or b is None:
                continue
            rel = (b - a) - d_body
            if np.abs(rel).max() > chk["max_tip"] + 1e-6:
                msgs.append(f"[先端] {seam}: {cfg['regions'][r]} が体に対して {rel.tolist()} px")
        # 止める部位: 体と同じだけ動き、形が同じ
        dx, dy = int(round(d_body[0])), int(round(d_body[1]))
        for r in chars_of("fixed", cfg):
            sa = {(y + dy, x + dx, ca[y, x]) for y, x in cells(ra, r)}
            sb = {(y, x, cb[y, x]) for y, x in cells(rb, r)}
            if sa != sb:
                msgs.append(f"[止める] {seam}: {cfg['regions'][r]} が体と別に動いたか形が変わった({len(sa ^ sb)} ドット)")
    for i, (col, reg) in enumerate(frames):
        if names[i].endswith("(空中)"):
            continue
        ys, _ = np.nonzero(np.isin(reg, list(chars_of("feet", cfg))))
        if len(ys) and ys.max() != ground:
            msgs.append(f"[地面] {names[i]}: 足の裏が {ys.max()} 行目(地面は {ground} 行目)")
    return msgs


FONT = ImageFont.truetype("/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc", 11)
ARROW = {(0, -1): "↑", (0, 1): "↓", (-1, 0): "←", (1, 0): "→"}


def moves(fa, fb, cfg):
    """隣のコマとの間で、部位ごとの動き(px)。動いた部位だけ"""
    out = {}
    for r in cfg["regions"]:
        a, b = bbox_center(fa[1], r), bbox_center(fb[1], r)
        if a is not None and b is not None and np.abs(b - a).max() > 0:
            out[r] = (b - a)
    return out


def fmt_move(d):
    k = (int(np.sign(round(d[0]))), int(np.sign(round(d[1]))))
    return f"{ARROW.get(k, '')}{d[0]:+g},{d[1]:+g}"


def compensated_diff(fa, fb, mv):
    """前のコマ fa を、部位ごとの動きだけずらして重ねたうえで、fb と違うドット。
    = ただの平行移動では説明できない変化(形が変わった所)"""
    (ca, ra), (cb, rb) = fa, fb
    h, w = cb.shape
    changed = np.zeros((h, w), bool)
    for (y, x), ch in np.ndenumerate(cb):
        r = rb[y, x]
        d = mv.get(r, np.zeros(2))
        sy, sx = y - int(round(d[1])), x - int(round(d[0]))
        prev = ca[sy, sx] if 0 <= sy < h and 0 <= sx < w else "."
        changed[y, x] = ch != prev
    return changed


def check_image(imgs, frames, names, guides, cfg):
    h, w = imgs[0].shape[:2]
    cw, ch = w * S + 40, h * S + 24
    sheet = Image.new("RGBA", (cw * len(imgs), ch * 2 + 60), BG)
    d = ImageDraw.Draw(sheet)
    colors = {"ground": (120, 220, 120, 255), "waist": (230, 190, 90, 255), "eye": (120, 180, 255, 255)}
    for i, im in enumerate(imgs):
        x0 = i * cw + 8
        sheet.alpha_composite(scaled(im, S), (x0, 20))
        d.text((x0, 3), f"コマ {names[i]}", font=FONT, fill=(230, 230, 240, 255))
        for k, row in guides.items():
            y = 20 + (row + PAD) * S + (S if k == "ground" else S // 2)
            d.line([(x0, y), (x0 + w * S, y)], fill=colors[k], width=1)
        mv = moves(frames[i - 1], frames[i], cfg)
        chg = np.pad(compensated_diff(frames[i - 1], frames[i], mv), PAD)
        dimg = np.zeros_like(im)
        dimg[..., :3] = 150
        dimg[..., 3] = im[..., 3] // 4
        dimg[chg, :3] = (250, 210, 70)
        dimg[chg, 3] = 255
        sheet.alpha_composite(scaled(dimg, S), (x0, ch + 20))
        d.text((x0, ch + 3), f"{names[i - 1].split()[0]}→{names[i].split()[0]} 形の変化(黄)", font=FONT, fill=(200, 200, 210, 255))
        lines = [f"{cfg['regions'][r][:6]} {fmt_move(v)}" for r, v in mv.items()]
        d.multiline_text((x0, ch * 2 + 2), "\n".join(lines[:5]) or "動きなし", font=FONT, fill=(200, 200, 210, 255))
    return sheet


def main():
    name = sys.argv[1]
    cfg = parts()
    anim = tomllib.loads((PIX / "anims" / f"{name}.toml").read_text())
    # アニメごとの上書き: [check] で上限を変える、skip = ["止める", "先端"] でその検査を外す(歩き・表情など動きが大きいもの用。外した理由は toml に書く)
    cfg["check"] = {**cfg["check"], **anim.get("check", {})}
    base = read_grid(PIX / "base.txt")
    regions = read_grid(PIX / "regions.txt")
    assert base.shape == regions.shape, f"base {base.shape} と regions {regions.shape} の大きさが違う"
    # grow = [左, 上, 右, 下]: 絵の外に腕・体が出るポーズ(ぶら下がり・押す・段差)用に、base と regions の外へ透明の余白を足す。
    # ops の座標・guides は足したあとの座標で書く。足した量は json の "grow" に入る(Godot 側で位置を戻す用)
    gl, gt, gr, gb = anim.get("grow", [0, 0, 0, 0])
    base = np.pad(base, ((gt, gb), (gl, gr)), constant_values=".")
    regions = np.pad(regions, ((gt, gb), (gl, gr)), constant_values=".")
    pad = lambda g: np.pad(g, PAD, constant_values=".")
    ground = int(np.nonzero(np.isin(regions, list(chars_of("feet", cfg))))[0].max())

    frames, names, ms = [], [], []
    for i, fr in enumerate(anim["frame"]):
        frames.append(build(base, regions, fr.get("ops", []), cfg))
        names.append(f"{i + 1} ×{fr.get('hold', 1)}" + (" (空中)" if fr.get("air") else ""))
        ms.append(round(1000 * fr.get("hold", 1) / anim.get("fps", 10)))

    if "--ascii" in sys.argv:
        k = int(sys.argv[sys.argv.index("--ascii") + 1]) - 1
        print("    " + "".join(str(i % 10) for i in range(base.shape[1])))
        for y, row in enumerate(frames[k][0]):
            print(f"{y:3d} " + "".join(row))
        return

    pal = palette()
    imgs = [render(pad(c), pal) for c, _ in frames]
    msgs = lint(frames, cfg, ground, names)
    skip = anim.get("skip", [])
    if skip:
        dropped = [m for m in msgs if any(m.startswith(f"[{k}]") for k in skip)]
        msgs = [m for m in msgs if m not in dropped]
        if dropped:
            print(f"(skip = {skip} で {len(dropped)} 件を外した)")

    GAME.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    h, w = imgs[0].shape[:2]
    sheet = np.concatenate(imgs, axis=1)
    Image.fromarray(sheet).save(GAME / f"{name}.png")
    (GAME / f"{name}.json").write_text(json.dumps({
        "cell": [w, h], "ms": ms,
        "grow": anim.get("grow", [0, 0, 0, 0]),
        "feet": [w // 2, ground + PAD + 1],   # コマの中で、足の裏のすぐ下・左右の中央
    }, ensure_ascii=False))

    gif = []
    for im in imgs:
        g = Image.new("RGBA", (w, h), BG)
        g.alpha_composite(Image.fromarray(im))
        gif.append(g.convert("RGB").resize((w * S, h * S), Image.NEAREST))
    gif[0].save(OUT / f"{name}.gif", save_all=True, append_images=gif[1:], duration=ms, loop=0)

    guides = {"ground": ground, **{k: v for k, v in anim.get("guides", {}).items()}}
    check_image(imgs, frames, names, guides, cfg).save(OUT / f"{name}_check.png")

    for i in range(len(frames)):
        mv = moves(frames[i - 1], frames[i], cfg)
        msgs.append(f"[動き] {names[i - 1].split()[0]}→{names[i].split()[0]}: " +
                    (", ".join(f"{r}{fmt_move(v)}" for r, v in mv.items()) or "なし"))
    bad = [m for m in msgs if not m.startswith("[動き]")]
    report = "\n".join(msgs) + ("\n検査: 問題なし" if not bad else f"\n検査: {len(bad)} 件")
    (OUT / f"{name}_lint.txt").write_text(report + "\n")
    print(report)
    print(f"→ game/anim/{name}.png/.json  pix/out/{name}.gif  pix/out/{name}_check.png")


if __name__ == "__main__":
    main()
