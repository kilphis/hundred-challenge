"""img/catalog.md(素材カタログ)を作る。手で編集しない。`uv run --no-project tools/gen_food.py` の最後に呼ばれる。
  - 各 SVG の見た目の説明は、下の LOOK に書く(絵を直したらここも直す)。
  - どの品目(defs.go の ID)をどの SVG で表すかは、下の STANDS_FOR に書く。
  - defs.go を読んで「絵がまだ無い品目」を自動で洗い出す(品目が増えても漏れない)。
"""
import re
from pathlib import Path

from gen_food import FOODS

ROOT = Path(__file__).resolve().parent.parent

# id -> 見た目(色・形・見分けるコツ)。色は主な色。全部 200x200・背景透明・太い濃色の縁取り+左上に白い光沢。
LOOK = {
    "karubi": "赤い楕円のかたまり(#e2565f)。淡いピンクの霜降り線が横にうねって6本。縁は濃い赤茶。肉の中で一番「霜降り」に見える",
    "rosu": "二重の楕円。外側がクリーム色の脂(#f8e8d2)、内側が濃い赤身(#cc3a43)。細い霜降りが3本。縁取りの脂が目印",
    "tan": "ピンク(#f2a8ac)の薄切りが2枚重なる。表面に細かい白っぽい粒々。奥の1枚はやや濃い。赤くなく淡いのが特徴",
    "harami": "横に細長い帯。暗い赤(#a62d3a)で、斜めの縦筋が細かく入る(繊維)。肉の中で一番暗くて細長い",
    "horumon": "クリーム色の輪っかが2つ(腸の断面)。ピンクの破線模様と光沢。肉のかたまりではなく「輪」で見分ける",
    "liver": "暗い赤紫(#7b2230)のかたまり。小さな黒い穴が点々(血管の断面)。つやの強い光沢。肉の中で一番暗い赤紫",
    "chicken": "黄金色の皮(#f2c46d)に毛穴の点。中に肉色(#f7bba8)の断面が見える。黄色っぽさで鶏と分かる",
    "butabara": "ピンク(#ee8d92)とクリーム色が交互の波打つ横縞7本。赤身と脂の層。縞があれば豚",
    "sausage": "赤橙(#d2573e)のソーセージが2本、平行。斜めの切り込みが4本ずつ。ハイライト付き",
    "ebi": "橙色(#f59a58)のエビが C の字に曲がる。縞模様・扇形の尾・長い触角・黒い目。海鮮はこれだけ",
    "piman": "緑(#53b04c)の縦長で、下がへこんだハート形に近い。上にへた。中央に縦の筋",
    "tamanegi": "紫がかった白(#f2dff0 / #f8ecf7)の同心の楕円が5重(輪切り)。縁は薄い紫",
    "shiitake": "茶色(#8a5a3b)の丸い傘に、放射状の白い割れ目(花しいたけ)。縁に点線",
    "corn": "黄色(#f9d84e)の粒が5段×9列並んだ、斜め(-14°)の太い円筒。丸みの強い長方形",
    "gohan": "青(#3b6fa6)の茶碗に白いごはんの山盛り。米粒の楕円が散る。〆・主食に使う",
    "lemon": "黄色(#f4dd3a)の輪切り。放射状に8本の筋(薄黄)。中心に小さな丸",
}

# id -> この絵で表せる defs.go の品目ID。(絵ID, 備考) の形。備考があれば「代用」扱い。
STANDS_FOR = {
    "tanshio": ("tan", ""),
    "karubi": ("karubi", ""),
    "harami": ("harami", ""),
    "rosu": ("rosu", ""),
    "butatoro": ("butabara", "代用。豚トロ専用の絵は無い(縞が豚バラ寄り)"),
    "torimomo": ("chicken", ""),
    "wiener": ("sausage", ""),
    "hormone": ("horumon", ""),
    "mino": ("horumon", "代用。ミノ専用の絵は無い"),
    "rebaa": ("liver", ""),
    "shimacho": ("horumon", "代用。シマチョウ専用の絵は無い"),
    "rice": ("gohan", ""),
}

