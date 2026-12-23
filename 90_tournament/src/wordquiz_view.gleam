//// 単語クイズの見え方(受け手ごと)と、終局後の履歴。形は PROTOCOL.md の「単語クイズの match.game」。
//// 答え(answer)・語の情報(word)・結果(result)は公開(Reveal)のあとだけ。選んだ番号(mine)は本人にだけ載せる。

import gleam/json.{type Json}
import gleam/list
import gleam/option.{type Option, None, Some}
import minigame.{get}
import quiz
import wordquiz.{type Round, type State, Playing, Reveal}

fn word_json(r: Round) -> Json {
  json.object([
    #("word", json.string(r.word.word)),
    #("pos", json.string(r.word.pos)),
    #("ipa", json.string(r.word.ipa)),
    #("ja", json.string(r.word.ja)),
    #("def", json.string(r.word.def_en)),
  ])
}

fn pair(t: #(Bool, Bool)) -> Json {
  json.array([t.0, t.1], json.bool)
}

pub fn log_json(s: State) -> List(Json) {
  s.log
  |> list.reverse
  |> list.map(fn(r) {
    json.object([
      #("n", json.int(r.n)),
      #("form", json.string(r.form)),
      #("word", json.string(r.word.word)),
      #("pos", json.string(r.word.pos)),
      #("ja", json.string(r.word.ja)),
      #("result", json.string(r.result)),
      #("ms", json.nullable(r.ms, json.int)),
      #("foul", pair(r.foul)),
    ])
  })
}

/// side は 0/1 なら選手、None なら観戦
pub fn view(s: State, side: Option(Int)) -> Json {
  let status = case s.phase, s.decided {
    Playing, _ -> "playing"
    Reveal, Some(_) -> "done"
    Reveal, None -> "revealing"
  }
  let side_name = case side {
    Some(0) -> json.string("a")
    Some(_) -> json.string("b")
    None -> json.null()
  }
  let mine = case side {
    Some(sd) -> get(s.mine, sd)
    None -> None
  }
  let #(answer, word, result, ms) = case s.phase, s.shown {
    Reveal, Some(r) -> #(json.int(s.q.answer), word_json(r), json.string(r.result), json.nullable(r.ms, json.int))
    _, _ -> #(json.null(), json.null(), json.null(), json.null())
  }
  json.object([
    #("game", json.string("wordquiz")),
    #("n", json.int(s.n)),
    #("status", json.string(status)),
    #("side", side_name),
    #("form", json.string(quiz.form_name(s.q.form))),
    #("prompt", json.string(s.q.prompt)),
    #("hint", json.string(s.q.hint)),
    #("choices", json.array(s.q.choices, json.string)),
    #("mine", json.nullable(mine, json.int)),
    #("foul", pair(s.foul)),
    #("answer", answer),
    #("word", word),
    #("result", result),
    #("ms", ms),
    #("wins", json.array([s.wins.0, s.wins.1], json.int)),
    #("need", json.int(s.need)),
    #("voids", json.int(s.voids)),
    #("startAt", json.int(s.started)),
    #("totalMs", json.int(s.move_ms)),
    #("deadlineAt", json.int(s.until)),
    #("remainMs", json.int(s.remaining)),
    #("paused", json.bool(s.paused)),
  ])
}
