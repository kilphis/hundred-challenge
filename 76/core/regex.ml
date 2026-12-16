(* JS 風の小さな正規表現。Latex Suite のトリガーに要る範囲だけを持つ。
   - 構文: 文字・. ・[..]・\d\w\s\D\W\S\b\B・(..)(?:..)・|・* + ? {n,m}(? で非貪欲)・^ $
   - 入れない: 後方参照・先読み・後読み(出てきたら Parse_error)
   機能は3つ: 解析 / 「カーソル位置で終わる一致」の探索 / 一致する文字列の見本づくり(par の探索用) *)

type node =
  | Lit of char
  | Any
  | Set of bool * (char * char) list (* 否定か, 範囲の並び *)
  | Seq of node list
  | Alt of node list
  | Group of int * node
  | Repeat of node * int * int option * bool (* 中身, 最小, 最大, 貪欲か *)
  | Word_b
  | Not_word_b
  | Bol
  | Eol

type t = { ast : node; ngroups : int; source : string }

exception Parse_error of string

let digit = [ ('0', '9') ]
let word = [ ('a', 'z'); ('A', 'Z'); ('0', '9'); ('_', '_') ]
let space = [ (' ', ' '); ('\t', '\t'); ('\n', '\n'); ('\r', '\r') ]
let is_word c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c = '_'
let in_ranges c rs = List.exists (fun (a, b) -> c >= a && c <= b) rs

