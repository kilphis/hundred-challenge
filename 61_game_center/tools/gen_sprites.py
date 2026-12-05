# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow", "numpy"]
# ///
"""day61 のドット絵をぜんぶ作る: uv run tools/gen_sprites.py
出力は assets/img/。大きさ・コマの並びは SPEC.md の「アセット一覧 > 画像」どおり。
部品は tools/sprites/(core=パレットと投影、env=床・壁・看板、machines=筐体、people=客、small=小物)。
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from sprites import env, machines, people, small  # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "assets" / "img"


def save(name, spr):
    OUT.mkdir(parents=True, exist_ok=True)
    spr.img().save(OUT / name)
    print(f"{name:22s} {spr.w}x{spr.h}")


def main():
    save("floor.png", env.floor())
    save("wall_l.png", env.walls("l"))
    save("wall_r.png", env.walls("r"))
    save("sign.png", env.sign())
    for mid in machines.MACHINES:
        save(f"m_{mid}.png", machines.machine(mid))
    for t in people.TYPES:
        save(f"cust_{t}.png", people.customer(t))
    save("bubble.png", small.bubbles())
    save("prize.png", small.prizes())
    save("icons.png", small.icons())
    save("fx.png", small.fx())


if __name__ == "__main__":
    main()
