(* 画面の共通部品(ゴルフ・練習の両方から使う)。 *)

open Js_of_ocaml
open Golf_core

let doc = Dom_html.document
let by_id id = Js.Opt.get (doc##getElementById (Js.string id)) (fun () -> failwith ("no #" ^ id))
let set_html el s = el##.innerHTML := Js.string s

let esc s =
  let b = Buffer.create (String.length s) in
  String.iter
    (function
      | '<' -> Buffer.add_string b "&lt;"
      | '>' -> Buffer.add_string b "&gt;"
      | '&' -> Buffer.add_string b "&amp;"
      | '"' -> Buffer.add_string b "&quot;"
      | c -> Buffer.add_char b c)
    s;
  Buffer.contents b

(* ---- 保存(localStorage) ---- *)
let ls : Js.Unsafe.any = Js.Unsafe.get Dom_html.window (Js.string "localStorage")

let ls_get k : string option =
  try
    let r : Js.js_string Js.t Js.opt = Js.Unsafe.meth_call ls "getItem" [| Js.Unsafe.inject (Js.string k) |] in
    Option.map Js.to_string (Js.Opt.to_option r)
  with _ -> None

let ls_set k v =
  try ignore (Js.Unsafe.meth_call ls "setItem" [| Js.Unsafe.inject (Js.string k); Js.Unsafe.inject (Js.string v) |])
  with _ -> ()

let ls_int k = Option.bind (ls_get k) int_of_string_opt

(* ---- KaTeX(CDN。読めなければ文字のまま) ---- *)
let math_of text =
  match String.index_opt text '$' with
  | None -> ""
  | Some i -> (
      let rest = String.sub text (i + 1) (String.length text - i - 1) in
      match String.rindex_opt rest '$' with Some j -> String.sub rest 0 j | None -> rest)

let katex_render el tex =
  let k : Js.Unsafe.any Js.optdef = Js.Unsafe.get Dom_html.window (Js.string "katex") in
  if tex = "" then set_html el ""
  else if Js.Optdef.test k then
    try
      let opts =
        Js.Unsafe.obj [| ("throwOnError", Js.Unsafe.inject Js._false); ("displayMode", Js.Unsafe.inject Js._false) |]
      in
      ignore (Js.Unsafe.meth_call k "render" [| Js.Unsafe.inject (Js.string tex); Js.Unsafe.inject el; opts |])
    with _ -> el##.textContent := Js.some (Js.string tex)
  else el##.textContent := Js.some (Js.string tex)

let lcp a b =
  let n = min (String.length a) (String.length b) in
  let i = ref 0 in
  while !i < n && a.[!i] = b.[!i] do incr i done;
  !i

(* 直前の打鍵でスニペットが展開したとき、増えた文字の範囲 [lo, hi)。editor_html が光らせる。 *)
let flash : (int * int) option ref = ref None

let diff_range a b =
  let la = String.length a and lb = String.length b in
  let lo = lcp a b in
  let suf = ref 0 in
  while !suf < la - lo && !suf < lb - lo && a.[la - 1 - !suf] = b.[lb - 1 - !suf] do incr suf done;
  (lo, lb - !suf)

let set_flash ~before ~after expanded =
  flash := if expanded && before <> after then Some (diff_range before after) else None

(* ---- 描画 ---- *)
let editor_html (st : Engine.state) =
  let n = String.length st.text in
  let a = min st.cur st.anc and b = max st.cur st.anc in
  let in_stop = Array.make (n + 1) false in
  let marks = ref [] in
  List.iter
    (fun (g : Engine.group) ->
      List.iter
        (fun (r : Engine.rng) ->
          if r.hi = r.lo then marks := (r.lo, g.idx) :: !marks
          else for i = r.lo to min (n - 1) (r.hi - 1) do in_stop.(i) <- true done)
        g.rs)
    st.groups;
  let buf = Buffer.create 256 in
  for i = 0 to n do
    List.iter
      (fun (p, idx) -> if p = i then Buffer.add_string buf (Printf.sprintf "<span class=\"mark\">%d</span>" idx))
      !marks;
    if i = st.cur then Buffer.add_string buf "<span class=\"caret\"></span>";
    if i < n then begin
      let c = esc (String.make 1 st.text.[i]) in
      let fl = match !flash with Some (lo, hi) -> lo <= i && i < hi | None -> false in
      let cls = (if a <= i && i < b then "sel " else "") ^ (if in_stop.(i) then "stop " else "") ^ if fl then "flash" else "" in
      if cls = "" then Buffer.add_string buf c
      else Buffer.add_string buf (Printf.sprintf "<span class=\"%s\">%s</span>" (String.trim cls) c)
    end
  done;
  Buffer.contents buf

let key_chip ?(cls = "") label = Printf.sprintf "<span class=\"k %s\">%s</span>" cls (esc label)

let now () : float = Js.Unsafe.js_expr "Date.now()"

(* ---- キー入力(ゴルフ・練習で共通) ---- *)
let key_of_event (e : Dom_html.keyboardEvent Js.t) : Engine.key option =
  if Js.to_bool e##.ctrlKey || Js.to_bool e##.metaKey then None
  else
    match Js.Optdef.to_option e##.key with
    | None -> None
    | Some k -> (
        match Js.to_string k with
        | "Tab" -> Some Engine.Tab
        | "Backspace" -> Some Engine.Backspace
        | "Enter" -> Some Engine.Enter
        | "ArrowLeft" -> Some Engine.Left
        | "ArrowRight" -> Some Engine.Right
        | "\xc2\xa5" -> Some (Engine.Char '\\') (* 日本語キーボードの ¥ *)
        | s when String.length s = 1 && Char.code s.[0] >= 32 && Char.code s.[0] < 127 -> Some (Engine.Char s.[0])
        | _ -> None)

let typing_in_form (e : Dom_html.keyboardEvent Js.t) =
  match Js.Opt.to_option e##.target with
  | Some t ->
      let tag = String.lowercase_ascii (Js.to_string t##.tagName) in
      tag = "textarea" || tag = "input"
  | None -> false


(* ---- 「いまどこか」の1行と一覧(練習・ゴルフ共通) ---- *)
let dots_html ~n ~cur ~is_done =
  String.concat ""
    (List.init n (fun i -> Printf.sprintf "<i class=\"%s\"></i>" (if i = cur then "cur" else if is_done i then "done" else "")))

let toggle_hidden id =
  let el = by_id id in
  let cur : bool Js.t = Js.Unsafe.get el (Js.string "hidden") in
  el##.hidden := Js.bool (not (Js.to_bool cur))

let set_hidden id b = (by_id id)##.hidden := Js.bool b

(* 一覧ボタン(開閉)と ‹ › の結び付け *)
let bind_where ~list_btn ~pop ~prev ~next ~goto ~cur =
  let on id f = (by_id id)##.onclick := Dom_html.handler (fun _ -> f (); Js._false) in
  on list_btn (fun () -> toggle_hidden pop);
  on prev (fun () -> goto (cur () - 1));
  on next (fun () -> goto (cur () + 1))
