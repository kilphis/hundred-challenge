//// ゲートの `to=`(元の行き先)を検査する。オープンリダイレクト防止の要。
//// 実際の判定はブラウザの URL 解析で行う(ffi_target.mjs の説明を参照)。

/// 対象ドメインの http(s) URL なら、正規化した URL。だめなら ""
@external(javascript, "./ffi_target.mjs", "safe_target")
pub fn safe(raw: String, domains_csv: String) -> String

/// `?mock=..&to=<元URL>` から元 URL を取り出す(& を含んでいても最後まで)
@external(javascript, "./ffi_target.mjs", "extract_to")
pub fn extract(search: String) -> String
