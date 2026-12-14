//// 背景(service worker / イベントページ)の配線。
//// 状態機械(gate_core)が返した「やること」を、順番に chrome.* へ流すだけ。
////
//// 流れはどれも同じ: storage から読む → reconcile(必要なら request)→ 変わっていれば保存
//// → やることを実行 → (メッセージなら)答える。仕事は chrome.serial で1つずつ。

import chrome
import defs
import gate_core.{
  type Config, type Effect, type State, Alert, Allow, Badge, Block, ClearAlarm,
  Config, KickTabs, Open, SetAlarm, SetRule,
}
import gleam/option.{None}
import gleam/string
import store
import wire.{
  type Answer, Enter, Entered, Failed, Get, Reflect, Refused, Saved, Status,
}

/// 読み込んだ時点の様子。domains と cfg の一部は開発用に storage の "dev" で差し替わる
type Env {
  Env(state: State, now: Int, cfg: Config, domains: List(String))
}

/// 拡張の起動時(service worker が起きるたび)に1回呼ぶ。
/// リスナーは必ずここで同期的に登録する(あとからだと、起こしたイベントを取りこぼす)
pub fn main() -> Nil {
  chrome.on_message(on_message)
  chrome.on_alarm(tick)
  chrome.on_navigate(guard)
  chrome.on_wake(tick)
  tick()
}

/// 起きたら辻褄を合わせる(アラーム・起動・ブラウザを閉じていた間に切れた分)
fn tick() -> Nil {
  use done <- chrome.serial
  use env <- load
  let #(next, effects) = gate_core.reconcile(env.state, env.now, env.cfg)
  commit(env, next, effects, done)
}

/// ルールを通らずに対象ドメインへ入ろうとしたタブの保険(許可中は何もしない)
fn guard(tab_id: Int, url: String) -> Nil {
  use done <- chrome.serial
  use env <- load
  let #(state, _) = gate_core.reconcile(env.state, env.now, env.cfg)
  case state {
    gate_core.Allowed(..) -> done()
    _ -> chrome.kick_url(tab_id, url, string.join(env.domains, ","), done)
  }
}

fn on_message(raw: String, reply: fn(String) -> Nil) -> Nil {
  use done <- chrome.serial
  let respond = fn(answer: Answer) {
    reply(wire.encode_answer(answer))
    done()
  }
  case wire.decode_request(raw) {
    Error(_) -> respond(Failed)
    Ok(Get) -> {
      use env <- load
      use raw_log <- chrome.storage_get("log")
      let #(state, effects) = gate_core.reconcile(env.state, env.now, env.cfg)
      let view = gate_core.view(state, env.now, env.cfg)
      // 許可中のいちばん新しいログは「いまの回」なので、ふり返りには出さない
      let review = case view {
        Open(..) -> None
        _ -> store.latest_entry(raw_log)
      }
      let answer = Status(view, env.cfg.choices, env.domains, review)
      commit(env, state, effects, fn() { respond(answer) })
    }
    Ok(Reflect(at:, text:)) -> {
      let text = string.slice(text, 0, defs.reflection_limit)
      use <- chrome.log_reflect(at, text)
      respond(Saved)
    }
    Ok(Enter(purpose:, minutes:)) -> {
      use env <- load
      let #(state, effects) = gate_core.reconcile(env.state, env.now, env.cfg)
      case gate_core.request(state, env.now, purpose, minutes, env.cfg) {
        Error(why) ->
          commit(env, state, effects, fn() { respond(Refused(why)) })
        Ok(#(next, entered_effects)) -> {
          // 許可の規則を外し終えてから答える(答えを受けたゲートがすぐ x.com へ向かうため)
          let entry =
            store.encode_log_entry(env.now, string.trim(purpose), minutes)
          use <- chrome.log_append(entry, defs.log_limit)
          commit(env, next, entered_effects, fn() { respond(Entered) })
        }
      }
    }
  }
}

fn load(next: fn(Env) -> Nil) -> Nil {
  use raw_state <- chrome.storage_get("state")
  use raw_dev <- chrome.storage_get("dev")
  let dev = store.decode_dev(raw_dev)
  next(Env(
    state: store.decode_state(raw_state),
    now: chrome.now(),
    cfg: Config(
      minute_ms: dev.minute_ms,
      lockout_minutes: defs.lockout_minutes,
      choices: defs.choices,
    ),
    domains: dev.domains,
  ))
}

/// 状態が変わっていれば保存してから、やることを実行する
fn commit(
  env: Env,
  next: State,
  effects: List(Effect),
  done: fn() -> Nil,
) -> Nil {
  case next == env.state {
    True -> apply(effects, env.domains, done)
    False -> {
      use <- chrome.storage_set("state", store.encode_state(next))
      apply(effects, env.domains, done)
    }
  }
}

fn apply(
  effects: List(Effect),
  domains: List(String),
  done: fn() -> Nil,
) -> Nil {
  case effects {
    [] -> done()
    [effect, ..rest] -> {
      let next = fn() { apply(rest, domains, done) }
      let csv = string.join(domains, ",")
      case effect {
        SetRule(Block) -> chrome.block_on(csv, defs.rule_id, next)
        SetRule(Allow) -> chrome.block_off(defs.rule_id, next)
        SetAlarm(at:) -> {
          chrome.set_alarm(at)
          next()
        }
        ClearAlarm -> {
          chrome.clear_alarm()
          next()
        }
        KickTabs -> chrome.kick_tabs(csv, next)
        Badge(text:, tone:) -> {
          chrome.set_badge(text, tone == Alert)
          next()
        }
      }
    }
  }
}
