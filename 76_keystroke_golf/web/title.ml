(* タイトル画面。モードを選んで始める・収録されている問題の表を見る。
   問題の中身は core/exercises.ml と core/targets.ml をそのまま読む(ここに問題を書かない。増やせば表も増える)。
   モードの切り替えは app.ml が持つので、始める処理は `start` に app.ml が差し込む(循環を避ける)。 *)

open Js_of_ocaml
open Golf_core
open Ui

(* start モード 番号 : モードを始める。番号があればその問題から *)
let start : (string -> int option -> unit) ref = ref (fun _ _ -> ())

let tab = ref "lessons" (* 表に出すもの: "lessons"(練習・どんどんの問題) | "holes"(ゴルフのお題) *)
let show_keys = ref false (* 表にお手本のキーも出すか。既定は隠す(覚えたかの確認に使えるように) *)

let lessons = Practice.lessons
let holes = Golf.holes

(* ---- 進み ---- *)
let count_if n f =
  let c = ref 0 in
  for i = 0 to n - 1 do if f i then incr c done;
  !c

let lesson_done i = ls_get (Practice.done_key i) <> None
let hole_done i = ls_int (Golf.best_key i) <> None

(* ---- 見出しの下の見本: 実際にエンジンを通した結果を出す(嘘にならない) ---- *)
let demo_notation = "mk//a<T>b"

let render_demo () =
  let keys = Engine.keys_of_notation demo_notation in
  let st = List.fold_left (fun s k -> fst (Engine.step Practice.rules Practice.dict s k)) Engine.empty keys in
  set_html (by_id "tdemo")
    (Printf.sprintf
       "<span class=\"pars\" style=\"margin:0\">%s</span><span class=\"arrow\">⇒</span><span class=\"tx\" id=\"tdemo-tx\"></span><span class=\"cnt\">%d 文字の式が %d 打</span>"
       (String.concat "" (List.map (fun k -> key_chip (Engine.key_label k)) keys))
       (String.length st.text) (List.length keys));
  katex_render (by_id "tdemo-tx") (math_of st.text)

(* ---- モードのカード ---- *)
let card ~m ~no ~name ~lead ~prog ~last =
  Printf.sprintf
    "<article class=\"mc\" data-m=\"%s\"><div class=\"mtop\"><span class=\"mno\">%d</span>%s</div><h3>%s</h3><p>%s</p><div class=\"prog\">%s</div><button class=\"btn primary\" data-m=\"%s\">はじめる</button></article>"
    m no
    (if last = m then "<span class=\"last\">前回</span>" else "")
    name lead prog m

let render_cards () =
  let nl = Array.length lessons and nh = Array.length holes in
  let last = match ls_get "golf76:mode" with Some m -> m | None -> "" in
  set_html (by_id "tcards")
    (String.concat ""
       [
         card ~m:"practice" ~no:1 ~name:"練習"
           ~lead:"お手本のキーを見ながら打つ。同じ問題を 3 ラウンド(見ながら → 次の1打は出さない → お手本なし)くり返して、手に覚えさせる。はじめての人向け。"
           ~prog:(Printf.sprintf "%d / %d レッスンをクリア" (count_if nl lesson_done) nl) ~last;
         card ~m:"rush" ~no:2 ~name:"どんどん"
           ~lead:"1問は1回だけ。順番はばらばらで、打ち終えたら止まって、Enter で次へ。知っている式を数でこなしたい人向け。"
           ~prog:(Printf.sprintf "全 %d 問からランダムに出題" nl) ~last;
         card ~m:"golf" ~no:3 ~name:"ゴルフ"
           ~lead:"お題の式を、なるべく少ない打鍵数で打つ。最短(par)は打ち終わるまで見えない。覚えたあとの腕試し。"
           ~prog:(Printf.sprintf "%d / %d ホールをクリア" (count_if nh hole_done) nh) ~last;
       ])

(* ---- 問題の表 ---- *)
let keys_cell (ex : Exercises.t) =
  "<td class=\"ks\"><div class=\"kc\">"
  ^ String.concat "" (List.map (fun k -> key_chip (Engine.key_label k)) (Engine.keys_of_notation ex.keys))
  ^ "</div></td>"

let lesson_state i =
  match ls_get (Practice.done_key i) with
  | Some s -> (
      match String.split_on_char ',' s with
      | [ t; m ] -> ("done", Printf.sprintf "✓ %s 秒・ミス %s" (esc t) (esc m))
      | _ -> ("done", "✓"))
  | None -> ("", "—")

let hole_state i =
  match ls_int (Golf.best_key i) with
  | Some b ->
      ( "done",
        match ls_int (Golf.par_key i) with
        | Some p -> Printf.sprintf "✓ ベスト %d 打 ・ par %d" b p
        | None -> Printf.sprintf "✓ ベスト %d 打" b )
  | None -> ("", "—")

