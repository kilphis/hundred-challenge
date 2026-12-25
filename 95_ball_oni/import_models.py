# /// script
# requires-python = ">=3.11"
# ///
"""Sketchfab から手で落とした glb をゲームに取り込む。

  uv run import_models.py player=~/Downloads/a.glb ball=~/Downloads/b.glb

- ライセンスは glb に書かれているものを確かめる(CC BY と CC0 だけ)
- テクスチャを TEXTURE_PX 以下に縮めて public/models/<名前>.glb にする(macOS の sips)
- クレジットを public/models/credits.json に書く
名前は player(player_br などで色ごとに分けてもよい)・ball・goal・stadium。
"""
import json
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "public" / "models"
TEXTURE_PX = 512
MAX_BYTES = 15_000_000
LICENSES = ("CC-BY-4.0", "CC0")  # 公開 repo に入れて配ってよいもの


def shrink(data: bytes, mime: str) -> bytes:
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / ("t.png" if mime == "image/png" else "t.jpg")
        p.write_bytes(data)
        out = subprocess.run(["sips", "-g", "pixelWidth", "-g", "pixelHeight", str(p)],
                             capture_output=True, text=True).stdout
        sizes = [int(line.split(":")[1]) for line in out.splitlines() if "pixel" in line]
        if sizes and max(sizes) > TEXTURE_PX:
            subprocess.run(["sips", "-Z", str(TEXTURE_PX), str(p)], capture_output=True)
        return p.read_bytes()


def read_glb(path: Path) -> tuple[dict, bytes]:
    raw = path.read_bytes()
    if raw[:4] != b"glTF" or struct.unpack("<I", raw[8:12])[0] != len(raw):
        raise ValueError("glb が壊れているか、ダウンロードが終わっていません")
    n = struct.unpack("<I", raw[12:16])[0]
    start = 20 + n + 8
    return json.loads(raw[20:20 + n]), raw[start:]


def repack(gltf: dict, blob: bytes) -> bytes:
    images = {i["bufferView"]: i["mimeType"] for i in gltf.get("images", []) if "bufferView" in i}
    out = bytearray()
    for index, view in enumerate(gltf["bufferViews"]):
        offset = view.get("byteOffset", 0)
        data = blob[offset:offset + view["byteLength"]]
        if index in images:
            data = shrink(data, images[index])
        out.extend(b"\0" * (-len(out) % 4))
        view["byteOffset"], view["byteLength"] = len(out), len(data)
        out.extend(data)
    out.extend(b"\0" * (-len(out) % 4))
    gltf["buffers"] = [{"byteLength": len(out)}]
    head = json.dumps(gltf, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    total = 12 + 8 + len(head) + 8 + len(out)
    return b"".join([
        struct.pack("<4sII", b"glTF", 2, total),
        struct.pack("<I4s", len(head), b"JSON"), head,
        struct.pack("<I4s", len(out), b"BIN\0"), bytes(out),
    ])


def simplify(path: Path) -> bytes:
    """大きすぎるモデルは頂点を間引く(Cloudflare は1ファイル 25 MiB まで)。"""
    tmp = path.with_suffix(".small.glb")
    subprocess.run(["npx", "--no-install", "gltfpack", "-i", str(path), "-o", str(tmp),
                    "-si", "0.25", "-noq"], check=True, cwd=ROOT)
    tmp.replace(path)
    return path.read_bytes()


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    listing = OUT / "credits.json"
    credits = {c["key"]: c for c in json.loads(listing.read_text())} if listing.exists() else {}
    for arg in sys.argv[1:]:
        key, _, source = arg.partition("=")
        if not key.replace("_", "").isalnum() or not source:
            sys.exit(f"名前=ファイル の形で指定してください: {arg}")
        try:
            gltf, blob = read_glb(Path(source).expanduser())
        except (OSError, ValueError) as e:
            print(f"{key}: 取り込めません({e})")
            continue
        extras = gltf.get("asset", {}).get("extras", {})
        license_name = str(extras.get("license", "")).split(" (")[0]
        if license_name not in LICENSES:
            print(f"{key}: ライセンスが対象外です({license_name or '不明'})")
            continue
        data = repack(gltf, blob)
        dest = OUT / f"{key}.glb"
        dest.write_bytes(data)
        if len(data) > MAX_BYTES:
            data = simplify(dest)
        credits[key] = dict(
            key=key, name=str(extras.get("title", key)), url=str(extras.get("source", "")),
            author=str(extras.get("author", "")).split(" (")[0], license=license_name,
        )
        print(f"{key}: {len(data) / 1e6:.1f} MB  {credits[key]['name']} / {license_name}")
    listing.write_text(json.dumps(list(credits.values()), ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    main()
