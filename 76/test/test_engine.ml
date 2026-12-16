open Golf_core

let d = Lazy.force Dictionary.default
let typed s = Engine.run Engine.default_rules d Engine.empty (Engine.keys_of_string s)
let typed_keys s = (Engine.run Engine.default_rules d Engine.empty (Engine.keys_of_notation s)).text
let run keys = Engine.run Engine.default_rules d Engine.empty keys
let fails = ref 0

let show (st : Engine.state) =
  String.sub st.text 0 st.cur ^ "|" ^ String.sub st.text st.cur (String.length st.text - st.cur)

let check name got want =
  if got = want then Printf.printf "ok   %s\n" name
  else (incr fails; Printf.printf "FAIL %s\n  got : %S\n  want: %S\n" name got want)

let () =
  Printf.printf "辞書: %d 件\n" (List.length d.all);
  check "mk" (show (typed "mk")) "$|$";
  check "mk //" (show (typed "mk//")) "$\\frac{|}{}$";
  check "frac Tab" (show (run (Engine.keys_of_string "mk//a" @ [ Engine.Tab ] @ Engine.keys_of_string "b"))) "$\\frac{a}{b|}$";
  check "frac Tab Tab" (show (run (Engine.keys_of_string "mk//a" @ [ Engine.Tab ] @ Engine.keys_of_string "b" @ [ Engine.Tab ] @ Engine.keys_of_string "c"))) "$\\frac{a}{b}c|$";
  check "alpha" (show (typed "mk@a")) "$\\alpha|$";
  check "paren pair" (show (typed "mk(a)")) "$(a)|$";
  check "sr" (show (typed "mkxsr")) "$x^{2}|$";
  check "hat regex" (show (typed "mkxhat")) "$\\hat{x}|$";
  check "text mode no m-snippet" (show (typed "@a")) "@a|";
  check "begin mirror" (show (run (Engine.keys_of_string "mk" @ [ Engine.Enter ] @ [])) ) "$\n|$";
  List.iter
    (fun (e : Exercises.t) ->
      check ("練習: " ^ e.title) (typed_keys e.keys) e.text)
    Exercises.all;
  Printf.printf "失敗: %d\n" !fails;
  if !fails > 0 then exit 1
