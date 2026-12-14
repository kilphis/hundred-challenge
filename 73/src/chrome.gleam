//// ffi_chrome.mjs の Gleam 側の宣言。値は文字列・数・真偽・関数だけ。
//// 「次にやること」を最後の引数のコールバックで受けるので、`use x <- chrome.storage_get(..)` と書ける。

@external(javascript, "./ffi_chrome.mjs", "is_extension")
pub fn is_extension() -> Bool

@external(javascript, "./ffi_chrome.mjs", "now")
pub fn now() -> Int

@external(javascript, "./ffi_chrome.mjs", "hour_of_day")
pub fn hour_of_day() -> Int

/// 仕事を1つずつ実行する。job は終わったら渡された done を呼ぶ
@external(javascript, "./ffi_chrome.mjs", "serial")
pub fn serial(job: fn(fn() -> Nil) -> Nil) -> Nil

// ---- storage ----

@external(javascript, "./ffi_chrome.mjs", "storage_get")
pub fn storage_get(key: String, next: fn(String) -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "storage_set")
pub fn storage_set(key: String, value: String, next: fn() -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "log_append")
pub fn log_append(entry: String, limit: Int, next: fn() -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "log_reflect")
pub fn log_reflect(at: Int, text: String, next: fn() -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "on_storage_change")
pub fn on_storage_change(cb: fn() -> Nil) -> Nil

// ---- 横取りルール・アラーム・バッジ・タブ ----

/// domains はカンマ区切り
@external(javascript, "./ffi_chrome.mjs", "block_on")
pub fn block_on(domains: String, rule_id: Int, next: fn() -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "block_off")
pub fn block_off(rule_id: Int, next: fn() -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "set_alarm")
pub fn set_alarm(at: Int) -> Nil

@external(javascript, "./ffi_chrome.mjs", "clear_alarm")
pub fn clear_alarm() -> Nil

@external(javascript, "./ffi_chrome.mjs", "on_alarm")
pub fn on_alarm(cb: fn() -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "set_badge")
pub fn set_badge(text: String, alert: Bool) -> Nil

@external(javascript, "./ffi_chrome.mjs", "kick_tabs")
pub fn kick_tabs(domains: String, next: fn() -> Nil) -> Nil

/// 保険: 許可中でないのに対象ドメインへ入ろうとしたタブをゲートへ飛ばす(on_navigate で受けて kick_url で飛ばす)
@external(javascript, "./ffi_chrome.mjs", "on_navigate")
pub fn on_navigate(cb: fn(Int, String) -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "kick_url")
pub fn kick_url(
  tab_id: Int,
  url: String,
  domains: String,
  next: fn() -> Nil,
) -> Nil

// ---- メッセージ・起動 ----

/// handler(お願い, 答える関数)。答えるのは非同期でよい
@external(javascript, "./ffi_chrome.mjs", "on_message")
pub fn on_message(handler: fn(String, fn(String) -> Nil) -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "send_message")
pub fn send_message(raw: String, next: fn(String) -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "on_wake")
pub fn on_wake(cb: fn() -> Nil) -> Nil

@external(javascript, "./ffi_chrome.mjs", "fetch_text")
pub fn fetch_text(path: String, next: fn(String) -> Nil) -> Nil
