#!/usr/bin/env python3
"""単語帳 PDF(1ページ=1語のカード。同じカードが3面付けで3回並ぶ)から単語 JSON を作る。

使い方(標準ライブラリだけ。pdftotext が要る):
    uv run --no-project data/extract_unit6_1.py <pdf> [出力.json] [--title "表題"]
    例: uv run --no-project data/extract_unit6_1.py "FC_Unit 6-1_PDF.pdf" data/unit6_1.json

出力: [{"id","word","pos","pos_group","ipa","def_en","ja","ja_list"}, ...]
  - 同じ語の複数コピーは、項目ごとに「多数決(同数なら長い方)」で1つにまとめる
    (コピーによって発音記号が抜けたり、(prep.)/(prep) のように表記が揺れるため)。
  - 取れなかった項目は "" (ja_list は []) のまま残し、標準エラーに欠けを数えて出す。
著作物なので、この出力は data/(.gitignore 済み)の中だけに置く。
"""
import json
import re
import subprocess
import sys
from collections import Counter, OrderedDict
from pathlib import Path

POS_TOKEN = r"(?:n|v|adj|adv|prep|conj|pron|det|int|phr|phrase|aux)"
POS_BODY = rf"{POS_TOKEN}(?:[./ ]*{POS_TOKEN})*\.?"
POS_GROUPS = rf"((?:\(\s*{POS_BODY}\s*\)\s*)+)"                         # 「(n./v.)」や「(n.)(v.)」(丸かっこが並ぶ)
RE_POS_ONLY = re.compile(rf"^{POS_GROUPS}$", re.I)                       # 「(n./v.)」だけの行
RE_HEAD_POS = re.compile(rf"^(.+?)\s*{POS_GROUPS}$", re.I)                # 「Complex (adj.)」「Desire (n.)(v.)」
RE_HEAD_ONLY = re.compile(r"^[A-Za-z][A-Za-z' \-]*$")                    # 次の行が (pos) の見出し
RE_CJK = re.compile(r"[\u3040-\u30ff\u3400-\u9fff\uff00-\uffef]")
RE_IPA = re.compile(r"[\u0250-\u02ff\u014b\u00e6\u03b8\u00f0]")           # IPA 拡張・修飾文字・ŋ æ θ ð


def pdf_pages(pdf: Path) -> list[str]:
    out = subprocess.run(["pdftotext", str(pdf), "-"], check=True, capture_output=True, text=True).stdout
    return out.split("\f")[:-1] if out.endswith("\f") else out.split("\f")


POS_FIX = {"commit": "v."}  # Unit 7-1 の資料は、動詞の Commit を (n.) と誤記している
# 資料のページの文字が行ごとに崩れて取れる定義(「a / complete / change / somebody/something / in」の順)を、正しい語順に直す
DEF_FIX = {"transformation": "a complete change in somebody/something", "transformational": "a complete change in somebody/something"}


def norm_pos(raw: str) -> str:
    """表記の揺れ((prep) と (prep.)、phr.v. と v.phr.)を、見た目の整った形にそろえる。"""
    s = "/".join(re.findall(r"\(\s*([^)]*?)\s*\)", raw)) or raw  # 「(n.)(v.)」→「n./v.」
    s = s.strip().lower().replace(" ", "")
    if re.fullmatch(r"(phr\.v\.?|v\.phr\.?)", s):
        return "v.phr."
    parts = [p for p in re.split(r"[./]", s) if p]
    return "/".join(p + "." for p in parts)  # ["n","v"] -> "n./v."


def pos_group(pos: str) -> str:
    """誤答選択肢の「同じ品詞」判定用の大分類。n./v. のような兼用は先頭を採る。"""
    first = re.split(r"[./]", pos)[0]
    return {"v": "verb", "n": "noun", "adj": "adj", "adv": "adv", "prep": "prep", "phr": "phrase"}.get(
        first, "phrase" if "phr" in pos else first)


