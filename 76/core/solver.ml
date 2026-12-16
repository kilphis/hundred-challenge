(* par(最短打鍵数)の探索。辞書の上で、空の文章から目標の文字列まで最少の打鍵で行く道を探す。
   Dijkstra(費用 = 打鍵数)。1手は次のどれか:
     - Tab / ← / → (1打)
     - 目標のいまの位置にある文字をそのまま打つ(1打)
     - スニペット1つ分の打鍵(トリガーを打つ [+ Tab])。置換の文字が目標と合うものだけ試す
   枝刈り: カーソルの手前は目標の先頭と一致していること、文章が目標より長すぎないこと、など。
   「探索の範囲で最短」であって、Backspace・選択・変数つきトリガーの一部は探さない。 *)

open Engine

type macro = {
  keys : key list;
  cost : int;
  lead : string; (* 置換のうち最初のタブストップより前の文字 *)
  mids : string list; (* そのあとの文字(目標にこの順で出てくること) *)
  skip : int; (* 一致の開始がこの打鍵列の何文字目か(正規表現で前の文字を使うとき) *)
}

let literal_pieces (pieces : Snippet.piece list) caps =
  (* Stop で区切った文字の塊のリスト。最初の塊が lead *)
  let segs = ref [] and cur = Buffer.create 16 in
  List.iter
    (function
      | Snippet.Lit s -> Buffer.add_string cur s
      | Snippet.Cap k -> (match List.nth_opt caps k with Some s -> Buffer.add_string cur s | None -> ())
      | Snippet.Stop (_, d) ->
          Buffer.add_string cur d;
          segs := Buffer.contents cur :: !segs;
          Buffer.clear cur)
    pieces;
  segs := Buffer.contents cur :: !segs;
  List.rev !segs

let macros_of (d : Snippet.dict) (alphabet : char list) : macro list =
  let mk (s : Snippet.t) typed caps start =
    let keys = keys_of_string typed @ if s.opts.auto then [] else [ Tab ] in
    match literal_pieces s.pieces caps with
    | lead :: mids -> Some { keys; cost = List.length keys; lead; mids = List.filter (fun x -> x <> "") mids; skip = start }
    | [] -> None
  in
  List.concat_map
    (fun (s : Snippet.t) ->
      match s.kind with
      | Snippet.Plain t -> if t = "" then [] else Option.to_list (mk s t [] 0)
      | Snippet.Rx re ->
          Regex.samples re alphabet
          |> List.filter_map (fun smp ->
                 match Regex.match_at_end re smp with
                 | Some (start, caps) -> mk s smp caps start
                 | None -> None))
    d.all

(* s の中で sub を from 以降から探す *)
let find_from s sub from =
  let n = String.length s and m = String.length sub in
  let rec go i = if i + m > n then None else if String.sub s i m = sub then Some i else go (i + 1) in
  go from

let is_subseq q t from =
  (* q の文字が t の from 以降にこの順で出てくるか *)
  let j = ref from in
  let ok = ref true in
  String.iter
    (fun c ->
      if !ok then
        match String.index_from_opt t !j c with
        | Some k -> j := k + 1
        | None -> ok := false)
    q;
  !ok

let viable (target : string) st =
  let n = String.length st.text and tn = String.length target in
  let p = min st.cur st.anc in
  let q_start = max st.cur st.anc in
  n <= tn + 10
  && p <= tn
  && (let ok = ref true in
      for i = 0 to p - 1 do if !ok && st.text.[i] <> target.[i] then ok := false done;
      !ok)
  &&
  (* カーソルより後ろの文字は、目標に(順番どおり)含まれていること。
     タブストップの範囲の中(既定の文字・打ちかけの内容)はあとで変わるので数えない *)
  let inside = Array.make (n + 1) false in
  List.iter (fun g -> List.iter (fun r -> for i = r.lo to r.hi - 1 do inside.(i) <- true done) g.rs) st.groups;
  let b = Buffer.create 16 in
  for i = q_start to n - 1 do if not inside.(i) then Buffer.add_char b st.text.[i] done;
  is_subseq (Buffer.contents b) target p

let solve ?(rules = default_rules) ?(max_cost = 30) ?(max_states = 60_000) (d : Snippet.dict) (target : string) :
    key list option =
  let alphabet = List.sort_uniq compare (List.init (String.length target) (String.get target)) in
  let macros = macros_of d alphabet in
  let tn = String.length target in
  let buckets = Array.make (max_cost + 1) [] in
  let best : (string, int) Hashtbl.t = Hashtbl.create 1024 in
  let parent : (string, string * key list) Hashtbl.t = Hashtbl.create 1024 in
  let k0 = key empty in
  Hashtbl.replace best k0 0;
  buckets.(0) <- [ empty ];
  let found = ref None in
  let visited = ref 0 in
  let push st cost keys from_key =
    if cost <= max_cost && viable target st then begin
      let k = key st in
      match Hashtbl.find_opt best k with
      | Some c when c <= cost -> ()
      | _ ->
          Hashtbl.replace best k cost;
          Hashtbl.replace parent k (from_key, keys);
          buckets.(cost) <- st :: buckets.(cost)
    end
  in
  let cost_i = ref 0 in
  while !found = None && !cost_i <= max_cost && !visited < max_states do
    let b = List.rev buckets.(!cost_i) in
    buckets.(!cost_i) <- [];
    List.iter
      (fun st ->
        let k = key st in
        if !found = None && Hashtbl.find best k = !cost_i then begin
          incr visited;
          if st.text = target then found := Some k
          else begin
            let c0 = min st.cur st.anc in
            (* 1打: Tab →(← は探さない) *)
            List.iter
              (fun kk -> push (fst (step rules d st kk)) (!cost_i + 1) [ kk ] k)
              [ Tab; Right ];
            (* 1打: 目標のいまの文字 *)
            if c0 < tn then begin
              let kk = if target.[c0] = '\n' then Enter else Char target.[c0] in
              push (fst (step rules d st kk)) (!cost_i + 1) [ kk ] k
            end;
            (* スニペット1つ分 *)
            List.iter
              (fun mc ->
                let a = c0 + mc.skip in
                let ll = String.length mc.lead in
                if
                  !cost_i + mc.cost <= max_cost
                  && a + ll <= tn
                  && String.sub target a ll = mc.lead
                  &&
                  let pos = ref (a + ll) and ok = ref true in
                  List.iter
                    (fun m ->
                      if !ok then
                        match find_from target m !pos with Some i -> pos := i + String.length m | None -> ok := false)
                    mc.mids;
                  !ok
                then push (Engine.run rules d st mc.keys) (!cost_i + mc.cost) mc.keys k)
              macros
          end
        end)
      b;
    incr cost_i
  done;
  match !found with
  | None -> None
  | Some k ->
      let rec back k acc =
        if k = k0 then acc
        else
          let pk, keys = Hashtbl.find parent k in
          back pk (keys @ acc)
      in
      Some (back k [])
