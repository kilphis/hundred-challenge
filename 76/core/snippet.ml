(* スニペットの型・オプション・置換テンプレートの解析・辞書(索引つき)。
   Latex Suite の書式に合わせる: trigger(文字列か正規表現)・replacement・options・priority。 *)

type raw = {
  trigger : string;
  re_literal : bool; (* JS の /.../ で書かれていたか(true なら r オプションなしでも正規表現) *)
  replacement : string;
  options : string;
  priority : int;
  desc : string;
}

type kind = Plain of string | Rx of Regex.t

type opts = {
  auto : bool; (* A: 打ったらすぐ展開。無ければ Tab で展開 *)
  word : bool; (* w: 直前が単語の区切りのときだけ *)
  text : bool; (* t *)
  inline : bool; (* n(m も含む) *)
  block : bool; (* M(m も含む) *)
  anywhere : bool; (* モード指定なし *)
  supported : bool; (* v/c/C/T は未対応。false なら辞書に入れても働かない *)
}

type piece = Lit of string | Stop of int * string (* 番号, 既定の文字 *) | Cap of int

type t = {
  id : int;
  raw : raw;
  kind : kind;
  opts : opts;
  pieces : piece list;
  last : char list option; (* 一致の最後の文字になりうる文字。None はどれでも *)
}

let parse_opts (s : string) : opts =
  let has c = String.contains s c in
  let anywhere = not (has 't' || has 'm' || has 'M' || has 'n') in
  {
    auto = has 'A';
    word = has 'w';
    text = has 't';
    inline = has 'm' || has 'n';
    block = has 'm' || has 'M';
    anywhere;
    supported = not (has 'v' || has 'c' || has 'C' || has 'T');
  }

let replace_all ~sub ~by s =
  let n = String.length sub and len = String.length s in
  let b = Buffer.create len in
  let i = ref 0 in
  while !i < len do
    if !i + n <= len && String.sub s !i n = sub then (Buffer.add_string b by; i := !i + n)
    else (Buffer.add_char b s.[!i]; incr i)
  done;
  Buffer.contents b

(* ${GREEK} などの変数を展開する *)
let subst_vars (vars : (string * string) list) (s : string) : string =
  List.fold_left (fun acc (k, v) -> replace_all ~sub:k ~by:v acc) s vars

(* 置換文字列 → 部品の列。 $N / ${N:既定} / ${VISUAL} / [[N]] を拾う *)
let parse_template (s : string) : piece list =
  let n = String.length s in
  let buf = Buffer.create 16 in
  let out = ref [] in
  let flush () =
    if Buffer.length buf > 0 then (out := Lit (Buffer.contents buf) :: !out; Buffer.clear buf)
  in
  let is_digit c = c >= '0' && c <= '9' in
  let read_int i =
    let j = ref i in
    while !j < n && is_digit s.[!j] do incr j done;
    (int_of_string (String.sub s i (!j - i)), !j)
  in
  let i = ref 0 in
  while !i < n do
    let c = s.[!i] in
    if c = '[' && !i + 3 < n && s.[!i + 1] = '[' && is_digit s.[!i + 2] then begin
      let (k, j) = read_int (!i + 2) in
      if j + 1 < n && s.[j] = ']' && s.[j + 1] = ']' then (flush (); out := Cap k :: !out; i := j + 2)
      else (Buffer.add_char buf c; incr i)
    end
    else if c = '$' && !i + 1 < n && is_digit s.[!i + 1] then begin
      let (k, j) = read_int (!i + 1) in
      flush (); out := Stop (k, "") :: !out; i := j
    end
    else if c = '$' && !i + 2 < n && s.[!i + 1] = '{' && is_digit s.[!i + 2] then begin
      let (k, j) = read_int (!i + 2) in
      if j < n && s.[j] = ':' then begin
        match String.index_from_opt s j '}' with
        | Some e ->
            flush (); out := Stop (k, String.sub s (j + 1) (e - j - 1)) :: !out; i := e + 1
        | None -> Buffer.add_char buf c; incr i
      end
      else if j < n && s.[j] = '}' then (flush (); out := Stop (k, "") :: !out; i := j + 1)
      else (Buffer.add_char buf c; incr i)
    end
    else if c = '$' && !i + 9 <= n && String.sub s !i 9 = "${VISUAL}" then (i := !i + 9) (* 選択は未対応: 空 *)
    else (Buffer.add_char buf c; incr i)
  done;
  flush ();
  List.rev !out

(* Latex Suite の mk は ${}$0{}$ (ちらつき対策の {} をあとで消す)。ここでは最初から {} 無しで扱う *)
let normalize_replacement (r : string) : string =
  if String.length r >= 3 && String.sub r 0 3 = "${}" then
    replace_all ~sub:"{}$" ~by:"$" ("$" ^ String.sub r 3 (String.length r - 3))
  else r

(* 置換を実際の文字列にする。caps は正規表現のグループ(0 始まり)。
   戻り値: 文字列と、タブストップ [(番号, 文字列内の位置, 既定の文字)] *)
let render (pieces : piece list) (caps : string list) : string * (int * int * string) list =
  let defaults = Hashtbl.create 4 in
  List.iter
    (function
      | Stop (k, d) when d <> "" && not (Hashtbl.mem defaults k) -> Hashtbl.add defaults k d
      | _ -> ())
    pieces;
  let b = Buffer.create 32 in
  let stops = ref [] in
  List.iter
    (function
      | Lit s -> Buffer.add_string b s
      | Cap k -> (match List.nth_opt caps k with Some s -> Buffer.add_string b s | None -> ())
      | Stop (k, _) ->
          let d = try Hashtbl.find defaults k with Not_found -> "" in
          stops := (k, Buffer.length b, d) :: !stops;
          Buffer.add_string b d)
    pieces;
  (Buffer.contents b, List.rev !stops)

let compile_one ~vars id (r : raw) : t =
  let opts = parse_opts r.options in
  let as_regex = r.re_literal || String.contains r.options 'r' in
  let trig = subst_vars vars r.trigger in
  let kind = if as_regex then Rx (Regex.parse trig) else Plain trig in
  let last =
    match kind with
    | Plain s -> if s = "" then Some [] else Some [ s.[String.length s - 1] ]
    | Rx re -> Regex.last_chars re
  in
  { id; raw = r; kind; opts; pieces = parse_template (normalize_replacement r.replacement); last }

(* ---- 辞書 ---- *)

type dict = { all : t list; by_last : t list array (* 最後の文字ごとの候補(優先度順) *) }

let build_dict ~vars (raws : raw list) : dict =
  let compiled =
    raws
    |> List.mapi (fun i r -> (i, r))
    |> List.filter_map (fun (i, r) ->
           match compile_one ~vars i r with
           | s -> if s.opts.supported then Some s else None
           | exception Regex.Parse_error _ -> None)
  in
  (* 優先度の高い順。同じなら辞書の並び順 *)
  let sorted = List.stable_sort (fun a b -> compare b.raw.priority a.raw.priority) compiled in
  let by_last = Array.make 256 [] in
  List.iter
    (fun s ->
      let chars = List.sort_uniq compare (match s.last with Some l -> l | None -> Regex.all_chars) in
      List.iter (fun c -> by_last.(Char.code c) <- s :: by_last.(Char.code c)) chars)
    (List.rev sorted);
  { all = sorted; by_last }

let trigger_text (s : t) = match s.kind with Plain p -> p | Rx r -> "/" ^ r.Regex.source ^ "/"
