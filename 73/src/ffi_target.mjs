// ゲートの「to=」(元の行き先)の検査。DOM にも chrome にも触らない純粋な関数。
// ブラウザが実際に移動するときと同じ URL の解析(WHATWG)で調べる。
// 自前の文字列検査だと `https://evil.com\@x.com` のような書き方で食い違い、
// 任意のサイトへ飛ばすオープンリダイレクトになる。

/** 対象ドメイン(サブドメイン含む)の http(s) だけ通す。通れば正規化した URL、だめなら "" */
export function safe_target(raw, domainsCsv) {
  let url;
  try {
    url = new URL(raw);
  } catch {
    return "";
  }
  if (url.protocol !== "https:" && url.protocol !== "http:") return "";
  if (url.username || url.password) return "";
  const host = url.hostname.toLowerCase().replace(/\.$/, "");
  const ok = domainsCsv.split(",").some((d) => host === d || host.endsWith("." + d));
  return ok ? url.href : "";
}

/** location.search から、最初の「to=」より後ろ全部(& を含む元 URL の続きごと)を取り出す */
export function extract_to(search) {
  const m = /[?&]to=/.exec(search);
  if (!m) return "";
  const tail = search.slice(m.index + m[0].length);
  // 念のため、丸ごと % エンコードされていたら戻す
  if (/^https?%3A/i.test(tail)) {
    try {
      return decodeURIComponent(tail);
    } catch {
      return "";
    }
  }
  return tail;
}
