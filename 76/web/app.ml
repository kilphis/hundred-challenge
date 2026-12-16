(* 入口。練習とゴルフの切り替えと、キー入力の振り分けだけ。 *)

open Js_of_ocaml
open Ui

let mode = ref "practice"

let set_mode m =
  mode := m;
  ls_set "golf76:mode" m;
  (by_id "mode-practice")##.hidden := Js.bool (m <> "practice");
  (by_id "mode-golf")##.hidden := Js.bool (m <> "golf");
  List.iter
    (fun id ->
      let b = by_id id in
      b##.className := Js.string (if "mode-btn-" ^ m = id then "cur" else ""))
    [ "mode-btn-practice"; "mode-btn-golf" ];
  set_html (by_id "sub")
    (if m = "practice" then "お手本を見ながら打って、手に覚えさせる。" else "お題の式を最少の打鍵数で。最短(par)は打ち終わるまで見せません。");
  if m = "practice" then Practice.render () else Golf.render ()

let () =
  Golf.init ();
  Practice.init ();
  ignore
    (Dom_html.addEventListener doc Dom_html.Event.keydown
       (Dom_html.handler (fun e -> (if !mode = "practice" then Practice.on_key e else Golf.on_key e); Js._true))
       Js._true);
  let on id m = (by_id id)##.onclick := Dom_html.handler (fun _ -> set_mode m; Js._false) in
  on "mode-btn-practice" "practice";
  on "mode-btn-golf" "golf";
  (* CDN の KaTeX は遅れて読み込まれるので、読み込み後にもう一度描く *)
  Dom_html.window##.onload := Dom_html.handler (fun _ -> (if !mode = "practice" then Practice.render () else Golf.render ()); Js._true);
  set_mode (match ls_get "golf76:mode" with Some "golf" -> "golf" | _ -> "practice")
