//// 待ち時間の単語学習のカード選び(純関数)。{"t":"study"} への返事 {"t":"study","cards":[…]} の中身を作る。
//// 答えが漏れないよう、呼び出し側が「いま出題中の語」を exclude に渡す(同じ見出しの別語義も一緒に除く)。

import bracket.{Playing}
import deck.{type Deck, type Word}
import defs
import games
import gleam/dict
import gleam/json.{type Json}
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import rng
import room.{type Room}

pub type Card {
  Card(word: String, pos: String, ja: String, def: String)
}

/// 帳からカードを n 枚(足りなければあるだけ)。exclude の語と同じ見出しの語は出さない。順は seed で混ぜる
pub fn pick(d: Deck, exclude: List(String), seed: Int, n: Int) -> List(Card) {
  let banned =
    list.filter(d.words, fn(w) { list.contains(exclude, w.id) })
    |> list.map(fn(w) { string.lowercase(w.word) })
  let ok = list.filter(d.words, fn(w) { !list.contains(banned, string.lowercase(w.word)) && !list.contains(exclude, w.id) })
  let #(shuffled, _) = rng.shuffle(ok, seed)
  list.take(shuffled, n) |> list.map(card_of)
}

/// 既定の枚数
pub fn pick_default(d: Deck, exclude: List(String), seed: Int) -> List(Card) {
  pick(d, exclude, seed, defs.study_cards)
}

fn card_of(w: Word) -> Card {
  Card(w.word, w.pos, w.ja, w.def_en)
}

fn card_json(c: Card) -> Json {
  json.object([
    #("word", json.string(c.word)),
    #("pos", json.string(c.pos)),
    #("ja", json.string(c.ja)),
    #("def", json.string(c.def)),
  ])
}

/// 返事の JSON 文字列。cards が空なら "cards":[]
pub fn reply(cards: List(Card)) -> String {
  json.to_string(json.object([#("t", json.string("study")), #("cards", json.array(cards, card_json))]))
}

/// {"t":"study"} への返事(要求した pid 向け)。単語クイズ以外・帳が無ければ cards は空。
/// いま出題中の語は出さない: 進行中の全試合の出題語を除く。それで枚数が足りなくなる小さな帳では、自分の試合の語だけ除く
pub fn for_player(r: Room, pid: String, seed: Int) -> String {
  case r.game_id {
    "wordquiz" -> {
      let d = deck.find(result.unwrap(dict.get(r.opts, "deck"), ""))
      let all = playing_words(r, fn(_) { True })
      let wide = pick_default(d, all, seed)
      case list.length(wide) >= defs.study_cards {
        True -> reply(wide)
        False -> reply(pick_default(d, playing_words(r, fn(m) { m.a.pid == Some(pid) || m.b.pid == Some(pid) }), seed))
      }
    }
    _ -> reply([])
  }
}

/// 進行中(playing)で条件に合う試合の、いま出題中の語の id
fn playing_words(r: Room, keep: fn(bracket.Match) -> Bool) -> List(String) {
  case r.bracket {
    None -> []
    Some(br) ->
      list.flat_map(dict.to_list(r.games), fn(kv) {
        case bracket.find(br, kv.0) {
          Ok(m) if m.state == Playing -> case keep(m) {
            True -> games.current_words(kv.1)
            False -> []
          }
          _ -> []
        }
      })
  }
}
