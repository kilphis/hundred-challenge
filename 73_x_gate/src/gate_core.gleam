//// ゲートの状態機械(純粋)。
////
//// 時刻はすべてミリ秒(エポック)。副作用は起こさず、「やること」(Effect)のリストとして返す。
//// 実際に chrome.* を呼ぶのは background.gleam と ffi_chrome.mjs だけ。
////
////   待機 --request--> 許可 --(時間切れ)--> 締め出し --(30分)--> 待機
////
//// 状態は storage に置かれ、service worker は眠る。だから「いまの時刻で辻褄を合わせる」
//// reconcile を、起動・アラーム・メッセージのたびに必ず通す。ブラウザを閉じている間に
//// 切れた分もこれで直る。

import gleam/int
import gleam/list
import gleam/string

pub type State {
  /// 何も許していない。x.com はゲートに飛ばされる
  Idle
  /// いつまで入れるか(until)と、本人が書いた目的
  Allowed(until: Int, purpose: String)
  /// いつまで入れないか(until)
  Locked(until: Int)
}

/// 横取りルール。Block = x.com をゲートへ飛ばす / Allow = ルールを外して素通し
pub type Rule {
  Block
  Allow
}

pub type Tone {
  Calm
  Alert
}

pub type Effect {
  SetRule(Rule)
  /// この時刻に起こす(reconcile をもう一度通すため)
  SetAlarm(at: Int)
  ClearAlarm
  /// 開いている x.com のタブを全部ゲートへ飛ばす
  KickTabs
  /// ツールバーのバッジ(残り時間)
  Badge(text: String, tone: Tone)
}

pub type Config {
  Config(minute_ms: Int, lockout_minutes: Int, choices: List(Int))
}

pub type Refusal {
  NotIdle
  BadMinutes
  EmptyPurpose
}

/// ゲートページに見せる姿
pub type View {
  Waiting
  Open(minutes_left: Int, purpose: String)
  Shut(minutes_left: Int)
}

/// いまの時刻で状態の辻褄を合わせ、その状態で必要な「やること」を返す。
/// 許可 → 締め出しに変わるときだけ KickTabs が付く。
pub fn reconcile(
  state: State,
  now: Int,
  cfg: Config,
) -> #(State, List(Effect)) {
  case state {
    Idle -> #(Idle, [SetRule(Block), ClearAlarm, Badge("", Calm)])

    Allowed(until:, ..) ->
      case now >= until {
        False -> #(state, [
          SetRule(Allow),
          SetAlarm(wake(now, until, cfg)),
          Badge(label(until - now, cfg), Calm),
        ])
        True -> {
          // 締め出しは「切れた瞬間」から数える(ブラウザを閉じていた間も含む)
          let #(next, effects) =
            reconcile(
              Locked(until + cfg.lockout_minutes * cfg.minute_ms),
              now,
              cfg,
            )
          case next {
            Locked(..) -> #(next, list.append(effects, [KickTabs]))
            _ -> #(next, effects)
          }
        }
      }

    Locked(until:) ->
      case now >= until {
        True -> reconcile(Idle, now, cfg)
        False -> #(state, [
          SetRule(Block),
          SetAlarm(wake(now, until, cfg)),
          Badge(label(until - now, cfg), Alert),
        ])
      }
  }
}

/// ゲートで「目的」と「分数」を答えたとき。待機のときだけ受け付ける
/// (呼ぶ前に reconcile を通しておくこと)。
pub fn request(
  state: State,
  now: Int,
  purpose: String,
  minutes: Int,
  cfg: Config,
) -> Result(#(State, List(Effect)), Refusal) {
  let purpose = string.trim(purpose)
  case state {
    Idle ->
      case purpose == "", list.contains(cfg.choices, minutes) {
        True, _ -> Error(EmptyPurpose)
        _, False -> Error(BadMinutes)
        False, True ->
          Ok(reconcile(
            Allowed(now + minutes * cfg.minute_ms, purpose),
            now,
            cfg,
          ))
      }
    _ -> Error(NotIdle)
  }
}

/// ゲートページ用の見え方。残りは切り上げた分。reconcile を通した状態を渡すこと
/// (切れた状態が来ても、入れる/締め出しとは見せず待機に倒す)
pub fn view(state: State, now: Int, cfg: Config) -> View {
  case state {
    Allowed(until:, purpose:) if now < until ->
      Open(ceil_div(until - now, cfg.minute_ms), purpose)
    Locked(until:) if now < until -> Shut(ceil_div(until - now, cfg.minute_ms))
    _ -> Waiting
  }
}

/// 次に起こす時刻。バッジを毎分更新したいので、1分後か期限の早いほう
fn wake(now: Int, until: Int, cfg: Config) -> Int {
  int.min(until, now + cfg.minute_ms)
}

fn label(remaining_ms: Int, cfg: Config) -> String {
  int.to_string(ceil_div(remaining_ms, cfg.minute_ms)) <> "m"
}

fn ceil_div(a: Int, b: Int) -> Int {
  { a + b - 1 } / b
}
