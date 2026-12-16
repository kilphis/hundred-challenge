(* 打鍵を1つずつ進めて状態を出す。使い方: dune exec test/trace.exe -- 'mk//a' ('<T>' は Tab, '<B>' は Backspace, '<L>' '<R>')。 *)
open Golf_core
let parse s =
  let n = String.length s in
  let rec go i acc =
    if i >= n then List.rev acc
    else if i + 2 < n && s.[i] = '<' && s.[i+2] = '>' then
      let k = match s.[i+1] with 'T' -> Engine.Tab | 'B' -> Engine.Backspace | 'L' -> Engine.Left | 'R' -> Engine.Right | 'E' -> Engine.Enter | _ -> Engine.Char '?' in
      go (i+3) (k :: acc)
    else go (i+1) ((if s.[i] = '\n' then Engine.Enter else Engine.Char s.[i]) :: acc)
  in go 0 []
let show (st : Engine.state) =
  let a = min st.cur st.anc and b = max st.cur st.anc in
  if a = b then String.sub st.text 0 a ^ "|" ^ String.sub st.text a (String.length st.text - a)
  else String.sub st.text 0 a ^ "[" ^ String.sub st.text a (b - a) ^ "]" ^ String.sub st.text b (String.length st.text - b)
let () =
  let d = Lazy.force Dictionary.default in
  let keys = parse Sys.argv.(1) in
  let st = ref Engine.empty in
  List.iter (fun k ->
    let st', sn = Engine.step Engine.default_rules d !st k in
    st := st';
    Printf.printf "%-4s %-50s %s\n" (Engine.key_label k) (String.escaped (show st'))
      (match sn with Some (s : Snippet.t) -> "← " ^ Snippet.trigger_text s | None -> "")) keys