let parse (source : string) : t =
  let n = String.length source in
  let pos = ref 0 in
  let ngroups = ref 0 in
  let peek () = if !pos < n then Some source.[!pos] else None in
  let adv () = incr pos in
  let fail m = raise (Parse_error (m ^ " in /" ^ source ^ "/")) in
  let escape_char = function 'n' -> '\n' | 't' -> '\t' | 'r' -> '\r' | c -> c in
  let parse_class () =
    (* '[' は読み終えている *)
    let neg = (peek () = Some '^') in
    if neg then adv ();
    let items = ref [] in
    let rec loop () =
      match peek () with
      | None -> fail "unterminated ["
      | Some ']' -> adv ()
      | Some c ->
          adv ();
          let lo =
            if c = '\\' then begin
              match peek () with
              | None -> fail "dangling \\"
              | Some e ->
                  adv ();
                  (match e with
                   | 'd' -> items := digit @ !items; None
                   | 'w' -> items := word @ !items; None
                   | 's' -> items := space @ !items; None
                   | _ -> Some (escape_char e))
            end
            else Some c
          in
          (match lo with
           | None -> ()
           | Some lo ->
               (* a-z の範囲 *)
               if peek () = Some '-' && !pos + 1 < n && source.[!pos + 1] <> ']' then begin
                 adv ();
                 let hi = match peek () with
                   | Some '\\' -> adv (); (match peek () with Some e -> adv (); escape_char e | None -> fail "dangling \\")
                   | Some h -> adv (); h
                   | None -> fail "range" in
                 items := (lo, hi) :: !items
               end
               else items := (lo, lo) :: !items);
          loop ()
    in
    loop ();
    Set (neg, !items)
  in
  let rec parse_alt () =
    let first = parse_seq () in
    if peek () = Some '|' then begin
      let alts = ref [ first ] in
      while peek () = Some '|' do
        adv ();
        alts := parse_seq () :: !alts
      done;
      Alt (List.rev !alts)
    end
    else first
  and parse_seq () =
    let items = ref [] in
    let rec loop () =
      match peek () with
      | None | Some '|' | Some ')' -> ()
      | Some _ ->
          items := parse_term () :: !items;
          loop ()
    in
    loop ();
    match !items with [ x ] -> x | l -> Seq (List.rev l)
  and parse_term () =
    let a = parse_atom () in
    let quant mn mx =
      let greedy = if peek () = Some '?' then (adv (); false) else true in
      Repeat (a, mn, mx, greedy)
    in
    match peek () with
    | Some '*' -> adv (); quant 0 None
    | Some '+' -> adv (); quant 1 None
    | Some '?' -> adv (); quant 0 (Some 1)
    | Some '{' -> (
        (* {n} {n,} {n,m} 。形が合わなければ { は普通の文字 *)
        let save = !pos in
        adv ();
        let num () =
          let st = !pos in
          while (match peek () with Some ('0' .. '9') -> true | _ -> false) do adv () done;
          if !pos = st then None else Some (int_of_string (String.sub source st (!pos - st)))
        in
        match num () with
        | None -> pos := save; a
        | Some mn -> (
            match peek () with
            | Some '}' -> adv (); quant mn (Some mn)
            | Some ',' -> (
                adv ();
                let mx = num () in
                match peek () with
                | Some '}' -> adv (); quant mn mx
                | _ -> pos := save; a)
            | _ -> pos := save; a))
    | _ -> a
  and parse_atom () =
    match peek () with
    | None -> fail "unexpected end"
    | Some c -> (
        adv ();
        match c with
        | '(' ->
            if peek () = Some '?' then begin
              adv ();
              match peek () with
              | Some ':' ->
                  adv ();
                  let r = parse_alt () in
                  if peek () <> Some ')' then fail "missing )";
                  adv (); r
              | _ -> fail "lookaround is not supported"
            end
            else begin
              incr ngroups;
              let g = !ngroups in
              let r = parse_alt () in
              if peek () <> Some ')' then fail "missing )";
              adv ();
              Group (g, r)
            end
        | '[' -> parse_class ()
        | '.' -> Any
        | '^' -> Bol
        | '$' -> Eol
        | '*' | '+' | '?' -> fail "nothing to repeat"
        | '\\' -> (
            match peek () with
            | None -> fail "dangling \\"
            | Some e ->
                adv ();
                (match e with
                 | 'd' -> Set (false, digit)
                 | 'D' -> Set (true, digit)
                 | 'w' -> Set (false, word)
                 | 'W' -> Set (true, word)
                 | 's' -> Set (false, space)
                 | 'S' -> Set (true, space)
                 | 'b' -> Word_b
                 | 'B' -> Not_word_b
                 | '1' .. '9' -> fail "backreference is not supported"
                 | _ -> Lit (escape_char e)))
        | c -> Lit c)
  in
  let ast = parse_alt () in
  if !pos <> n then fail "unmatched )";
  { ast; ngroups = !ngroups; source }

(* ---- 一致 ---- *)

type caps = (int * (int * int)) list

let rec m node (s : string) i (caps : caps) (k : int -> caps -> bool) : bool =
  let len = String.length s in
  match node with
  | Lit c -> i < len && s.[i] = c && k (i + 1) caps
  | Any -> i < len && s.[i] <> '\n' && k (i + 1) caps
  | Set (neg, rs) -> i < len && in_ranges s.[i] rs <> neg && k (i + 1) caps
  | Seq l -> (
      match l with
      | [] -> k i caps
      | [ x ] -> m x s i caps k
      | x :: rest -> m x s i caps (fun j c -> m (Seq rest) s j c k))
  | Alt l -> List.exists (fun x -> m x s i caps k) l
  | Group (g, x) -> m x s i caps (fun j c -> k j ((g, (i, j)) :: List.remove_assoc g c))
  | Repeat (x, mn, mx, greedy) ->
      let rec rep count i caps =
        let more () =
          (match mx with None -> true | Some m -> count < m)
          && m_ x s i caps (fun j c -> if j = i && count >= mn then false else rep (count + 1) j c)
        in
        let stop () = count >= mn && k i caps in
        if greedy then more () || stop () else stop () || more ()
      in
      rep 0 i caps
  | Word_b -> at_boundary s i && k i caps
  | Not_word_b -> (not (at_boundary s i)) && k i caps
  | Bol -> (i = 0 || s.[i - 1] = '\n') && k i caps
  | Eol -> (i = len || s.[i] = '\n') && k i caps

and m_ x s i caps k = m x s i caps k

and at_boundary s i =
  let len = String.length s in
  let a = i > 0 && is_word s.[i - 1] in
  let b = i < len && is_word s.[i] in
  a <> b

let window = 80 (* 末尾からこの文字数より前には遡らない *)

(* s の末尾で終わる一致を探す。いちばん左の開始位置を採る(JS の /(?:re)$/ と同じ)。
   戻り値: (開始位置, [グループ1, 2, ...の文字列]) *)
let match_at_end (re : t) (s : string) : (int * string list) option =
  let e = String.length s in
  let lo = max 0 (e - window) in
  let rec try_from st =
    if st > e then None
    else
      let found = ref None in
      if m re.ast s st [] (fun j c -> if j = e then (found := Some c; true) else false) then
        let groups =
          List.init re.ngroups (fun g ->
              match List.assoc_opt (g + 1) (Option.get !found) with
              | Some (a, b) -> String.sub s a (b - a)
              | None -> "")
        in
        Some (st, groups)
      else try_from (st + 1)
  in
  try_from lo

(* ---- 最後の1文字になりうる文字(索引用) ---- *)

let all_chars = List.init 256 Char.chr

(* 一致の最後の文字になりうる集合。分からなければ None(=どれでも) *)
let last_chars (re : t) : char list option =
  (* 戻り値 (集合, 空文字列に一致しうるか) *)
  let union a b = match (a, b) with Some x, Some y -> Some (x @ y) | _ -> None in
  let rec go node : char list option * bool =
    match node with
    | Lit c -> (Some [ c ], false)
    | Any -> (None, false)
    | Set (neg, rs) -> (Some (List.filter (fun c -> in_ranges c rs <> neg) all_chars), false)
    | Group (_, x) -> go x
    | Alt l ->
        List.fold_left (fun (acc, e) x -> let (s, e') = go x in (union acc s, e || e')) (Some [], false) l
    | Repeat (x, mn, _, _) -> let (s, e) = go x in (s, e || mn = 0)
    | Word_b | Not_word_b | Bol | Eol -> (Some [], true)
    | Seq l ->
        (* 後ろから見る: 最後の要素が空にもなれるなら、その前の要素の集合も足す *)
        let rec back = function
          | [] -> (Some [], true)
          | x :: rest ->
              let (s, e) = go x in
              if e then let (s2, e2) = back rest in (union s s2, e2) else (s, false)
        in
        back (List.rev l)
  in
  let (s, empty) = go re.ast in
  if empty then None else s

(* ---- 見本づくり ----
   alphabet の文字だけを使い、この正規表現に一致しそうな文字列を最大 limit 個返す。
   先頭に置く `\b` `^` などは無視(一致するかは engine が実際に打って確かめる)。 *)
let samples ?(limit = 40) (re : t) (alphabet : char list) : string list =
  let cap l = if List.length l > limit then List.filteri (fun i _ -> i < limit) l else l in
  let dedup l = List.sort_uniq compare l in
  let product a b = cap (dedup (List.concat_map (fun x -> List.map (fun y -> x ^ y) b) a)) in
  let rec go node : string list =
    match node with
    | Lit c -> [ String.make 1 c ]
    | Any -> List.map (String.make 1) alphabet
    | Set (neg, rs) ->
        let cs = List.filter (fun c -> in_ranges c rs <> neg) alphabet in
        List.map (String.make 1) cs
    | Seq l -> List.fold_left (fun acc x -> product acc (go x)) [ "" ] l
    | Alt l -> cap (dedup (List.concat_map go l))
    | Group (_, x) -> go x
    | Repeat (x, mn, mx, _) ->
        let one = go x in
        let upper = match mx with Some m -> min m (max mn 2) | None -> max mn 2 in
        let rec pow k = if k = 0 then [ "" ] else product (pow (k - 1)) one in
        cap (dedup (List.concat_map pow (List.init (upper - mn + 1) (fun i -> mn + i))))
    | Word_b | Not_word_b | Bol | Eol -> [ "" ]
  in
  List.filter (fun s -> s <> "") (go re.ast)
