# /// script
# requires-python = ">=3.10"
# ///
"""history.txt から books.sqlite を作る。`uv run db/build.py`(このフォルダのどこからでも)。

やること: 読む → 本と貸出に分ける → schema.sql の表に入れる。
SQL を書くのは queries.sql の側。ここは「入れる」だけ。
"""
import csv, sqlite3
from pathlib import Path

HERE = Path(__file__).resolve().parent      # .../db
ROOT = HERE.parent                          # 日のフォルダ(名前が変わっても動く)
SRC = ROOT / "history.txt"
OUT = ROOT / "books.sqlite"


def split_title_author(s: str):
    """'書名 / 著者名' を最初の ' / ' で分ける。無ければ著者は NULL。"""
    if " / " in s:
        t, a = s.split(" / ", 1)
        return t.strip(), a.strip()
    return s.strip(), None


def main():
    OUT.unlink(missing_ok=True)
    con = sqlite3.connect(OUT)
    con.executescript((HERE / "schema.sql").read_text(encoding="utf-8"))

    for line in (HERE / "ndc.tsv").read_text(encoding="utf-8").splitlines():
        code, name = line.split("\t")
        con.execute("INSERT INTO ndc VALUES (?, ?)", (code, name))

    with SRC.open(encoding="utf-8-sig", newline="") as f:     # 先頭に BOM がある
        rows = list(csv.reader(f, delimiter="\t"))
    header, rows = rows[0], rows[1:]
    assert header[0] == "No" and header[-1] == "貸出日", header

    # 外部キーがあるので、本を先に入れてから貸出を入れる
    books, loans = {}, []
    for r in rows:
        if not r or not r[0].strip():
            continue
        no, tl, volume, call_no, book_id, day = [c.strip() for c in r]
        books.setdefault(book_id, split_title_author(tl))
        loans.append((int(no), book_id, volume or None, call_no,
                      call_no.split("/")[0], day.replace("/", "-")))
    nloans = len(loans)
    con.executemany("INSERT INTO books VALUES (?,?,?)",
                    [(k, *v) for k, v in books.items()])
    con.executemany("INSERT INTO loans VALUES (?,?,?,?,?,?)", loans)
    con.commit()

    # 検査: 分類が ndc 表に無い貸出(あれば ndc.tsv に足す)
    miss = con.execute(
        "SELECT DISTINCT substr(ndc,1,2) FROM loans "
        "WHERE substr(ndc,1,2) NOT IN (SELECT code FROM ndc)"
    ).fetchall()
    print(f"books={len(books)} loans={nloans} -> {OUT.name}")
    if miss:
        print("ndc.tsv に無い2桁:", [m[0] for m in miss])
    con.close()


main()
