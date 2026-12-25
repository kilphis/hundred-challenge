-- 貸出履歴の DB。history.txt(1行=1回の貸出)を、本そのものと貸出の2つに分ける。
-- 同じ本を何度借りても books は1行、loans が増える。

PRAGMA foreign_keys = ON;

-- 日本十進分類(NDC)。1桁(類)と2桁(綱)。3桁以下は loans.ndc の頭から引く。
CREATE TABLE ndc (
  code TEXT PRIMARY KEY,   -- '4' や '41'
  name TEXT NOT NULL
);

-- 本。書誌ID(大学図書館が付けた番号)が主キー。
CREATE TABLE books (
  book_id TEXT PRIMARY KEY,
  title   TEXT NOT NULL,
  author  TEXT
);

-- 貸出。巻ごとに請求記号が違うので、請求記号は本でなく貸出の側に置く。
CREATE TABLE loans (
  no        INTEGER PRIMARY KEY,   -- history.txt の No(新しい貸出ほど小さい)
  book_id   TEXT NOT NULL REFERENCES books(book_id),
  volume    TEXT,                  -- 巻号(上・下・1・2 など。無ければ NULL)
  call_no   TEXT NOT NULL,         -- 請求記号 例 414.5/Ko,93
  ndc       TEXT NOT NULL,         -- 請求記号のうち分類番号だけ 例 414.5
  loaned_on TEXT NOT NULL          -- 貸出日 YYYY-MM-DD
);
CREATE INDEX loans_book ON loans(book_id);
CREATE INDEX loans_date ON loans(loaned_on);
