(* 練習モードの画面。お手本の打鍵列を先に見せ、その通りに打つ(3ラウンド: 見ながら → 見るだけ → 見ない)。
   間違えた打鍵は文章に反映しない(ミスとして数える)。レッスンの中身は core/exercises.ml。 *)

open Js_of_ocaml
open Golf_core
open Ui

let rules = Engine.default_rules
let dict = Lazy.force Dictionary.default
let lessons = Array.of_list Exercises.all

type phase = Playing | Round_done of float * int (* 秒, ミス *) | Lesson_done of float * int * int option (* 秒, ミス, 最短探索の打鍵数 *)

let lesson = ref 0
let round = ref 1
let st = ref Engine.empty
let pos = ref 0
let mistakes = ref 0
let step_miss = ref 0 (* いまの1打を続けて外した回数 *)
let hinted = ref false
let t0 : float option ref = ref None
let phase = ref Playing
let msg = ref ""
let model : Engine.key array ref = ref [||]
let used : (int * Snippet.t) list ref = ref [] (* お手本の何打目でどのスニペットが展開するか *)
let rush = ref false (* どんどんモード: 1問1回・ランダム・終わったら止まって Enter で次へ *)
let rush_count = ref 0 (* どんどんで打ち終えた問題の数 *)
let rush_ex : Exercises.t ref = ref lessons.(0) (* どんどんでいま出している問題(core/variant_defs.ml から作ったもの) *)
let rush_recent : string list ref = ref [] (* どんどんで直近に出した式。同じ式を続けて出さない *)
let just : int option ref = ref None (* いま打ち終えたお手本のキー(その1回の描画だけ「押し込まれる」演出を付ける) *)
let missed = ref false (* いま違うキーを打った(その1回の描画だけ、打つべきキーを震わせる) *)

let cur_ex () = if !rush then !rush_ex else lessons.(!lesson)
let done_key i = "golf76:ex:" ^ lessons.(i).Exercises.text
let reveal_cur () = !round = 1 || !hinted || !step_miss >= 2

let compute_model () =
  let keys = Engine.keys_of_notation (cur_ex ()).Exercises.keys in
  let s = ref Engine.empty and u = ref [] in
  List.iteri
    (fun i k ->
      let s', sn = Engine.step rules dict !s k in
      s := s';
      match sn with Some x -> u := (i, x) :: !u | None -> ())
    keys;
  model := Array.of_list keys;
  used := List.rev !u

let reset_round () =
  just := None; missed := false; flash := None; st := Engine.empty; pos := 0; mistakes := 0; step_miss := 0; hinted := false; t0 := None; phase := Playing; msg := "";
  (by_id "pnext")##.hidden := Js._true