# 絵はあるが、いまの defs.go に品目が無いもの(野菜盛りの中身にする・品目を足す、などの候補)
NOTES = {
    "piman": "「野菜盛り」の中身にできる(piman+tamanegi+shiitake を並べる)",
    "tamanegi": "「野菜盛り」の中身にできる",
    "shiitake": "「野菜盛り」の中身にできる",
    "corn": "品目を足すなら使える",
    "ebi": "品目を足すなら使える(海鮮)",
    "lemon": "タン塩に添える等。単独の品目ではない",
}


def defs_items():
    src = (ROOT / "defs.go").read_text(encoding="utf-8")
    return re.findall(r'\{"(\w+)",\s*"([^"]+)"(?:,\s*"[^"]*")?,\s*"([^"]+)"\}', src)


def main():
    items = defs_items()
    svg_ids = {f[0] for f in FOODS}
    ids = {i[0] for i in items}
    out = ["# 素材カタログ(焼肉マッチングの SVG)", "",
           "`uv run --no-project tools/gen_food.py` が作る。**手で編集しない**(説明は `tools/gen_catalog.py` の `LOOK` / `STANDS_FOR`)。",
           "",
           "> 注意: 画面(`web/`)が実際に使う肉アイコンは `web/icons.js`(48x48 の簡素な版)。このカタログの `img/*.svg` は描き込んだ版で、いまは画面に入っていない。", "",
           "一覧で目で見る → `img/sheet.html`。全部 `viewBox 0 0 200 200`・背景透明・外部素材なし。",
           "画面に出すときは `web/` にコピーして `<img src=\"/img/xxx.svg\">`(`go:embed` の対象は `web/` だけ)。", "",
           "## 画面の品目(defs.go)→ どの絵を使うか", "",
           "| 品目ID | 名前 | 使う絵 | 状態 |", "|---|---|---|---|"]
    for iid, name, _ in items:
        if iid in STANDS_FOR:
            f, note = STANDS_FOR[iid]
            out.append(f"| `{iid}` | {name} | `img/{f}.svg` | {note or '対応済み'} |")
        else:
            out.append(f"| `{iid}` | {name} | - | **絵が無い**(`gen_food.py` に描く) |")
    stale = [k for k, (f, _) in STANDS_FOR.items() if f not in svg_ids]
    if stale:
        out += ["", f"> 警告: `STANDS_FOR` が存在しない絵を指している: {', '.join(stale)}"]
    out += ["", "## 絵の一覧", "", "| 絵 | 名前 | 種類 | 見た目 | 使い道 |", "|---|---|---|---|---|"]
    for fid, name, kind, _ in FOODS:
        users = [k for k, (f, _) in STANDS_FOR.items() if f == fid and k in ids]
        use = "、".join(f"`{u}`" for u in users) if users else NOTES.get(fid, "未使用")
        out.append(f"| `{fid}.svg` | {name} | {kind} | {LOOK.get(fid, '(説明なし)')} | {use} |")
    missing = [fid for fid in svg_ids if fid not in LOOK]
    if missing:
        out += ["", f"> 警告: `LOOK` に説明が無い絵: {', '.join(missing)}"]
    out += ["", "## 絵を足す・直すとき", "",
            "1. `tools/gen_food.py` に関数を足して `FOODS` に1行(id・名前・種類・関数)。直すときはその関数だけ読む。",
            "2. `tools/gen_catalog.py` の `LOOK`(見た目)と `STANDS_FOR`(どの品目に使うか)を書く。",
            "3. `uv run --no-project tools/gen_food.py` で SVG・`sheet.html`・このカタログが全部更新される。",
            "4. 描き方の約束: 200x200、背景透明、濃い色の縁取り(太さ3〜4)、左上に白い楕円の光沢(`shine`)、形は `blob` で少し歪ませる。"]
    (ROOT / "img" / "catalog.md").write_text("\n".join(out) + "\n", encoding="utf-8")
    print(f"catalog.md を書き出した(品目 {len(items)}、絵 {len(FOODS)}、未対応 {sum(1 for i in items if i[0] not in STANDS_FOR)})")


if __name__ == "__main__":
    main()
