//// 勝ちのぼり(day90)のサーバー。環境変数: PORT(既定 8090)・LAN=1(同じ Wi-Fi にも開く)・
//// PUBLIC_URL / LAN_URL(招待に載せる URL)・DEVELOP=1(開発モード)・WEB_DIR(既定 web)

import deck
import envoy
import gleam/erlang/process
import gleam/int
import gleam/io
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/otp/factory_supervisor as factory
import gleam/otp/supervision
import mist
import registry
import room_actor
import web

fn env(name: String) -> Option(String) {
  case envoy.get(name) {
    Ok("") -> None
    Ok(v) -> Some(v)
    Error(_) -> None
  }
}

pub fn main() {
  let port = case env("PORT") {
    Some(p) ->
      case int.parse(p) {
        Ok(n) -> n
        Error(_) -> 8090
      }
    None -> 8090
  }
  let lan = env("LAN") == Some("1")
  let develop = env("DEVELOP") == Some("1")
  let web_dir = case env("WEB_DIR") {
    Some(d) -> d
    None -> "web"
  }

  // 単語クイズの単語帳(DECK_DIR の decks.json から。無ければ組み込みの練習帳だけ)
  let decks = deck.load_dir(case env("DECK_DIR") {
    Some(d) -> d
    None -> "data"
  })
  io.println("単語帳: " <> int.to_string(list.length(decks)) <> "冊")

  // 部屋は工場型スーパーバイザの子。落ちても再起動しない(状態が消えるので)
  let sup_name = process.new_name("room_sup")
  let assert Ok(_) =
    factory.worker_child(room_actor.start)
    |> factory.named(sup_name)
    |> factory.restart_strategy(supervision.Temporary)
    |> factory.start
  let assert Ok(reg) = registry.start(factory.get_by_name(sup_name))

  let cfg =
    web.Config(
      registry: reg.data,
      web_dir: web_dir,
      public_url: env("PUBLIC_URL"),
      lan_url: env("LAN_URL"),
      develop: develop,
    )
  let interface = case lan {
    True -> "0.0.0.0"
    False -> "127.0.0.1"
  }
  let assert Ok(_) =
    mist.new(web.handler(cfg))
    |> mist.bind(interface)
    |> mist.port(port)
    |> mist.after_start(fn(p, _scheme, _ip) {
      io.println("勝ちのぼり: http://localhost:" <> int.to_string(p) <> case develop {
        True -> "  (開発モード)"
        False -> ""
      })
    })
    |> mist.start
  process.sleep_forever()
}
