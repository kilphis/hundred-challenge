//// 人ごとの「つながり方」の記録。ホストが、接続待ちの原因を見分けるための事実だけを持つ。
//// 判断(文言)は画面側 web/diag.js。ここは観測した事実(時刻・回数・画面が報告した状態)だけ。

import gleam/json.{type Json}

pub type Link {
  Link(
    /// いま生きている接続の数
    conns: Int,
    /// 部屋に入ってから、つなぎ直した回数(最初の接続も数える)
    binds: Int,
    /// サーバーが最後に接続の切れを見た時刻(0 = まだ無い)
    last_detach: Int,
    /// 画面の報告: "visible" | "hidden" | ""(未報告)
    vis: String,
    vis_at: Int,
    /// 画面の報告: ブラウザが「回線あり」と言っているか
    online: Bool,
    /// 直近の切断について、つなぎ直した画面が教えてくれたこと(drop_at = 0 は無し)
    drop_at: Int,
    drop_code: Int,
    drop_hidden: Bool,
    drop_online: Bool,
    drop_ms: Int,
  )
}

pub fn new() -> Link {
  Link(0, 0, 0, "", 0, True, 0, -1, False, True, 0)
}

/// 接続が結ばれた。conns は実際の数(乗っ取りで古い接続が外れた分も反映する)
pub fn bound(l: Link, conns: Int) -> Link {
  Link(..l, conns: conns, binds: l.binds + 1)
}

pub fn detached(l: Link, conns: Int, now: Int) -> Link {
  Link(..l, conns: conns, last_detach: now)
}

/// hb に載ってくる画面の状態。変わったら True(ホストの画面を更新する)
pub fn report(l: Link, vis: String, online: Bool, now: Int) -> #(Link, Bool) {
  let changed = vis != l.vis || online != l.online
  let at = case vis != l.vis {
    True -> now
    False -> l.vis_at
  }
  #(Link(..l, vis: vis, vis_at: at, online: online), changed)
}

pub fn dropped(l: Link, code: Int, hidden: Bool, online: Bool, ms: Int, now: Int) -> Link {
  Link(..l, drop_at: now, drop_code: code, drop_hidden: hidden, drop_online: online, drop_ms: ms)
}

/// ホストの画面へ。seen = 最後に何か届いた時刻
pub fn to_json(l: Link, seen: Int) -> Json {
  json.object([
    #("conns", json.int(l.conns)),
    #("binds", json.int(l.binds)),
    #("detachAt", json.int(l.last_detach)),
    #("seenAt", json.int(seen)),
    #("vis", json.string(l.vis)),
    #("visAt", json.int(l.vis_at)),
    #("online", json.bool(l.online)),
    #("drop", case l.drop_at {
      0 -> json.null()
      _ ->
        json.object([
          #("at", json.int(l.drop_at)),
          #("code", json.int(l.drop_code)),
          #("hidden", json.bool(l.drop_hidden)),
          #("online", json.bool(l.drop_online)),
          #("ms", json.int(l.drop_ms)),
        ])
    }),
  ])
}
