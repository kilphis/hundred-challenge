(* 打鍵ゴルフの画面。エンジン(core/)を DOM につなぐだけ。数字・文言は core/targets.ml と public/index.html。 *)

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

(* ---- 状態 ---- *)
let rules = Engine.default_rules
let dict = Lazy.force Dictionary.default
let holes = Array.of_list Targets.all
let hole = ref 0
let st = ref Engine.empty
let log : (Engine.key * bool) list ref = ref [] (* 新しい順。bool = スニペットが展開された打鍵 *)
let finished = ref false
let replay_gen = ref 0
let target () = holes.(!hole).Targets.text
let count () = List.length !log
let best_key i = "golf76:best:" ^ holes.(i).Targets.text
let par_key i = "golf76:par:" ^ holes.(i).Targets.text

let lcp a b =
  let n = min (String.length a) (String.length b) in
  let i = ref 0 in
  while !i < n && a.[!i] = b.[!i] do incr i done;
  !i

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
      let cls = (if a <= i && i < b then "sel " else "") ^ if in_stop.(i) then "stop" else "" in
      if cls = "" then Buffer.add_string buf c
      else Buffer.add_string buf (Printf.sprintf "<span class=\"%s\">%s</span>" (String.trim cls) c)
    end
  done;
  Buffer.contents buf

let key_chip ?(cls = "") label = Printf.sprintf "<span class=\"k %s\">%s</span>" cls (esc label)

let render_total () =
  let sum_best = ref 0 and sum_par = ref 0 and cnt = ref 0 in
  Array.iteri
    (fun i _ ->
      match (ls_int (best_key i), ls_int (par_key i)) with
      | Some b, Some p -> sum_best := !sum_best + b; sum_par := !sum_par + p; incr cnt
      | _ -> ())
    holes;
  set_html (by_id "total")
    (if !cnt = 0 then "" else Printf.sprintf "ベスト合計 %d / par 合計 %d(%d ホール)" !sum_best !sum_par !cnt)

let render_nav () =
  let b = Buffer.create 256 in
  Array.iteri
    (fun i _ ->
      let cls = (if i = !hole then "cur " else "") ^ if ls_int (best_key i) <> None then "done" else "" in
      Buffer.add_string b (Printf.sprintf "<button data-i=\"%d\" class=\"%s\">%d</button>" i (String.trim cls) (i + 1)))
    holes;
  set_html (by_id "holes") (Buffer.contents b)

let render () =
  let t = target () in
  let h = holes.(!hole) in
  set_html (by_id "holelabel") (Printf.sprintf "HOLE %d / %d — %s" (!hole + 1) (Array.length holes) (esc h.Targets.title));
  katex_render (by_id "tex") (math_of t);
  let p = if !finished then String.length t else lcp !st.text t in
  set_html (by_id "raw")
    ("<span class=\"ok\">" ^ esc (String.sub t 0 p) ^ "</span>" ^ esc (String.sub t p (String.length t - p)));
  set_html (by_id "editor") (editor_html !st);
  set_html (by_id "count") (string_of_int (count ()));
  set_html (by_id "best")
    (match ls_int (best_key !hole) with Some b -> Printf.sprintf "このお題のベスト %d 打" b | None -> "");
  let last = List.filteri (fun i _ -> i < 48) !log |> List.rev in
  set_html (by_id "klog")
    (String.concat "" (List.map (fun (k, sn) -> key_chip ~cls:(if sn then "sn" else "") (Engine.key_label k)) last));
  katex_render (by_id "preview") (math_of !st.text);
  render_nav ();
  render_total ()

(* ---- 終了・結果 ---- *)
let rp_html i_on keys =
  String.concat ""
    (List.mapi (fun i k -> key_chip ~cls:(if i = i_on then "on" else "") (Engine.key_label k)) keys)

let start_replay keys =
  incr replay_gen;
  let gen = !replay_gen in
  let rec go i s =
    if gen = !replay_gen then begin
      set_html (by_id "rp") (editor_html s);
      set_html (by_id "pars") (rp_html (i - 1) keys);
      match List.nth_opt keys i with
      | None -> ()
      | Some k ->
          ignore
            (Dom_html.setTimeout (fun () -> go (i + 1) (fst (Engine.step rules dict s k))) 420.)
    end
  in
  go 0 Engine.empty