let rec render () =
  let ex = cur_ex () in
  let n = Array.length !model in
  set_html (by_id "pno") (if !rush then "ランダム" else Printf.sprintf "レッスン %d / %d" (!lesson + 1) (Array.length lessons));
  set_html (by_id "pname") (esc ex.Exercises.title);
  set_html (by_id "pbars")
    (if !rush then ""
     else
       String.concat ""
         (List.init 3 (fun i ->
              Printf.sprintf "<span class=\"%s\"></span>" (if i + 1 < !round then "fin" else if i + 1 = !round then "on" else ""))));
  set_html (by_id "plabel")
    (if !rush then Printf.sprintf "どんどん ・ %d 問目 ・ 1回ずつ、終わったら Enter で次へ" (!rush_count + 1)
     else
       Printf.sprintf "ラウンド %d / 3 ・ %s" !round
         (match !round with 1 -> "お手本を見ながら" | 2 -> "次の1打は出しません" | _ -> "お手本なし"));
  katex_render (by_id "ptex") (math_of ex.Exercises.text);
  let p = lcp !st.text ex.Exercises.text in
  let t = ex.Exercises.text in
  set_html (by_id "praw")
    ("<span class=\"ok\">" ^ esc (String.sub t 0 p) ^ "</span>" ^ esc (String.sub t p (String.length t - p)));
  (* お手本の打鍵列 *)
  let chips =
    Array.to_list
      (Array.mapi
         (fun i k ->
           let shown = !round <= 2 || i < !pos || (i = !pos && reveal_cur ()) in
           let cls = if i < !pos then (if !just = Some i then "done press" else "done") else if i = !pos && reveal_cur () && !phase = Playing then "cur" else "" in
           let cls = if !missed && i = !pos then cls ^ " miss" else cls in
           key_chip ~cls (if shown then Engine.key_label k else "·"))
         !model)
  in
  set_html (by_id "pkeys") (String.concat "" chips);
  set_html (by_id "pnote") (if !round = 3 && !phase = Playing then "" else esc ex.Exercises.note);
  set_html (by_id "pused")
    (if !round = 3 && !phase = Playing then ""
     else
       String.concat ""
         (List.map
            (fun (i, (sn : Snippet.t)) ->
              Printf.sprintf "<div class=\"u %s\"><span class=\"t\">%s</span> → <span class=\"r\">%s</span><span class=\"o\">%d 打目</span></div>"
                (if i < !pos then "done" else "") (esc (Snippet.trigger_text sn))
                (esc (String.concat "⏎" (String.split_on_char '\n' sn.raw.replacement)))
                (i + 1))
            !used));
  set_html (by_id "peditor") (editor_html !st);
  set_html (by_id "pcount") (Printf.sprintf "%d / %d 打" !pos n);
  set_html (by_id "pmiss") (string_of_int !mistakes);
  set_html (by_id "presraw") (esc !st.text);
  (* 打鍵ログ: 打てたお手本の打鍵。スニペットが展開した打鍵には「⇒ 展開後」を付ける *)
  set_html (by_id "plog")
    (String.concat ""
       (List.init !pos (fun i ->
            match List.assoc_opt i !used with
            | Some sn ->
                Printf.sprintf "<span class=\"k sn\">%s<small>⇒ %s</small></span>" (esc (Engine.key_label !model.(i)))
                  (esc (String.concat "⏎" (String.split_on_char '\n' sn.Snippet.raw.replacement)))
            | None -> key_chip (Engine.key_label !model.(i)))));
  set_html (by_id "pmsg") !msg;
  just := None;
  missed := false;
  katex_render (by_id "ppreview") (math_of !st.text);
  (* レッスン一覧と合計 *)
  let nav = Buffer.create 256 and cleared = ref 0 in
  Array.iteri
    (fun i _ ->
      let d = ls_get (done_key i) <> None in
      if d then incr cleared;
      let cls = (if i = !lesson then "cur " else "") ^ if d then "done" else "" in
      Buffer.add_string nav
        (Printf.sprintf "<button data-i=\"%d\" class=\"%s\">%d %s</button>" i (String.trim cls) (i + 1) (esc lessons.(i).Exercises.title)))
    lessons;
  set_html (by_id "lessons") (Buffer.contents nav);
  set_html (by_id "pdots")
    (if !rush then "" else dots_html ~n:(Array.length lessons) ~cur:!lesson ~is_done:(fun i -> ls_get (done_key i) <> None));
  set_html (by_id "total")
    (if !rush then Printf.sprintf "どんどん %d 問" !rush_count else Printf.sprintf "練習 %d / %d クリア" !cleared (Array.length lessons))

let load_lesson i =
  lesson := (i + Array.length lessons) mod Array.length lessons;
  rush_ex := lessons.(!lesson) (* どんどんの最中に一覧から選んだときは、そのレッスンを1回出す *);
  round := 1;
  compute_model ();
  reset_round ();
  render ()

(* どんどん: 問題の種類(core/variant_defs.ml)から1問をランダムに作って出す。
   直近 12 問と同じ式、直前と同じ種類は避ける *)
let load_rush () =
  let avoid (e : Exercises.t) = List.mem e.text !rush_recent || e.title = !rush_ex.title in
  let ex = Variants.pick ~rnd:Random.int ~avoid Variant_defs.pool in
  rush_recent := ex.text :: List.filteri (fun i _ -> i < 11) !rush_recent;
  rush_ex := ex;
  round := 1;
  compute_model ();
  reset_round ();
  render ()

let set_rush b =
  Random.self_init ();
  rush := b;
  rush_recent := [];
  rush_count := 0

