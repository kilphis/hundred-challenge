//// 対戦ゲームの差し替え口の共通の型。部品は (a, b, 設定, 乱数) を受け取り、Step を返すだけ。
//// 部屋・表・通信は知らない。結果は必ず 0(a)か 1(b)で、引き分けは返さない。

import gleam/json.{type Json}
import gleam/option.{type Option}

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
