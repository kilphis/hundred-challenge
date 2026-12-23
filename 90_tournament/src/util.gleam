//// 小さな道具(時刻・連番・秘密の token)

import gleam/list

@external(erlang, "tournament_ffi", "now_ms")
pub fn now_ms() -> Int

/// token などに使う、暗号用の乱数からの16進文字列(1バイト = 2文字)
@external(erlang, "tournament_ffi", "rand_hex")
pub fn rand_hex(bytes: Int) -> String

/// 接続の番号などに使う、重ならない正の整数
@external(erlang, "tournament_ffi", "unique")
pub fn unique() -> Int

/// from 以上 to 未満の整数の列(to <= from なら空)
pub fn seq(from: Int, to: Int) -> List(Int) {
  case from >= to {
    True -> []
    False -> [from, ..seq(from + 1, to)]
  }
}

pub fn at(items: List(a), i: Int) -> Result(a, Nil) {
  items |> list.drop(i) |> list.first
}
