# /// script
# requires-python = ">=3.11"
# dependencies = ["playwright"]
# ///
"""parts/*.js(コードで組んだ Three.js のモデル)を .glb に書き出し、data.js を作る。API は使わない。

  uv run make_models.py     # 手元の Chrome を裏で使う
"""
import base64
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent
CDN = "https://cdn.jsdelivr.net/npm/three@0.128.0"
NAMES = {
    "cat_sitting": "猫",
    "sparrow": "スズメ",
    "monstera_pot": "鉢植え",
    "cafe_chair": "いす",
    "cafe_table": "テーブル",
    "bookshelf": "本棚",
    "cake_case": "ケーキのショーケース",
    "coffee_set": "コーヒーセット",
    "espresso_machine": "エスプレッソマシン",
    "pendant_lamp": "つり下げ照明",
    "street_lamp": "街灯",
}

# GLTFExporter(r128)に渡す前の下ごしらえ
EXPORT_JS = """
async (name) => {
  const root = window.MODELS[name]();
  root.updateMatrixWorld(true);

  // ① InstancedMesh は書き出されないので、1個ずつの Mesh に展開する
  const instanced = [];
  root.traverse((o) => { if (o.isInstancedMesh) instanced.push(o); });
  for (const im of instanced) {
    const group = new THREE.Group();
    group.position.copy(im.position); group.quaternion.copy(im.quaternion); group.scale.copy(im.scale);
    const cache = new Map();
    for (let i = 0; i < im.count; i++) {
      let material = im.material;
      if (im.instanceColor) {
        const c = new THREE.Color().fromArray(im.instanceColor.array, i * 3);
        const key = c.getHexString();
        if (!cache.has(key)) { const m = im.material.clone(); m.color.multiply(c); cache.set(key, m); }
        material = cache.get(key);
      }
      const mesh = new THREE.Mesh(im.geometry, material);
      im.getMatrixAt(i, mesh.matrix);
      mesh.matrix.decompose(mesh.position, mesh.quaternion, mesh.scale);
      group.add(mesh);
    }
    im.parent.add(group);
    im.parent.remove(im);
  }

  // ② 素材は「色の指定が見たまま」で作られている。glTF は色をリニアで持つので直す
  const seen = new Set();
  root.traverse((o) => {
    for (const m of [].concat(o.material || [])) {
      if (seen.has(m)) continue;
      seen.add(m);
      if (m.color) m.color.convertSRGBToLinear();
      if (m.emissive) m.emissive.convertSRGBToLinear();
    }
  });

  const glb = await new Promise((done) =>
    new THREE.GLTFExporter().parse(root, done, { binary: true, maxTextureSize: 512 }));
  return await new Promise((done) => {
    const reader = new FileReader();
    reader.onload = () => done(reader.result.split(",")[1]);
    reader.readAsDataURL(new Blob([glb]));
  });
}
"""


def main() -> None:
    questions = []
    (ROOT / "models").mkdir(exist_ok=True)
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="chrome", headless=True)
        for name, answer in NAMES.items():
            page = browser.new_page()
            page.set_content("<!doctype html><meta charset=utf-8>")
            page.add_script_tag(url=f"{CDN}/build/three.min.js")
            page.add_script_tag(url=f"{CDN}/examples/js/exporters/GLTFExporter.js")
            page.add_script_tag(path=ROOT / "parts" / f"{name}.js")
            glb = base64.b64decode(page.evaluate(EXPORT_JS, name))
            (ROOT / "models" / f"{name}.glb").write_bytes(glb)
            page.close()
            questions.append(dict(answer=answer, name=answer, src=f"models/{name}.glb"))
            print(f"{answer}: {len(glb) / 1e6:.1f} MB")
        browser.close()
    body = json.dumps(questions, ensure_ascii=False, indent=1)
    (ROOT / "data.js").write_text(f"// make_models.py が作る。手で直さない\nwindow.QUESTIONS = {body};\n")


if __name__ == "__main__":
    main()
