# /// script
# requires-python = ">=3.11"
# ///
"""models.json のモデルを Sketchfab の Download API で取ってくる。

  uv run fetch.py
  → public/models/<名前>.glb と public/models/credits.json

トークンは .env の SKETCHFAB_TOKEN(git に入らない)。あるファイルは取り直さない。
"""
import io
import json
import os
import struct
import subprocess
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "public" / "models"
API = "https://api.sketchfab.com/v3/models"
TEXTURE_PX = 512
LICENSES = ("CC Attribution", "CC0")  # 再配布できるものだけ(ShareAlike・NC は除く)


def read_token() -> str:
    token = os.environ.get("SKETCHFAB_TOKEN", "")
    env = ROOT / ".env"
    if not token and env.exists():
        for line in env.read_text().splitlines():
            key, _, value = line.partition("=")
            if key.strip() == "SKETCHFAB_TOKEN":
                token = value.strip().strip("\"'")
    if not token:
        sys.exit(".env の SKETCHFAB_TOKEN= の右にトークンを書いてください")
    return token


def get(url: str, token: str | None = None) -> bytes:
    headers = {"User-Agent": "model-fetcher"}
    if token:
        headers["Authorization"] = f"Token {token}"
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=180) as r:
        return r.read()


def shrink(data: bytes, suffix: str) -> bytes:
    """テクスチャを TEXTURE_PX 以下にする(macOS の sips)。"""
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / f"t{suffix}"
        p.write_bytes(data)
        subprocess.run(["sips", "-Z", str(TEXTURE_PX), str(p)], capture_output=True)
        return p.read_bytes()


def pack_glb(z: zipfile.ZipFile) -> bytes:
    """配布の glTF 一式(scene.gltf + bin + textures)を glb 1つにまとめる。"""
    names = set(z.namelist())
    gltf = json.loads(z.read("scene.gltf"))
    blob = bytearray()

    def append(chunk: bytes) -> int:
        blob.extend(b"\0" * (-len(blob) % 4))
        offset = len(blob)
        blob.extend(chunk)
        return offset

    bases = []
    for buf in gltf["buffers"]:
        assert buf["uri"] in names, buf["uri"]
        bases.append(append(z.read(buf["uri"])))
    for view in gltf["bufferViews"]:
        view["byteOffset"] = view.get("byteOffset", 0) + bases[view["buffer"]]
        view["buffer"] = 0
    for image in gltf.get("images", []):
        uri = image.pop("uri")
        assert uri in names, uri
        suffix = Path(uri).suffix.lower()
        data = shrink(z.read(uri), suffix)
        gltf["bufferViews"].append({"buffer": 0, "byteOffset": append(data), "byteLength": len(data)})
        image["bufferView"] = len(gltf["bufferViews"]) - 1
        image["mimeType"] = "image/png" if suffix == ".png" else "image/jpeg"
    blob.extend(b"\0" * (-len(blob) % 4))
    gltf["buffers"] = [{"byteLength": len(blob)}]
    head = json.dumps(gltf, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    total = 12 + 8 + len(head) + 8 + len(blob)
    return b"".join([
        struct.pack("<4sII", b"glTF", 2, total),
        struct.pack("<I4s", len(head), b"JSON"), head,
        struct.pack("<I4s", len(blob), b"BIN\0"), bytes(blob),
    ])


def main() -> None:
    token = read_token()
    OUT.mkdir(parents=True, exist_ok=True)
    credits = []
    for key, uid in json.loads((ROOT / "models.json").read_text()).items():
        info = json.loads(get(f"{API}/{uid}"))
        label = (info.get("license") or {}).get("label", "")
        if label not in LICENSES:
            sys.exit(f"{key}: ライセンスが対象外です({label or '不明'})")
        credits.append(dict(
            key=key, name=info["name"], url=info["viewerUrl"], license=label,
            author=info["user"].get("displayName") or info["user"]["username"],
        ))
        dest = OUT / f"{key}.glb"
        if not dest.exists():
            archive = json.loads(get(f"{API}/{uid}/download", token))["gltf"]
            data = get(archive["url"])  # こちらの URL にはトークンを送らない
            with zipfile.ZipFile(io.BytesIO(data)) as z:
                if sum(i.file_size for i in z.infolist()) > 300e6:
                    sys.exit(f"{key}: 展開後が大きすぎます")
                dest.write_bytes(pack_glb(z))  # 展開せず、メモリ上で読むだけ
        print(f"{key:10} {dest.stat().st_size / 1e6:5.1f} MB  {info['name']} / {label}")
    (OUT / "credits.json").write_text(json.dumps(credits, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    main()
