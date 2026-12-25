"""ドット絵・エフェクトの共通の道具(asset1204)。
使い方(Python は uv): uv run --no-project --with pillow --with numpy 自分のスクリプト.py
スクリプトの先頭で:  import sys; sys.path.insert(0, "<asset1204>/tools"); from pixlib import *

色は pix/palette_world.txt の 32 色(1 文字 = 1 色、'.' は透明)。色はいつも文字で渡す: c.px(3, 4, "e")
  Canvas(w, h)           透明な絵。px / line / rect / circle / ellipse / poly / flood / outline / blit / shift / flip
  Canvas.from_text(rows) 文字の絵から作る。to_text() で戻す
  save_png / save_sheet(横一列) / save_gif(確認用 GIF) / save_meta(JSON) / contact_sheet(一覧画像) / lint(検査)
  seam_error(絵)         タイルの継ぎ目の差(0 に近いほど継ぎ目が目立たない)
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent  # asset1204
PAL_FILE = Path(__file__).resolve().parent / "palette_world.txt"
BG = (69, 69, 79, 255)
FONT = "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc"


def load_palette(path=PAL_FILE):
    pal = {}
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        ch, hx = line.split()[:2]
        pal[ch] = tuple(int(hx[i:i + 2], 16) for i in (1, 3, 5)) + (255,)
    return pal


PAL = load_palette()
INV = {v: k for k, v in PAL.items()}


def rgba(c):
    if c in (None, ".", ""):
        return (0, 0, 0, 0)
    return PAL[c] if isinstance(c, str) else tuple(c)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = int(w), int(h)
        self.a = np.zeros((self.h, self.w, 4), np.uint8)

    # ---- 作る・戻す
    @staticmethod
    def from_text(rows):
        rows = rows.splitlines() if isinstance(rows, str) else list(rows)
        rows = [r for r in rows if r.strip() and not r.lstrip().startswith("#")]
        w = max(len(r) for r in rows)
        c = Canvas(w, len(rows))
        for y, r in enumerate(rows):
            for x, ch in enumerate(r):
                c.px(x, y, ch)
        return c

    def to_text(self):
        out = []
        for y in range(self.h):
            out.append("".join("." if self.a[y, x, 3] == 0 else INV.get(tuple(self.a[y, x]), "?") for x in range(self.w)))
        return "\n".join(out)

    def copy(self):
        c = Canvas(self.w, self.h)
        c.a = self.a.copy()
        return c

    # ---- 点・線・面(座標は整数のドット。範囲外は無視)
    def px(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x] = rgba(c)
        return self

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h and self.a[y, x, 3]:
            return INV.get(tuple(self.a[y, x]), "?")
        return "."

    def line(self, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = (int(round(v)) for v in (x0, y0, x1, y1))
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.px(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy; x0 += sx
            if e2 <= dx:
                err += dx; y0 += sy
        return self

    def rect(self, x0, y0, x1, y1, c, fill=True):
        """(x0,y0)〜(x1,y1) を含む長方形"""
        for y in range(int(y0), int(y1) + 1):
            for x in range(int(x0), int(x1) + 1):
                if fill or x in (x0, x1) or y in (y0, y1):
                    self.px(x, y, c)
        return self

    def ellipse(self, cx, cy, rx, ry, c, fill=True):
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                d = ((x - cx) / (rx + 0.5)) ** 2 + ((y - cy) / (ry + 0.5)) ** 2
                inner = ((x - cx) / max(rx - 0.5, 0.01)) ** 2 + ((y - cy) / max(ry - 0.5, 0.01)) ** 2
                if d <= 1 and (fill or inner > 1):
                    self.px(x, y, c)
        return self

    def circle(self, cx, cy, r, c, fill=True):
        return self.ellipse(cx, cy, r, r, c, fill)

    def poly(self, pts, c):
        m = Image.new("L", (self.w, self.h), 0)
        ImageDraw.Draw(m).polygon([(float(x), float(y)) for x, y in pts], fill=255)
        mm = np.array(m) > 0
        self.a[mm] = rgba(c)
        return self

    def flood(self, x, y, c):
        """(x,y) と同じ色でつながる所を c で塗る(4 近傍)"""
        x, y = int(x), int(y)
        if not (0 <= x < self.w and 0 <= y < self.h):
            return self
        t = tuple(self.a[y, x]); new = rgba(c)
        if t == new:
            return self
        st = [(x, y)]
        while st:
            px_, py_ = st.pop()
            if 0 <= px_ < self.w and 0 <= py_ < self.h and tuple(self.a[py_, px_]) == t:
                self.a[py_, px_] = new
                st += [(px_ + 1, py_), (px_ - 1, py_), (px_, py_ + 1), (px_, py_ - 1)]
        return self

    def outline(self, c, diag=False, pad=0):
        """透明なドットで、隣(上下左右、diag なら斜めも)が不透明なものを c にする。pad>0 なら外へ広げた絵を返す"""
        src = self
        if pad:
            src = Canvas(self.w + 2 * pad, self.h + 2 * pad)
            src.blit(self, pad, pad)
        op = src.a[:, :, 3] > 0
        n = np.zeros_like(op)
        n[1:, :] |= op[:-1, :]; n[:-1, :] |= op[1:, :]; n[:, 1:] |= op[:, :-1]; n[:, :-1] |= op[:, 1:]
        if diag:
            n[1:, 1:] |= op[:-1, :-1]; n[1:, :-1] |= op[:-1, 1:]; n[:-1, 1:] |= op[1:, :-1]; n[:-1, :-1] |= op[1:, 1:]
        src.a[n & ~op] = rgba(c)
        if pad:
            return src
        return self

    def blit(self, other, x=0, y=0, flip=False):
        """other の不透明なドットを (x,y) に重ねる"""
        o = other.a[:, ::-1] if flip else other.a
        for yy in range(other.h):
            for xx in range(other.w):
                if o[yy, xx, 3]:
                    tx, ty = x + xx, y + yy
                    if 0 <= tx < self.w and 0 <= ty < self.h:
                        self.a[ty, tx] = o[yy, xx]
        return self

    def shift(self, dx, dy, wrap=False):
        c = Canvas(self.w, self.h)
        if wrap:
            c.a = np.roll(np.roll(self.a, dy, 0), dx, 1)
        else:
            c.blit(self, dx, dy)
        return c

    def flip(self):
        c = Canvas(self.w, self.h)
        c.a = self.a[:, ::-1].copy()
        return c

    def colors(self):
        return {INV.get(tuple(p), "?") for p in self.a.reshape(-1, 4) if p[3]}

    def img(self, scale=1):
        im = Image.fromarray(self.a, "RGBA")
        return im.resize((self.w * scale, self.h * scale), Image.NEAREST) if scale != 1 else im


# ---- 書き出し
def save_png(c, path, scale=1):
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    c.img(scale).save(path)


def save_sheet(frames, path):
    """コマを横一列に並べた PNG(1 コマ = 同じ大きさ)"""
    w, h = frames[0].w, frames[0].h
    s = Canvas(w * len(frames), h)
    for i, f in enumerate(frames):
        s.blit(f, i * w, 0)
    save_png(s, path)


def save_gif(frames, path, fps=10, scale=4, bg=BG):
    """確認用の GIF(背景色の上に重ねる。透明は GIF で縁が出るので、使うのは PNG のシート)"""
    ims = []
    for f in frames:
        base = Image.new("RGBA", (f.w, f.h), bg)
        base.alpha_composite(f.img())
        ims.append(base.resize((f.w * scale, f.h * scale), Image.NEAREST).convert("RGB").convert("P", palette=Image.ADAPTIVE, colors=64))
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    ims[0].save(path, save_all=True, append_images=ims[1:], duration=int(1000 / fps), loop=0, disposal=2)


def save_meta(path, **kw):
    """シートの説明(frame_w, frame_h, frames, fps, loop など)を JSON で"""
    Path(path).write_text(json.dumps(kw, ensure_ascii=False, indent=1), encoding="utf-8")


def contact_sheet(items, path, scale=4, cols=6, bg=BG, label=True):
    """items = [(名前, Canvas)]。拡大して並べた一覧画像(確認はこれ 1 枚を見る)"""
    try:
        font = ImageFont.truetype(FONT, 12)
    except Exception:
        font = ImageFont.load_default()
    cw = max(c.w for _, c in items) * scale + 12
    ch = max(c.h for _, c in items) * scale + (22 if label else 12)
    rows = (len(items) + cols - 1) // cols
    sheet = Image.new("RGBA", (cw * min(cols, len(items)), ch * rows), bg)
    d = ImageDraw.Draw(sheet)
    for i, (n, c) in enumerate(items):
        x0, y0 = (i % cols) * cw + 6, (i // cols) * ch + 4
        if label:
            d.text((x0, y0), n, font=font, fill=(230, 230, 240, 255))
        sheet.alpha_composite(c.img(scale), (x0, y0 + (18 if label else 0)))
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)


def lint(items, max_colors=32):
    """items = [(名前, Canvas)] を検査して文のリストを返す(空なら問題なし)"""
    msgs, sizes = [], {}
    for n, c in items:
        sizes.setdefault((c.w, c.h), []).append(n)
        off = [tuple(p) for p in c.a.reshape(-1, 4) if p[3] and tuple(p) not in INV]
        if off:
            msgs.append(f"[色] {n}: パレットに無い色のドットが {len(off)} 個")
        part = (c.a[:, :, 3] > 0).sum()
        if part == 0:
            msgs.append(f"[空] {n}: 不透明なドットが 1 つも無い")
        if len(c.colors()) > max_colors:
            msgs.append(f"[色数] {n}: {len(c.colors())} 色")
    return msgs


def seam_error(c):
    """タイルとして並べたときの継ぎ目の差。上下端・左右端の色の違いの平均(0〜255)。8 以下ならほぼ目立たない"""
    a = np.asarray(c.a if isinstance(c, Canvas) else c, dtype=float)[:, :, :3]
    v = np.abs(a[0] - a[-1]).mean()
    h = np.abs(a[:, 0] - a[:, -1]).mean()
    inner_v = np.abs(a[1:] - a[:-1]).mean()
    inner_h = np.abs(a[:, 1:] - a[:, :-1]).mean()
    return {"縦の継ぎ目": round(float(v), 2), "横の継ぎ目": round(float(h), 2),
            "内側の隣との差(縦・横)": (round(float(inner_v), 2), round(float(inner_h), 2))}
