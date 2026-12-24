# /// script
# requires-python = ">=3.11"
# ///
"""quiz.json のモデルを Sketchfab の Download API で取ってくる。

  uv run fetch.py          # 足りない品目だけ取る
  → models/<uid>/(glTF 一式)と data.js(アプリが読む出題データ)を作る

トークンは .env の SKETCHFAB_TOKEN(git に入らない)。
"""
import io
import json
import os
import shutil
import subprocess
import sys
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
MODELS = ROOT / "models"
API = "https://api.sketchfab.com/v3/models"
MAX_ZIP_MB = 60     # これより大きい配布ファイルは次の候補へ
MAX_MODEL_MB = 12   # テクスチャを縮めたあとの上限(公開 repo に入れるため)
TEXTURE_PX = 1024
LICENSES = {"cc0", "by"}  # 再配布できるものだけ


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
    headers = {"User-Agent": "shadow-quiz"}
    if token:
        headers["Authorization"] = f"Token {token}"
    with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=120) as r:
        return r.read()


def size_mb(folder: Path) -> float:
    return sum(f.stat().st_size for f in folder.rglob("*") if f.is_file()) / 1e6


def download(uid: str, token: str) -> dict | None:
    """1つのモデルを models/<uid>/ に置き、クレジット付きの情報を返す。使えなければ None。"""
    info = json.loads(get(f"{API}/{uid}"))
    license_info = info.get("license") or {}
    slug = license_info.get("slug", "")
    if slug not in LICENSES:
        print(f"   ライセンスが対象外: {slug or '不明'}")
        return None
    meta = dict(
        uid=uid,
        name=info["name"],
        author=info["user"].get("displayName") or info["user"]["username"],
        authorUrl=info["user"]["profileUrl"],
        url=info["viewerUrl"],
        license=license_info.get("label", slug),
        src=f"models/{uid}/scene.gltf",
    )
    folder = MODELS / uid
    if (folder / "scene.gltf").exists():
        return meta

    # ① 期限つきのダウンロード URL をもらう(ここだけトークンが要る)
    archive = json.loads(get(f"{API}/{uid}/download", token))["gltf"]
    if archive["size"] > MAX_ZIP_MB * 1e6:
        print(f"   大きすぎる: {archive['size'] / 1e6:.0f} MB")
        return None
    # ② その URL から zip を落とす(こちらはトークンを送らない)
    data = get(archive["url"])

    tmp = MODELS / f"{uid}.part"
    shutil.rmtree(tmp, ignore_errors=True)
    tmp.mkdir(parents=True)
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        if sum(i.file_size for i in z.infolist()) > 300e6:
            print("   展開後が大きすぎる")
            shutil.rmtree(tmp)
            return None
        z.extractall(tmp)
    for image in tmp.rglob("*"):
        if image.suffix.lower() in (".png", ".jpg", ".jpeg") and needs_shrink(image):
            subprocess.run(["sips", "-Z", str(TEXTURE_PX), str(image)], capture_output=True)
    if not (tmp / "scene.gltf").exists() or size_mb(tmp) > MAX_MODEL_MB:
        print(f"   使えない(展開後 {size_mb(tmp):.0f} MB)")
        shutil.rmtree(tmp)
        return None
    tmp.rename(folder)
    return meta


def needs_shrink(image: Path) -> bool:
    out = subprocess.run(["sips", "-g", "pixelWidth", "-g", "pixelHeight", str(image)],
                         capture_output=True, text=True).stdout
    sizes = [int(line.split(":")[1]) for line in out.splitlines() if "pixel" in line]
    return bool(sizes) and max(sizes) > TEXTURE_PX


def write_data(questions: list[dict]) -> None:
    body = json.dumps(questions, ensure_ascii=False, indent=1)
    (ROOT / "data.js").write_text(f"// fetch.py が作る。手で直さない\nwindow.QUESTIONS = {body};\n")


def main() -> None:
    token = read_token()
    quiz = json.loads((ROOT / "quiz.json").read_text())
    questions, missing = [], []
    for item in quiz:
        print(item["answer"])
        for c in item["candidates"]:
            try:
                meta = download(c["uid"], token)
            except urllib.error.HTTPError as e:
                if e.code in (401, 403):
                    sys.exit(f"   トークンが通りません(HTTP {e.code})。.env を確かめてください")
                if e.code == 429:
                    write_data(questions)
                    sys.exit("   回数の上限に当たりました。時間を置いて、もう一度 uv run fetch.py")
                print(f"   HTTP {e.code}")
                continue
            except (urllib.error.URLError, KeyError, zipfile.BadZipFile) as e:
                print(f"   取得できない: {e}")
                continue
            if meta:
                questions.append(dict(answer=item["answer"], **meta))
                print(f"   OK {meta['name']}({size_mb(MODELS / meta['uid']):.1f} MB)")
                break
        else:
            missing.append(item["answer"])
    write_data(questions)
    print(f"\n{len(questions)} 問できました。models/ は合計 {size_mb(MODELS):.0f} MB" if questions else "\n1問も取れませんでした")
    if missing:
        print("取れなかった品目:", "、".join(missing))


if __name__ == "__main__":
    main()
