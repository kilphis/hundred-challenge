(* 入口。タイトル・練習・どんどん・ゴルフの切り替えと、キー入力の振り分けだけ。 *)

open Js_of_ocaml
open Ui

let mode = ref "title"

let set_mode m =
  mode := m;
  if m <> "title" then ls_set "golf76:mode" m (* タイトルに戻っても「前回」の印が残るように、モードだけ覚える *);
  let practice_screen = m = "practice" || m = "rush" in
  set_hidden "mode-title" (m <> "title");
  set_hidden "mode-practice" (not practice_screen);
  set_hidden "mode-golf" (m <> "golf");
  (* タイトルでは見出しがあるので、ヘッダの題名・モードの切替・説明は隠す *)
  List.iter (fun id -> set_hidden id (m = "title")) [ "home"; "modes"; "sub" ];
  List.iter
    (fun id ->
      let b = by_id id in
      b##.className := Js.string (if "mode-btn-" ^ m = id then "cur" else ""))
    [ "mode-btn-practice"; "mode-btn-rush"; "mode-btn-golf" ];
  set_html (by_id "sub")
    (match m with
     | "practice" -> "お手本を見ながら打って、手に覚えさせる。1問を3回くり返します。"
     | "rush" ->
         Printf.sprintf "1問は1回だけ。毎回ちがう式がランダムに出て(%d 種類・%d万通り)、打ち終えたら止まって、Enter で次へ。数をこなす用。"
           (List.length Golf_core.Variant_defs.pool) ((Golf_core.Variants.total Golf_core.Variant_defs.pool + 5000) / 10000)
     | "golf" -> "お題の式を最少の打鍵数で。最短(par)は打ち終わるまで見せません。"
     | _ -> "");
  if m = "title" then begin
    Title.render ()
  end
  else if practice_screen then begin
    let was = !Practice.rush in
    if m = "rush" then (if not was then (Practice.set_rush true; Practice.load_rush ()) else Practice.render ())
    else if was then (Practice.set_rush false; Practice.load_lesson !Practice.lesson)
    else Practice.render ()
  end
  else Golf.render ()

(* タイトルから始める。番号があれば、その問題(レッスン/ホール)から *)
let start m idx =
  if m = "rush" then Practice.set_rush false (* 「どんどん」は始めるたびに数え直す *);
  set_mode m;
  match (m, idx) with
  | "practice", Some i -> Practice.load_lesson i
  | "golf", Some i -> Golf.load_hole i
  | _ -> ()

let () =
  Golf.init ();
  Practice.init ();
  Sound.init ();
  Title.init ();
  Title.start := start;
  ignore
    (Dom_html.addEventListener doc Dom_html.Event.keydown
       (Dom_html.handler (fun e ->
            (match !mode with "golf" -> Golf.on_key e | "title" -> Title.on_key e | _ -> Practice.on_key e);
            Js._true))
       Js._true);
  let on id m = (by_id id)##.onclick := Dom_html.handler (fun _ -> set_mode m; Js._false) in
  on "mode-btn-practice" "practice";
  on "mode-btn-rush" "rush";
  on "mode-btn-golf" "golf";
  on "home" "title";
  (* CDN の KaTeX は遅れて読み込まれるので、読み込み後にもう一度描く *)
  Dom_html.window##.onload :=
    Dom_html.handler (fun _ ->
        (match !mode with "golf" -> Golf.render () | "title" -> Title.render () | _ -> Practice.render ());
        Js._true);
  set_mode "title"
