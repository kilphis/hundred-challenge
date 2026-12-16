(* どんどんの問題の種類を確かめる。全部の問題(多い種類は抜き取り)で、お手本の打鍵が本当にその式になるか。
   `dune test` で確認、`dune exec test/test_variants.exe -- --table` で種類の一覧表。 *)
open Golf_core

let d = Lazy.force Dictionary.default
let typed keys = (Engine.run Engine.default_rules d Engine.empty (Engine.keys_of_notation keys)).text
let limit = 1500 (* 1種類あたりの確認数。これを超える種類は決まった間隔で抜き取る *)

let indices n = if n <= limit then List.init n Fun.id else List.init limit (fun j -> (j * 104729 + 17) mod n)

let table () =
  Printf.printf "| # | 題名 | 通り数 | 例 |\n|--:|---|--:|---|\n";
  List.iteri
    (fun i f ->
      let ex = Variants.nth f (Variants.size f / 2) in
      Printf.printf "| %d | %s | %d | `%s` |\n" (i + 1) f.Variants.name (Variants.size f) ex.Exercises.text)
    Variant_defs.pool;
  Printf.printf "\n種類 %d・合わせて %d 通り\n" (List.length Variant_defs.pool) (Variants.total Variant_defs.pool)

let () =
  if Array.length Sys.argv > 1 && Sys.argv.(1) = "--table" then table ()
  else begin
    let fails = ref 0 and checked = ref 0 in
    List.iter
      (fun (f : Variants.family) ->
        let bad = ref 0 in
        List.iter
          (fun i ->
            let ex = Variants.nth f i in
            incr checked;
            let got = typed ex.keys in
            if got <> ex.text then begin
              incr bad;
              if !bad <= 3 then Printf.printf "FAIL %s #%d\n  keys: %s\n  got : %s\n  want: %s\n" f.name i ex.keys got ex.text
            end)
          (indices (Variants.size f));
        if !bad > 0 then (fails := !fails + !bad; Printf.printf "  → %s: %d / %d 件が合わない\n" f.name !bad (min limit (Variants.size f))))
      Variant_defs.pool;
    (* 抽選: 5000 問引いて、同じ種類が続かない・直近 12 問と同じ式が出ない・全部の種類が出る *)
    let seed = ref 12345 in
    let rnd n = seed := (!seed * 1103515245 + 12345) land 0x3fffffff; (!seed lsr 8) mod n in
    let recent = ref [] and last = ref "" and seen = Hashtbl.create 64 and rep_t = ref 0 and rep_f = ref 0 in
    for _ = 1 to 5000 do
      let avoid (e : Exercises.t) = List.mem e.text !recent || e.title = !last in
      let e = Variants.pick ~rnd ~avoid Variant_defs.pool in
      if List.mem e.text !recent then incr rep_t;
      if e.title = !last then incr rep_f;
      Hashtbl.replace seen e.title ();
      recent := e.text :: List.filteri (fun i _ -> i < 11) !recent;
      last := e.title
    done;
    let names = List.sort_uniq compare (List.map (fun (f : Variants.family) -> f.name) Variant_defs.pool) in
    let missing = List.filter (fun n -> not (Hashtbl.mem seen n)) names in
    Printf.printf "抽選 5000 回: 同じ式が続いた %d・同じ種類が続いた %d・一度も出なかった種類 %d\n" !rep_t !rep_f (List.length missing);
    List.iter (Printf.printf "  出なかった: %s\n") missing;
    if !rep_t > 0 || missing <> [] then incr fails;
    Printf.printf "どんどんの問題: %d 種類・%d 通り(確認 %d 件) 失敗 %d\n" (List.length Variant_defs.pool) (Variants.total Variant_defs.pool) !checked !fails;
    if !fails > 0 then exit 1
  end