let render_table () =
  let nl = Array.length lessons and nh = Array.length holes in
  let tabbtn id label = Printf.sprintf "<button class=\"kb %s\" data-tab=\"%s\">%s</button>" (if !tab = id then "cur" else "") id label in
  set_html (by_id "ttabs")
    (tabbtn "lessons" (Printf.sprintf "練習・どんどん %d問" nl)
     ^ tabbtn "holes" (Printf.sprintf "ゴルフ %dホール" nh)
     ^ if !tab = "lessons" then Printf.sprintf "<button class=\"kb\" id=\"tkeys\">お手本のキー: %s</button>" (if !show_keys then "出す" else "隠す") else "");
  let b = Buffer.create 4096 in
  if !tab = "lessons" then begin
    set_html (by_id "tnote") "「練習」と「どんどん」は、この表の問題から出します。行をクリックすると、その問題を練習で始めます。";
    Buffer.add_string b
      (Printf.sprintf "<thead><tr><th>#</th><th>題名</th><th>式</th><th>覚えること</th>%s<th>クリア</th></tr></thead><tbody>"
         (if !show_keys then "<th>お手本のキー</th>" else ""));
    Array.iteri
      (fun i (ex : Exercises.t) ->
        let cls, st = lesson_state i in
        Buffer.add_string b
          (Printf.sprintf "<tr data-m=\"practice\" data-i=\"%d\"><td class=\"no\">%d</td><td class=\"nm\">%s</td><td class=\"tx\" id=\"tt-p-%d\"></td><td class=\"nt\">%s</td>%s<td class=\"st %s\">%s</td></tr>"
             i (i + 1) (esc ex.title) i (esc ex.note) (if !show_keys then keys_cell ex else "") cls st))
      lessons
  end
  else begin
    set_html (by_id "tnote")
      "ゴルフのお題。最短(par)と打ち方は、そのお題を打ち終えるまで見せません(クリア済みのお題だけ par が出ます)。行をクリックすると、そのお題から始めます。";
    Buffer.add_string b "<thead><tr><th>#</th><th>題名</th><th>式</th><th>記録</th></tr></thead><tbody>";
    Array.iteri
      (fun i (h : Targets.t) ->
        let cls, st = hole_state i in
        Buffer.add_string b
          (Printf.sprintf "<tr data-m=\"golf\" data-i=\"%d\"><td class=\"no\">%d</td><td class=\"nm\">%s</td><td class=\"tx\" id=\"tt-g-%d\"></td><td class=\"st %s\">%s</td></tr>"
             i (i + 1) (esc h.title) i cls st))
      holes
  end;
  Buffer.add_string b "</tbody>";
  set_html (by_id "ttable") (Buffer.contents b);
  if !tab = "lessons" then Array.iteri (fun i (ex : Exercises.t) -> katex_render (by_id (Printf.sprintf "tt-p-%d" i)) (math_of ex.text)) lessons
  else Array.iteri (fun i (h : Targets.t) -> katex_render (by_id (Printf.sprintf "tt-g-%d" i)) (math_of h.text)) holes

let render () =
  set_html (by_id "total") "";
  render_demo ();
  render_cards ();
  render_table ()

(* ---- 操作(イベント委譲) ---- *)
let closest (t : Dom_html.element Js.t) sel : Dom_html.element Js.t option =
  let r : Dom_html.element Js.t Js.opt = Js.Unsafe.meth_call t "closest" [| Js.Unsafe.inject (Js.string sel) |] in
  Js.Opt.to_option r

let attr (el : Dom_html.element Js.t) name = Option.map Js.to_string (Js.Opt.to_option (el##getAttribute (Js.string name)))

let init () =
  (by_id "mode-title")##.onclick :=
    Dom_html.handler (fun ev ->
        (match Js.Opt.to_option ev##.target with
         | None -> ()
         | Some t -> (
             match closest t "[data-tab]" with
             | Some b -> (match attr b "data-tab" with Some s -> tab := s; render_table () | None -> ())
             | None ->
                 if Option.is_some (closest t "#tkeys") then (show_keys := not !show_keys; render_table ())
                 else
                   match closest t "[data-m]" with
                   | Some b -> (
                       match attr b "data-m" with
                       | Some m -> !start m (Option.bind (attr b "data-i") int_of_string_opt)
                       | None -> ())
                   | None -> ()));
        Js._true)

(* タイトルでのキー: 1 / 2 / 3 でモードを始める *)
let on_key (e : Dom_html.keyboardEvent Js.t) =
  if not (typing_in_form e) then
    match key_of_event e with
    | Some (Engine.Char '1') -> !start "practice" None
    | Some (Engine.Char '2') -> !start "rush" None
    | Some (Engine.Char '3') -> !start "golf" None
    | _ -> ()
