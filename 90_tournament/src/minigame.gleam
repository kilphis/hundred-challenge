//// 対戦ゲームの差し替え口の共通の型。部品は (a, b, 設定, 乱数) を受け取り、Step を返すだけ。
//// 部屋・表・通信は知らない。結果は必ず 0(a)か 1(b)で、引き分けは返さない。

import gleam/dict.{type Dict}
import gleam/json.{type Json}
import gleam/option.{type Option, None}

/// 画面へ送る「きっかけ」。kind は reveal など、data はその付帯情報
pub type Cue {
  Cue(kind: String, data: List(#(String, Json)))
}

pub type Outcome {
  Outcome(winner: Int, reason: String, score: #(Int, Int))
}

pub type Step(state) {
  Step(state: state, cues: List(Cue), result: Option(Outcome))
}

/// ボットが動く時刻の計画。started から bot_delay(min..max) の (stage+1)/stages の所で1手。
/// 1手で終わるゲームは stage=0・stages=1、段階を踏むゲームは stage=いまの手数
pub type BotPlan {
  BotPlan(started: Int, n: Int, min_ms: Int, max_ms: Int, stage: Int, stages: Int)
}

/// 試合の部品を作るときに渡す材料。seed=この試合の乱数、tseed=大会の乱数(大会内で同じ)、
/// slot=不戦でない試合の通し番号、opts=ロビーで選んだ設定(ゲームごと。例 deck)
pub type Ctx {
  Ctx(seed: Int, now: Int, tseed: Int, slot: Int, opts: Dict(String, String))
}

/// ロビーで選べる設定の1項目(ゲームごと)。choices の id が値
pub type Choice {
  Choice(id: String, label: String)
}

pub type Opt {
  Opt(key: String, value: String, choices: List(Choice))
}

// ---- 部品が共通で使う小物 ----

/// 2人の組の、side(0/1)の側の値
pub fn get(t: #(a, a), side: Int) -> a {
  case side {
    0 -> t.0
    _ -> t.1
  }
}

pub fn put(t: #(a, a), side: Int, v: a) -> #(a, a) {
  case side {
    0 -> #(v, t.1)
    _ -> #(t.0, v)
  }
}

/// 何も起きなかった Step
pub fn nothing(s: state) -> Step(state) {
  Step(s, [], None)
}

pub fn int_max0(x: Int) -> Int {
  case x < 0 {
    True -> 0
    False -> x
  }
}
