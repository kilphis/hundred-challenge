//// 対戦ゲームの登録所。新しいゲームは Game に1行足し、各関数の case に1行ずつ足す。
//// 契約: init / input / tick / pause / view / bot_move / log。部品は部屋・表・通信を知らない。

import gleam/dynamic.{type Dynamic}
import gleam/dict.{type Dict}
import gleam/int
import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option}
import defs
import deck
import make10
import make10_view
import minigame.{type BotPlan, type Ctx, type Opt, type Step, BotPlan, Choice, Opt, Step}
import quiz
import rps
import rps_view
import wordquiz
import wordquiz_view

pub type Game {
  RpsGame(rps.State)
  Make10Game(make10.State)
  WordquizGame(wordquiz.State)
}

/// 選べるゲームの id(ロビーのホストが選ぶ)
pub const ids = ["rps", "make10", "wordquiz"]

/// 先に取る数と1回の制限時間(ms)。部屋の settings と部品の初期値がここから出る
pub fn need_of(id: String) -> Int {
  case id {
    "make10" -> defs.m10_need
    "wordquiz" -> defs.wq_need
    _ -> defs.wins_needed
  }
}

pub fn move_ms_of(id: String) -> Int {
  case id {
    "make10" -> defs.m10_move_ms
    "wordquiz" -> defs.wq_move_ms
    _ -> defs.move_ms
  }
}

pub fn is_known(id: String) -> Bool {
  list.contains(ids, id)
}

/// ゲーム id から部品を作る。知らない id はじゃんけんにする
pub fn init(id: String, ctx: Ctx) -> Game {
  case id {
    "make10" -> Make10Game(make10.init(ctx.seed, ctx.now))
    "wordquiz" -> WordquizGame(wordquiz.init(ctx))
    _ -> RpsGame(rps.init(ctx.seed, ctx.now))
  }
}

fn wrap(step: Step(rps.State)) -> Step(Game) {
  Step(RpsGame(step.state), step.cues, step.result)
}

fn wrap10(step: Step(make10.State)) -> Step(Game) {
  Step(Make10Game(step.state), step.cues, step.result)
}

fn wrapwq(step: Step(wordquiz.State)) -> Step(Game) {
  Step(WordquizGame(step.state), step.cues, step.result)
}

pub fn input(g: Game, side: Int, data: Dynamic, now: Int) -> Step(Game) {
  case g {
    RpsGame(s) -> wrap(rps.input(s, side, data, now))
    Make10Game(s) -> wrap10(make10.input(s, side, data, now))
    WordquizGame(s) -> wrapwq(wordquiz.input(s, side, data, now))
  }
}

pub fn tick(g: Game, now: Int) -> Step(Game) {
  case g {
    RpsGame(s) -> wrap(rps.tick(s, now))
    Make10Game(s) -> wrap10(make10.tick(s, now))
    WordquizGame(s) -> wrapwq(wordquiz.tick(s, now))
  }
}

pub fn pause(g: Game, on: Bool, now: Int) -> Game {
  case g {
    RpsGame(s) -> RpsGame(rps.pause(s, on, now))
    Make10Game(s) -> Make10Game(make10.pause(s, on, now))
    WordquizGame(s) -> WordquizGame(wordquiz.pause(s, on, now))
  }
}

pub fn view(g: Game, side: Option(Int)) -> Json {
  case g {
    RpsGame(s) -> rps_view.view(s, side)
    Make10Game(s) -> make10_view.view(s, side)
    WordquizGame(s) -> wordquiz_view.view(s, side)
  }
}

/// ボットの1手
pub fn bot_move(g: Game, side: Int, now: Int) -> Step(Game) {
  case g {
    RpsGame(s) -> wrap(rps.bot_move(s, side, now))
    Make10Game(s) -> wrap10(make10.bot_move(s, side, now))
    WordquizGame(s) -> wrapwq(wordquiz.bot_move(s, side, now))
  }
}

/// ボットが動く計画。まだ動く余地がなければ Error
pub fn bot_wait(g: Game, side: Int) -> Result(BotPlan, Nil) {
  case g {
    RpsGame(s) ->
      case s.phase, s.paused {
        rps.Choosing, False ->
          case rps.get(s.locked, side) {
            False -> Ok(BotPlan(s.started, s.n, defs.bot_min_ms, defs.bot_max_ms, 0, 1))
            True -> Error(Nil)
          }
        _, _ -> Error(Nil)
      }
    WordquizGame(s) -> wordquiz.bot_plan(s, side)
    Make10Game(s) -> {
      let done = list.length(make10.get(s.merges, side))
      case s.phase, s.paused, make10.get(s.passed, side), done < defs.m10_count - 1 {
        make10.Playing, False, False, True ->
          Ok(BotPlan(s.started, s.n, defs.m10_bot_min_ms, defs.m10_bot_max_ms, done, defs.m10_count - 1))
        _, _, _, _ -> Error(Nil)
      }
    }
  }
}

pub fn log(g: Game) -> List(Json) {
  case g {
    RpsGame(s) -> rps_view.log_json(s)
    Make10Game(s) -> make10_view.log_json(s)
    WordquizGame(s) -> wordquiz_view.log_json(s)
  }
}

/// いま出題中の語の id(待ち時間の学習カードから除く)。語を出さないゲームは []
pub fn current_words(g: Game) -> List(String) {
  case g {
    WordquizGame(s) -> [s.q.word.id]
    _ -> []
  }
}

/// ロビーで選べる設定(ゲームごと)。無いゲームは []。opts は選んだ値(無ければ既定)
pub fn options(id: String, opts: Dict(String, String)) -> List(Opt) {
  case id {
    "wordquiz" -> {
      let decks = deck.all()
      let cur = case dict.get(opts, "deck") {
        Ok(v) -> deck.find(v).id
        Error(_) -> deck.find("").id
      }
      // 出題形式: いまの帳で遊べる形式だけ並べる。選択済みの形式が使えなくなっていたら「混ぜる」を示す
      let usable =
        list.filter(defs.wq_form_choices, fn(c) {
          case quiz.form_of(c.0) {
            Ok(f) -> quiz.usable(deck.find(cur), f)
            Error(_) -> True
          }
        })
      let form = case dict.get(opts, "form") {
        Ok(v) ->
          case list.any(usable, fn(c) { c.0 == v }) {
            True -> v
            False -> "mix"
          }
        Error(_) -> "mix"
      }
      [
        Opt(
          "deck",
          cur,
          list.map(decks, fn(d) {
            Choice(d.id, d.title <> "(" <> int.to_string(list.length(d.words)) <> "語)")
          }),
        ),
        Opt("form", form, list.map(usable, fn(c) { Choice(c.0, c.1) })),
      ]
    }
    _ -> []
  }
}

/// 設定の値として正しいか(setopt の検査)
pub fn opt_ok(id: String, key: String, value: String) -> Bool {
  case id, key {
    "wordquiz", "deck" -> deck.has(value)
    "wordquiz", "form" -> list.any(defs.wq_form_choices, fn(c) { c.0 == value })
    _, _ -> False
  }
}
