(* 既定の辞書(Latex Suite 1.14.7 の既定スニペット)をコンパイルして持つ *)
let default : Snippet.dict Lazy.t =
  lazy (Snippet.build_dict ~vars:Defs_default.variables Defs_default.snippets)
