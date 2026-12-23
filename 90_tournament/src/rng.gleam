//// 種つきの乱数(純関数)。抽選・おまかせ・コインはこれだけを使うので、同じ seed なら同じ結果になる

import gleam/int
import gleam/list

fn step(s: Int) -> Int {
  { s * 1_103_515_245 + 12_345 } % 2_147_483_648
}

/// 0 以上 n 未満の値と、次の状態
pub fn below(s: Int, n: Int) -> #(Int, Int) {
  let s2 = step(step(s))
  #({ s2 / 65_536 } % int.max(n, 1), s2)
}

/// 並べ替え。各要素に乱数のキーを付けてキーで整列する
pub fn shuffle(items: List(a), s: Int) -> #(List(a), Int) {
  let #(keyed, s2) =
    list.fold(items, #([], s), fn(acc, item) {
      let #(k, ns) = below(acc.1, 1_000_000)
      #([#(k, item), ..acc.0], ns)
    })
  let sorted = list.sort(list.reverse(keyed), fn(x, y) { int.compare(x.0, y.0) })
  #(list.map(sorted, fn(p) { p.1 }), s2)
}
