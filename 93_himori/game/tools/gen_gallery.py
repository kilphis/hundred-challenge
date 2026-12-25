"""ギャラリーの一覧データ(gallery_data.js)を game/assets から作る。
使い方: cd 93_himori/game/tools && uv run --no-project gen_gallery.py
出力: 93_himori/gallery_data.js(`const DATA = {...}`)。絵を足したらもう一度回す。
"""
import json, re, pathlib

HERE = pathlib.Path(__file__).resolve().parent
DAY = HERE.parent.parent           # .../93
ASSETS = DAY / "game" / "assets"
CHARS = ["wolf_alpha", "wolf_black", "wolf", "hero", "mage", "slime", "bat", "goblin", "spirit", "troll"]
DIRS = {"b", "s", "e", "ne", "n", "se"}

def meta_of(png: pathlib.Path):
    js = png.with_suffix(".json")
    if js.exists():
        m = json.loads(js.read_text())
        return dict(w=m["frame_w"], h=m["frame_h"], n=m["frames"], fps=m["fps"], loop=m.get("loop", True),
                    dur=m.get("durations_ms"))
    return None

def clip(png, base):
    m = meta_of(png)
    d = dict(f=f"{base}/{png.name}", name=png.stem)
    if m: d.update(m)
    else: d.update(w=None)           # 静止画(寸法はブラウザで読む)
    return d

def parse(stem):
    for c in CHARS:
        if stem.startswith(c + "_"):
            rest = stem[len(c) + 1:]
            parts = rest.split("_")
            dr = ""
            if len(parts) > 1 and parts[-1] in DIRS | {"s"}:
                dr = parts[-1]; parts = parts[:-1]
            if c.startswith("wolf") and not dr: dr = "?"
            return c, "_".join(parts), dr
    return None

out = {"chars": {}, "world": [], "items": [], "ui": [], "fx": []}
spr = ASSETS / "sprites"
for png in sorted(spr.glob("*.png")):
    s = png.stem
    if s.startswith("_sheet"): continue
    p = parse(s)
    c = clip(png, "game/assets/sprites")
    if p:
        ch, anim, dr = p
        # 魔法使い・勇者の "walk_s" のように末尾が s の動き名と向きの取り違えを避ける
        out["chars"].setdefault(ch, []).append(dict(c, anim=anim, dir=dr))
    elif s.startswith("ui_"): out["ui"].append(c)
    elif s.startswith(("item_", "trap_")): out["items"].append(c)
    else: out["world"].append(c)
for png in sorted((ASSETS / "fx").glob("*.png")):
    out["fx"].append(clip(png, "game/assets/fx"))
(DAY / "gallery_data.js").write_text("const DATA = " + json.dumps(out, ensure_ascii=False) + ";\n")
print({k: (len(v) if isinstance(v, list) else {c: len(x) for c, x in v.items()}) for k, v in out.items()})