def parse_card(text: str):
    """1ページ=1枚のカードを解釈して dict を返す。見出しが見つからなければ None(表紙など)。"""
    lines = [l.strip() for l in text.splitlines() if l.strip()]
    head_i = word = pos = None
    for i, l in enumerate(lines):
        m = RE_HEAD_POS.match(l)
        if m and not RE_CJK.search(l) and not RE_IPA.search(l):
            head_i, word, pos = i, m.group(1).strip(), m.group(2)
            break
        if RE_HEAD_ONLY.match(l) and i + 1 < len(lines) and RE_POS_ONLY.match(lines[i + 1]):
            head_i, word, pos = i + 1, l, RE_POS_ONLY.match(lines[i + 1]).group(1)
            break
    if head_i is None:
        return None
    ipa, ja, en = "", [], []
    for i, l in enumerate(lines):
        if i == head_i or (i == head_i - 1 and head_i > 0 and RE_HEAD_ONLY.match(l) and RE_POS_ONLY.match(lines[head_i])):
            continue
        if RE_CJK.search(l):
            ja.append(l)                      # 行が折れる(「作動|する」)ので、あとで空白なしでつなぐ
        elif RE_IPA.search(l) and not re.search(r"[A-Z]", l):
            ipa = l
        elif i > head_i:
            en.append(l)                      # 英語の定義(折れ行は空白でつなぐ)
    return {"word": word, "pos": POS_FIX.get(word.lower(), norm_pos(pos)), "ipa": ipa,
            "def_en": DEF_FIX.get(word.lower(), " ".join(en).replace("  ", " ")), "ja": "".join(ja).replace("~", "〜")}  # ASCII の ~ は 〜 にそろえる


def split_ja(ja: str) -> list[str]:
    """「、」で分ける。ただし全角かっこ内の「、」では分けない。"""
    ja = re.sub(r"\s*\((?:名|動|形|副)\)\s*", "、", ja)  # 「(名) 見積り(動) 見積もる」の品詞札は区切りにして捨てる
    out, buf, depth = [], "", 0
    for ch in ja:
        depth += ch == "（"
        depth -= ch == "）" and depth > 0
        if ch == "、" and depth == 0:
            out.append(buf.strip()), (buf := "")
        else:
            buf += ch
    return [x for x in out + [buf.strip()] if x]


def vote(values: list[str]) -> str:
    vals = [v for v in values if v]
    if not vals:
        return ""
    best = Counter(vals).most_common()
    top = [v for v, c in best if c == best[0][1]]
    return max(top, key=len)


def slug(s: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")


def main(argv: list[str]) -> int:
    args = [a for a in argv[1:] if not a.startswith("--")]
    if not args:
        print(__doc__)
        return 2
    pdf = Path(args[0])
    out = Path(args[1]) if len(args) > 1 else pdf.with_suffix(".json")
    pages = pdf_pages(pdf)
    cards, skipped = OrderedDict(), []
    for pno, text in enumerate(pages, 1):
        c = parse_card(text)
        if c is None:
            skipped.append(pno)
            continue
        # 同じ見出し・品詞でも訳が違えば別の語義(Commit「約束する」と「犯す」)。コピーの揺れは空白だけなので訳で分ける
        cards.setdefault((c["word"].lower(), pos_group(c["pos"]), re.sub(r"\s", "", c["ja"])), []).append((pno, c))
    words = []
    for (_, grp, _), copies in cards.items():
        cs = [c for _, c in copies]
        w = {"word": vote([c["word"] for c in cs]), "pos": vote([c["pos"] for c in cs]), "ipa": vote([c["ipa"] for c in cs]),
             "def_en": vote([c["def_en"] for c in cs]), "ja": vote([c["ja"] for c in cs])}
        w["pos_group"], w["ja_list"], w["_copies"] = grp, split_ja(w["ja"]), [p for p, _ in copies]
        words.append(w)
    heads = Counter(s for s, _ in {(slug(w["word"]), w["pos_group"]) for w in words})  # 見出しごとの品詞の種類数
    for w in words:  # 見出しが同じで品詞違い(Function n./v.)は id に品詞を付けて区別する
        s = slug(w["word"])
        w["id"] = s if heads[s] == 1 else f"{s}-{w['pos_group']}"
    seen = Counter()
    for w in words:  # 品詞も同じ別語義は連番(commit, commit-2)
        seen[w["id"]] += 1
        if seen[w["id"]] > 1:
            w["id"] += f"-{seen[w['id']]}"
    keys = ["id", "word", "pos", "pos_group", "ipa", "def_en", "ja", "ja_list"]
    out.write_text(json.dumps([{k: w[k] for k in keys} for w in words], ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    # 報告(標準エラー)
    print(f"ページ {len(pages)} / 語 {len(words)} / 見出しなしのページ {skipped}", file=sys.stderr)
    for w in words:
        miss = [k for k in ("pos", "ipa", "def_en", "ja") if not w[k]]
        n = len(w["_copies"])
        print(f"  {w['id']:<16} copies={n} pages={w['_copies']} 欠け={miss or '-'}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