let finish () =
  finished := true;
  st := { !st with groups = [] } (* 終わったあとはタブストップの印を消す *);
  let mine = count () in
  let par = Solver.solve ~max_states:40_000 dict (target ()) in
  let r = by_id "result" in
  let b = ref (ls_int (best_key !hole)) in
  let new_best = match !b with Some x -> mine < x | None -> true in
  if new_best then (ls_set (best_key !hole) (string_of_int mine); b := Some mine);
  let par_n = Option.map List.length par in
  (match par_n with Some p -> ls_set (par_key !hole) (string_of_int p) | None -> ());
  let head, delta =
    match par_n with
    | None -> ("完成", "最短は探索の範囲では見つかりませんでした")
    | Some p ->
        let d = mine - p in
        let cls = if d <= 0 then "good" else "bad" in
        let word = if d < 0 then "par を下回りました(探索より上手い!)" else if d = 0 then "par ちょうど" else Printf.sprintf "par より %d 打多い" d in
        ((if d <= 0 then "ナイス!" else "完成"), Printf.sprintf "<span class=\"delta %s\">%s</span>" cls word)
  in
  let mine_keys = List.rev_map fst !log in
  set_html r
    (Printf.sprintf
       "<h2>%s</h2><div class=\"score\">あなた <b>%d</b> 打 ・ 最短 <b>%s</b> 打 ・ %s%s</div>\
        <div class=\"label\" style=\"margin-top:12px\">あなたの打鍵</div><div class=\"pars\">%s</div>\
        <div class=\"label\">最短の打ち方(辞書の上での探索)</div><div class=\"pars\" id=\"pars\">%s</div>\
        <div id=\"rp\"></div>\
        <div class=\"row\"><button class=\"btn primary\" id=\"next\">次のお題 <small>(Enter)</small></button>\
        <button class=\"btn\" id=\"retry\">もう一度 <small>(Esc)</small></button>\
        <button class=\"btn\" id=\"replay\">最短をリプレイ</button></div>"
       head mine
       (match par_n with Some p -> string_of_int p | None -> "?")
       delta
       (if new_best then " ・ 新ベスト" else "")
       (rp_html (-1) mine_keys)
       (match par with Some ks -> rp_html (-1) ks | None -> ""));
  r##.hidden := Js._false;
  let on id f = (by_id id)##.onclick := Dom_html.handler (fun _ -> f (); Js._false) in
  on "retry" (fun () -> ());
  (match par with Some ks -> on "replay" (fun () -> start_replay ks) | None -> ());
  render ()

let load_hole i =
  incr replay_gen;
  hole := (i + Array.length holes) mod Array.length holes;
  st := Engine.empty;
  log := [];
  finished := false;
  (by_id "result")##.hidden := Js._true;
  render ()

let next_hole () = load_hole (!hole + 1)
let retry () = load_hole !hole

let () =
  (* ボタンはイベント委譲 *)
  (by_id "holes")##.onclick :=
    Dom_html.handler (fun ev ->
        (match Js.Opt.to_option ev##.target with
         | Some t -> (
             match Js.Opt.to_option (t##getAttribute (Js.string "data-i")) with
             | Some s -> load_hole (int_of_string (Js.to_string s))
             | None -> ())
         | None -> ());
        Js._false);
  (by_id "result")##.onclick :=
    Dom_html.handler (fun ev ->
        (match Js.Opt.to_option ev##.target with
         | Some t -> (
             let id = Js.to_string t##.id in
             match id with
             | "next" -> next_hole ()
             | "retry" -> retry ()
             | _ -> ())
         | None -> ());
        Js._true)

(* ---- キー入力 ---- *)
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

let on_key (e : Dom_html.keyboardEvent Js.t) =
  if not (typing_in_form e) then begin
    let name = match Js.Optdef.to_option e##.key with Some k -> Js.to_string k | None -> "" in
    set_html (by_id "imehint") (if name = "Process" then "日本語入力がオンです。半角英数に切り替えてください" else "");
    if name = "Escape" then (Dom.preventDefault e; retry ())
    else if !finished then begin
      if name = "Enter" then (Dom.preventDefault e; next_hole ())
    end
    else
      match key_of_event e with
      | None -> ()
      | Some k ->
          Dom.preventDefault e;
          let st', sn = Engine.step rules dict !st k in
          st := st';
          log := (k, sn <> None) :: !log;
          if st'.text = target () then finish () else render ()
  end

(* ---- 辞書の一覧 ---- *)
let render_dict q =
  let q = String.lowercase_ascii q in
  let contains s = q = "" || (let s = String.lowercase_ascii s in
    let n = String.length s and m = String.length q in
    let rec go i = i + m <= n && (String.sub s i m = q || go (i + 1)) in go 0) in
  let b = Buffer.create 4096 in
  let shown = ref 0 in
  List.iter
    (fun (s : Snippet.t) ->
      let trig = Snippet.trigger_text s and rep = String.concat "⏎" (String.split_on_char '\n' s.raw.replacement) in
      if !shown < 250 && (contains trig || contains rep) then begin
        incr shown;
        Buffer.add_string b
          (Printf.sprintf "<div><span class=\"t\">%s</span><span class=\"r\">%s</span><span>%s</span></div>" (esc trig) (esc rep) (esc s.raw.options))
      end)
    dict.all;
  set_html (by_id "dictlist") (Buffer.contents b)

let () =
  ignore (Dom_html.addEventListener doc Dom_html.Event.keydown (Dom_html.handler (fun e -> on_key e; Js._true)) Js._true);
  ignore
    (Dom_html.addEventListener (by_id "dictq") Dom_html.Event.input
       (Dom_html.handler (fun _ ->
            let v : Js.js_string Js.t = Js.Unsafe.get (by_id "dictq") (Js.string "value") in
            render_dict (Js.to_string v);
            Js._true))
       Js._true);
  render_dict "";
  (* CDN の KaTeX は遅れて読み込まれるので、読み込み後にもう一度描く *)
  Dom_html.window##.onload := Dom_html.handler (fun _ -> render (); Js._true);
  load_hole 0
