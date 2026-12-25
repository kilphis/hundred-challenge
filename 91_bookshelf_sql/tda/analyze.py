# /// script
# requires-python = ">=3.10"
# dependencies = ["ripser", "numpy"]
# ///
"""貸出履歴にパーシステントホモロジーをかける。`uv run tda/analyze.py`(どこからでも)。

点 = 1回の貸出(137個)。2点の距離を「時間」と「分野」の2つから作る:
    距離 = sqrt( (日数の差 / DAYS_UNIT)^2 + (分類の木の距離)^2 )
  分類の木の距離 = 分類番号の頭3桁を比べて、頭から一致した桁数 k を引いた 3-k(0〜3)
    例  411.6 と 411.35 → 0(3桁とも同じ)  411 と 415 → 1(頭2桁が同じ)
        411 と 427 → 2   411 と 913 → 3
  DAYS_UNIT 日離れると、分類が1段違うのと同じ遠さ。
出力: ../tda.json(ページが読む)
"""
import json, sqlite3
from datetime import date
from pathlib import Path

import numpy as np
from ripser import ripser

ROOT = Path(__file__).resolve().parent.parent
DAYS_UNIT = 60      # 何日で分類1段ぶんとみなすか(ここを変えると結果が変わる)


def ndc3(code: str) -> str:
    """'7.64' のような頭が1桁・2桁の分類も、3桁に揃える('007' にする)。"""
    head = code.split(".")[0]
    return head.zfill(3)


def tree_dist(a: str, b: str) -> int:
    k = 0
    while k < 3 and a[k] == b[k]:
        k += 1
    return 3 - k


def load():
    con = sqlite3.connect(ROOT / "books.sqlite")
    rows = con.execute(
        "SELECT l.no, b.title, l.ndc, l.loaned_on FROM loans l "
        "JOIN books b USING(book_id) ORDER BY l.loaned_on, l.no").fetchall()
    con.close()
    return rows


def distance_matrix(rows, days_unit):
    n = len(rows)
    days = np.array([date.fromisoformat(r[3]).toordinal() for r in rows], float)
    codes = [ndc3(r[2]) for r in rows]
    D = np.zeros((n, n))
    for i in range(n):
        for j in range(i + 1, n):
            dt = abs(days[i] - days[j]) / days_unit
            D[i, j] = D[j, i] = float(np.hypot(dt, tree_dist(codes[i], codes[j])))
    return D


def main():
    rows = load()
    D = distance_matrix(rows, DAYS_UNIT)
    dgms = ripser(D, distance_matrix=True, maxdim=1)["dgms"]
    h0 = [[float(b), float(d)] for b, d in dgms[0] if np.isfinite(d)]
    h0_inf = int(sum(1 for _, d in dgms[0] if not np.isfinite(d)))
    h1 = [[float(b), float(d)] for b, d in dgms[1]]
    h1.sort(key=lambda x: x[1] - x[0], reverse=True)
    out = {
        "points": len(rows), "days_unit": DAYS_UNIT,
        "h0": sorted(h0, key=lambda x: -x[1]), "h0_infinite": h0_inf,
        "h1": h1,
        "dmax": float(D.max()),
    }
    (ROOT / "tda.json").write_text(json.dumps(out, ensure_ascii=False), encoding="utf-8")
    print(f"点={len(rows)}  H0(有限)={len(h0)} 本 + 無限{h0_inf} 本  H1={len(h1)} 本")
    print("H1 の長い順(誕生, 死亡, 長さ):")
    for b, d in h1[:10]:
        print(f"  {b:.2f} {d:.2f}  {d-b:.2f}")
    print("H0 の長い順(死亡の大きい順):", [round(d, 2) for _, d in out["h0"][:8]])


main()