let finish_round () =
  let secs = match !t0 with Some t -> (now () -. t) /. 1000. | None -> 0. in
  if !rush then begin
    incr rush_count;
    phase := Lesson_done (secs, !mistakes, None);
    msg := Printf.sprintf "OK — %.1f 秒・ミス %d。式を見返したら Enter で次へ。" secs !mistakes
  end
  else if !round < 3 then begin
    phase := Round_done (secs, !mistakes);
    msg := Printf.sprintf "ラウンド %d 完了 — %.1f 秒・ミス %d。Enter で次のラウンドへ。" !round secs !mistakes
  end
  else begin
    ls_set (done_key !lesson) (Printf.sprintf "%.1f,%d" secs !mistakes);
    let par = Option.map List.length (Solver.solve ~max_states:40_000 dict (cur_ex ()).Exercises.text) in
    phase := Lesson_done (secs, !mistakes, par);
    let extra =
      match par with
      | Some m when m < Array.length !model -> Printf.sprintf "お手本は %d 打。辞書の上の探索では %d 打まで縮みます(ゴルフで挑戦できます)。" (Array.length !model) m
      | _ -> "お手本は最短(探索の範囲)です。"
    in
    msg := Printf.sprintf "レッスン完了 — %.1f 秒・ミス %d。%s Enter で次のレッスンへ。" secs !mistakes extra
  end;
  (by_id "pnext")##.hidden := Js._false;
  render ()

let advance () =
  match !phase with
  | Round_done _ -> incr round; reset_round (); render ()
  | Lesson_done _ -> if !rush then load_rush () else load_lesson (!lesson + 1)
  | Playing -> ()

let on_key (e : Dom_html.keyboardEvent Js.t) =
  if not (typing_in_form e) then begin
    let name = match Js.Optdef.to_option e##.key with Some k -> Js.to_string k | None -> "" in
    set_html (by_id "imehint2") (if name = "Process" then "日本語入力がオンです。半角英数に切り替えてください" else "");
    if name = "Escape" then (Dom.preventDefault e; reset_round (); render ())
    else
      match !phase with
      | Round_done _ | Lesson_done _ -> if name = "Enter" then (Dom.preventDefault e; advance ())
      | Playing -> (
          match key_of_event e with
          | None -> ()
          | Some k ->
              Dom.preventDefault e;
              if !t0 = None then t0 := Some (now ());
              if k = !model.(!pos) then begin
                let st', sn = Engine.step rules dict !st k in
                set_flash ~before:!st.text ~after:st'.text (sn <> None);
                st := st';
                just := Some !pos;
                Sound.play "ui_type";
                incr pos;
                step_miss := 0;
                hinted := false;
                msg := "";
                if !pos = Array.length !model then finish_round () else render ()
              end
              else begin
                incr mistakes;
                incr step_miss;
                missed := true;
                Sound.play "ui_error";
                msg :=
                  (if reveal_cur () || !step_miss >= 2 then
                     Printf.sprintf "× 「%s」を打ちました。ここは「%s」です" (esc (Engine.key_label k)) (esc (Engine.key_label !model.(!pos)))
                   else Printf.sprintf "× 「%s」ではありません" (esc (Engine.key_label k)));
                render ()
              end)
  end

let init () =
  bind_where ~list_btn:"plist" ~pop:"lessons" ~prev:"pprev" ~next:"pnextl" ~goto:load_lesson ~cur:(fun () -> !lesson);
  (by_id "lessons")##.onclick :=
    Dom_html.handler (fun ev ->
        (match Js.Opt.to_option ev##.target with
         | Some t -> (
             match Js.Opt.to_option (t##getAttribute (Js.string "data-i")) with
             | Some s -> set_hidden "lessons" true; load_lesson (int_of_string (Js.to_string s))
             | None -> ())
         | None -> ());
        Js._false);
  let on id f = (by_id id)##.onclick := Dom_html.handler (fun _ -> f (); Js._false) in
  on "pnext" advance;
  on "phint" (fun () -> if !phase = Playing then (hinted := true; render ()));
  on "pretry" (fun () -> reset_round (); render ());
  let first = ref 0 in
  Array.iteri (fun i _ -> if !first = i && ls_get (done_key i) <> None then incr first) lessons;
  load_lesson (min !first (Array.length lessons - 1))
