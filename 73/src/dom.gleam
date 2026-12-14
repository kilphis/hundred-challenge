//// ffi_dom.mjs の Gleam 側の宣言。ゲートページの DOM を id で触る。

@external(javascript, "./ffi_dom.mjs", "search")
pub fn search() -> String

@external(javascript, "./ffi_dom.mjs", "set_text")
pub fn set_text(id: String, text: String) -> Nil

@external(javascript, "./ffi_dom.mjs", "set_hidden")
pub fn set_hidden(id: String, hidden: Bool) -> Nil

@external(javascript, "./ffi_dom.mjs", "set_disabled")
pub fn set_disabled(id: String, disabled: Bool) -> Nil

@external(javascript, "./ffi_dom.mjs", "set_value")
pub fn set_value(id: String, value: String) -> Nil

@external(javascript, "./ffi_dom.mjs", "get_value")
pub fn get_value(id: String) -> String

@external(javascript, "./ffi_dom.mjs", "set_title")
pub fn set_title(text: String) -> Nil

/// ms ミリ秒後に cb を1回呼ぶ
@external(javascript, "./ffi_dom.mjs", "after")
pub fn after(ms: Int, cb: fn() -> Nil) -> Nil

@external(javascript, "./ffi_dom.mjs", "on_click")
pub fn on_click(id: String, cb: fn() -> Nil) -> Nil

@external(javascript, "./ffi_dom.mjs", "on_input")
pub fn on_input(id: String, cb: fn() -> Nil) -> Nil

@external(javascript, "./ffi_dom.mjs", "on_submit")
pub fn on_submit(id: String, cb: fn() -> Nil) -> Nil

/// 分数のボタンを作る。choices_json は [5,10,15,30] のような JSON
@external(javascript, "./ffi_dom.mjs", "set_choices")
pub fn set_choices(
  id: String,
  choices_json: String,
  on_pick: fn(Int) -> Nil,
) -> Nil

/// 選ばれた分数。まだなら 0
@external(javascript, "./ffi_dom.mjs", "picked_minutes")
pub fn picked_minutes(id: String) -> Int

@external(javascript, "./ffi_dom.mjs", "render_girl")
pub fn render_girl(
  id: String,
  hair: String,
  outfit: String,
  face: String,
  pose: String,
  scale: Int,
) -> Nil

/// 元の行き先へ移動する(拡張の外では画面に出すだけ)
@external(javascript, "./ffi_dom.mjs", "go")
pub fn go(url: String) -> Nil

@external(javascript, "./ffi_dom.mjs", "on_blur")
pub fn on_blur(id: String, cb: fn() -> Nil) -> Nil

/// 現在時刻 "10:32"
@external(javascript, "./ffi_dom.mjs", "clock")
pub fn clock() -> String

/// key ごとに、最後の呼び出しから ms 経ったら cb を1回だけ呼ぶ
@external(javascript, "./ffi_dom.mjs", "debounce")
pub fn debounce(key: String, ms: Int, cb: fn() -> Nil) -> Nil
