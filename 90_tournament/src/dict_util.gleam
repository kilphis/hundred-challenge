//// 文字列の簡単なハッシュ(ボットの出す間合いを人ごとにずらすのに使う)

import gleam/list
import gleam/string

pub fn hash(s: String) -> Int {
  string.to_utf_codepoints(s)
  |> list.fold(7, fn(acc, cp) { { acc * 31 + string.utf_codepoint_to_int(cp) } % 1_000_003 })
}
