-- 貸出 DB への問い。`-- name: id | 見出し` で1つの問いが始まる。
-- ページの「SQL 実験場」に並び、sqlite3 books.sqlite < ... でもそのまま動く。
-- ★ は あなたの番(中身は空。SQL を書いてここに足す)。

-- name: intro | 自己紹介の一文(ページの上に出る)
WITH latest AS (SELECT max(loaned_on) AS d FROM loans),
recent AS (
  SELECT l.* FROM loans l, latest WHERE l.loaned_on >= date(latest.d, '-180 day')
),
top_field AS (
  SELECT n.name AS name, count(*) AS k
  FROM recent r JOIN ndc n ON n.code = substr(r.ndc, 1, 2)
  GROUP BY n.name ORDER BY k DESC LIMIT 1
),
repeat_book AS (
  SELECT b.title AS title, count(*) AS k
  FROM loans l JOIN books b USING (book_id)
  GROUP BY l.book_id ORDER BY k DESC, b.title LIMIT 1
)
SELECT '直近半年で ' || (SELECT count(*) FROM recent) || ' 冊借りていて、いちばん多い分野は「'
       || name || '」(' || k || ' 冊)です。' AS 一文 FROM top_field
UNION ALL
SELECT 'いちばん何度も借りたのは『' || title || '』で、' || k || ' 回です。' FROM repeat_book;

-- name: peek | はじめの10件(loans)
SELECT * FROM loans ORDER BY loaned_on DESC, no LIMIT 10;

-- name: by_field | 分野(2桁)別の貸出数
SELECT n.code AS 分類, n.name AS 分野, count(*) AS 貸出数
FROM loans l JOIN ndc n ON n.code = substr(l.ndc, 1, 2)
GROUP BY n.code, n.name
ORDER BY 貸出数 DESC;

-- name: by_month | 月ごとの貸出数
SELECT substr(loaned_on, 1, 7) AS 月, count(*) AS 貸出数
FROM loans GROUP BY 月 ORDER BY 月;

-- name: repeats | 2回以上借りた本
SELECT b.title AS 書名, count(*) AS 回数, min(l.loaned_on) AS 初回, max(l.loaned_on) AS 最後
FROM loans l JOIN books b USING (book_id)
GROUP BY l.book_id HAVING count(*) >= 2
ORDER BY 回数 DESC, 書名;

-- name: big_days | 1日に3冊以上借りた日
SELECT loaned_on AS 日, count(*) AS 冊数, group_concat(substr(b.title, 1, 14), ' / ') AS 書名
FROM loans l JOIN books b USING (book_id)
GROUP BY loaned_on HAVING count(*) >= 3
ORDER BY 冊数 DESC;

-- name: mine1 | ★ 数学(41)のなかで、いちばん多い3桁の分類は?
-- ヒント: substr(ndc, 1, 3) と WHERE substr(ndc, 1, 2) = '41'

-- name: mine2 | ★ 借りた日と次に借りた日のあいだが、いちばん空いたのはいつ?
-- ヒント: 窓関数 lag(loaned_on) OVER (ORDER BY loaned_on)、日数の差は julianday()

-- name: mine3 | ★ 同じ日に、ちがう「類」(1桁)の本を借りた日は?
-- ヒント: GROUP BY loaned_on して count(DISTINCT substr(ndc, 1, 1))
