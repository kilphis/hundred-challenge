(* スニペットエンジン(状態機械)。1打鍵ごとに state → state。副作用なし。
   状態: 文章・カーソル・選択の端・「いま巡っているタブストップの群」。
   Latex Suite の動き:
   - A つきは打った瞬間に展開、無しは Tab で展開
   - $0 がいちばん先。Tab で $1, $2 … と巡る。同じ番号は鏡(片方に打つともう片方にも出る)
   - 展開の中でまた展開できる(新しい群が先頭に積まれる)
   - 巡るものが無い Tab は「閉じ括弧・$ の外へ出る」(tabout)
   仮定(Latex Suite の本物で未確認): 最後の群で Tab を押すと、巡りを終えて同じ打鍵で tabout する。 *)

open Snippet

type key = Char of char | Tab | Backspace | Enter | Left | Right

type rng = { lo : int; hi : int }
type group = { idx : int; rs : rng list (* 先頭が最初の出現 *) }
type state = { text : string; cur : int; anc : int; groups : group list }

type rules = { autopair : bool; tabout : bool }

let default_rules = { autopair = true; tabout = true }
let empty = { text = ""; cur = 0; anc = 0; groups = [] }
let has_selection st = st.cur <> st.anc

(* ---- いまどのモードか($ の数え方) ---- *)

type mode = Text | Inline | Block

let mode_at text pos =
  let st = ref Text in
  let i = ref 0 in
  while !i < pos do
    (match text.[!i] with
     | '\\' -> incr i
     | '$' -> (
         let dbl = !i + 1 < pos && text.[!i + 1] = '$' in
         match !st with
         | Text -> if dbl then (st := Block; incr i) else st := Inline
         | Inline -> st := Text
         | Block -> if dbl then (st := Text; incr i))
     | _ -> ());
    incr i
  done;
  !st

let allowed (o : opts) = function
  | Text -> o.anywhere || o.text
  | Inline -> o.anywhere || o.inline
  | Block -> o.anywhere || o.block

let word_delims = ".,+-\n\t :;!?\\/{}[]()=~$'\"|`<>*^%#@&"
let is_delim c = String.contains word_delims c

(* ---- 位置の更新(範囲を編集に追従させる) ---- *)

let shift_pos ~a ~b ~len ~right p =
  if p < a then p
  else if p > b then p + len - (b - a)
  else if a = b then if right then p + len else p
  else if p = a then p
  else a + len

(* owner: いま打っている範囲(挿入で伸びる)。それ以外は挿入点にあれば後ろへずれる *)
let shift_rng ~a ~b ~len ~owner r =
  if owner then
    { lo = shift_pos ~a ~b ~len ~right:false r.lo; hi = shift_pos ~a ~b ~len ~right:true r.hi }
  else { lo = shift_pos ~a ~b ~len ~right:true r.lo; hi = shift_pos ~a ~b ~len ~right:(r.lo >= a) r.hi }

let apply_edit st ~a ~b ~s ~owner =
  let len = String.length s in
  let n = String.length st.text in
  let text = String.sub st.text 0 a ^ s ^ String.sub st.text b (n - b) in
  let groups =
    List.mapi
      (fun gi g ->
        { g with rs = List.mapi (fun ri r -> shift_rng ~a ~b ~len ~owner:(owner = Some (gi, ri)) r) g.rs })
      st.groups
  in
  let sp = shift_pos ~a ~b ~len ~right:true in
  { text; cur = sp st.cur; anc = sp st.anc; groups }

let find_owner st a b =
  match st.groups with
  | g :: _ ->
      let rec go i = function
        | [] -> None
        | r :: rest -> if r.lo <= a && b <= r.hi then Some (0, i) else go (i + 1) rest
      in
      go 0 g.rs
  | [] -> None

let set_range st gi rj r =
  {
    st with
    groups =
      List.mapi
        (fun i g -> if i <> gi then g else { g with rs = List.mapi (fun j x -> if j = rj then r else x) g.rs })
        st.groups;
  }

(* 鏡: 打った範囲(gi, ri)の中身を、同じ群の他の範囲へ写す *)
let sync st (gi, ri) =
  match List.nth_opt st.groups gi with
  | None -> st
  | Some g ->
      let src = List.nth g.rs ri in
      let content = String.sub st.text src.lo (src.hi - src.lo) in
      let rec loop st rj =
        if rj >= List.length g.rs then st
        else if rj = ri then loop st (rj + 1)
        else
          let r = List.nth (List.nth st.groups gi).rs rj in
          if String.sub st.text r.lo (r.hi - r.lo) = content then loop st (rj + 1)
          else
            let st' = apply_edit st ~a:r.lo ~b:r.hi ~s:content ~owner:None in
            loop (set_range st' gi rj { lo = r.lo; hi = r.lo + String.length content }) (rj + 1)
      in
      loop st 0

(* 選択範囲(なければカーソル位置)を s に置き換え、カーソルを s の caret 文字目に置く *)
let edit_sel ?caret st s =
  let a = min st.cur st.anc and b = max st.cur st.anc in
  let owner = find_owner st a b in
  let st1 = apply_edit st ~a ~b ~s ~owner in
  let p = a + match caret with Some c -> c | None -> String.length s in
  let st2 = { st1 with cur = p; anc = p } in
  match owner with Some o -> sync st2 o | None -> st2

let select_head st =
  match st.groups with
  | g :: _ -> let r = List.hd g.rs in { st with cur = r.hi; anc = r.lo }
  | [] -> st

(* ---- スニペットの探索と展開 ---- *)

(* カーソルの手前で終わるトリガーを探す。typed があれば「いま打った文字」を末尾に足して見る *)
let find_match (d : dict) st ~(typed : char option) : (Snippet.t * int * string list) option =
  let before0 = String.sub st.text 0 st.cur in
  let before = match typed with Some c -> before0 ^ String.make 1 c | None -> before0 in
  let len = String.length before in
  if len = 0 then None
  else
    let mode = mode_at st.text st.cur in
    let auto = typed <> None in
    let rec go = function
      | [] -> None
      | (s : Snippet.t) :: rest ->
          if s.opts.auto <> auto || not (allowed s.opts mode) then go rest
          else
            let r =
              match s.kind with
              | Plain t ->
                  let tl = String.length t in
                  if tl > 0 && tl <= len && String.sub before (len - tl) tl = t then Some (len - tl, [])
                  else None
              | Rx re -> Regex.match_at_end re before
            in
            (match r with
             | Some (start, caps) when (not s.opts.word) || start = 0 || is_delim before.[start - 1] ->
                 Some (s, start, caps)
             | _ -> go rest)
    in
    go d.by_last.(Char.code before.[len - 1])

let expand st (sn : Snippet.t) ~start caps =
  let text, stops = Snippet.render sn.pieces caps in
  let a = start and b = st.cur in
  let owner = find_owner st a b in
  let st1 = apply_edit st ~a ~b ~s:text ~owner in
  (* 新しい群(番号の小さい順)。範囲は展開後の絶対位置 *)
  let idxs = List.sort_uniq compare (List.map (fun (k, _, _) -> k) stops) in
  let new_groups =
    List.map
      (fun k ->
        {
          idx = k;
          rs =
            List.filter_map
              (fun (k', off, d) -> if k' = k then Some { lo = a + off; hi = a + off + String.length d } else None)
              stops;
        })
      idxs
  in
  let p = a + String.length text in
  let st2 = { st1 with cur = p; anc = p; groups = new_groups @ st1.groups } in
  let st3 = match owner with Some (_, ri) -> sync st2 (List.length new_groups, ri) | None -> st2 in
  if new_groups = [] then st3 else select_head st3

(* ---- 各キー ---- *)

let closer_of = function '(' -> Some ')' | '[' -> Some ']' | '{' -> Some '}' | _ -> None
let is_closer c = c = ')' || c = ']' || c = '}'
let can_pair = function
  | None -> true
  | Some c -> String.contains " \n)]}$:;>" c

let insert_char rules st c =
  let n = String.length st.text in
  let next = if st.cur < n then Some st.text.[st.cur] else None in
  if rules.autopair && is_closer c && next = Some c then { st with cur = st.cur + 1; anc = st.cur + 1 }
  else
    match closer_of c with
    | Some cl when rules.autopair && can_pair next -> edit_sel ~caret:1 st (String.make 1 c ^ String.make 1 cl)
    | _ -> edit_sel st (String.make 1 c)

let delete_back rules st =
  if has_selection st then edit_sel st ""
  else if st.cur = 0 then st
  else
    let n = String.length st.text in
    let paired =
      rules.autopair && st.cur < n && closer_of st.text.[st.cur - 1] = Some st.text.[st.cur]
    in
    let a = st.cur - 1 and b = if paired then st.cur + 1 else st.cur in
    let owner = find_owner st a b in
    let st1 = apply_edit st ~a ~b ~s:"" ~owner in
    let st2 = { st1 with cur = a; anc = a } in
    match owner with Some o -> sync st2 o | None -> st2

let tabout rules st =
  if (not rules.tabout) || mode_at st.text st.cur = Text then st
  else
    let n = String.length st.text in
    let rec scan i depth =
      if i >= n then None
      else
        match st.text.[i] with
        | '(' | '[' | '{' -> scan (i + 1) (depth + 1)
        | ')' | ']' | '}' -> if depth = 0 then Some (i + 1) else scan (i + 1) (depth - 1)
        | '$' -> Some (if i + 1 < n && st.text.[i + 1] = '$' then i + 2 else i + 1)
        | _ -> scan (i + 1) depth
    in
    match scan st.cur 0 with Some j -> { st with cur = j; anc = j } | None -> st

(* 1打鍵を進める。戻り値の option は、この打鍵で展開されたスニペット *)
let step rules (d : dict) st (k : key) : state * Snippet.t option =
  match k with
  | Char c -> (
      let st = if has_selection st then edit_sel st "" else st in
      match find_match d st ~typed:(Some c) with
      | Some (sn, start, caps) -> (expand st sn ~start caps, Some sn)
      | None -> (insert_char rules st c, None))
  | Enter -> (edit_sel st "\n", None)
  | Backspace -> (delete_back rules st, None)
  | Left ->
      let p = if has_selection st then min st.cur st.anc else max 0 (st.cur - 1) in
      ({ st with cur = p; anc = p }, None)
  | Right ->
      let p = if has_selection st then max st.cur st.anc else min (String.length st.text) (st.cur + 1) in
      ({ st with cur = p; anc = p }, None)
  | Tab -> (
      match find_match d st ~typed:None with
      | Some (sn, start, caps) -> (expand st sn ~start caps, Some sn)
      | None -> (
          match st.groups with
          | _ :: (_ :: _ as rest) -> (select_head { st with groups = rest }, None)
          | [ _ ] -> (tabout rules { st with groups = [] }, None)
          | [] -> (tabout rules st, None)))

let run rules d st keys = List.fold_left (fun st k -> fst (step rules d st k)) st keys

(* 文字列を1文字ずつ打つ(改行は Enter) *)
let keys_of_string s =
  List.init (String.length s) (fun i -> if s.[i] = '\n' then Enter else Char s.[i])

let key_label = function
  | Char ' ' -> "␣"
  | Char c -> String.make 1 c
  | Tab -> "Tab"
  | Backspace -> "⌫"
  | Enter -> "⏎"
  | Left -> "←"
  | Right -> "→"

(* 探索の重複判定に使う文字列 *)
let key st =
  let g =
    String.concat ";"
      (List.map
         (fun g -> string_of_int g.idx ^ ":" ^ String.concat "," (List.map (fun r -> Printf.sprintf "%d-%d" r.lo r.hi) g.rs))
         st.groups)
  in
  Printf.sprintf "%s\000%d/%d\000%s" st.text st.cur st.anc g

(* 打鍵列の書き方: ふつうの文字はそのまま、<T>=Tab <B>=Backspace <L>=← <R>=→ <E>=Enter。空白は空白キー *)
let keys_of_notation (s : string) : key list =
  let n = String.length s in
  let rec go i acc =
    if i >= n then List.rev acc
    else if i + 2 < n && s.[i] = '<' && s.[i + 2] = '>' then
      let k =
        match s.[i + 1] with
        | 'T' -> Tab | 'B' -> Backspace | 'L' -> Left | 'R' -> Right | 'E' -> Enter
        | c -> invalid_arg (Printf.sprintf "keys_of_notation: <%c>" c)
      in
      go (i + 3) (k :: acc)
    else go (i + 1) ((if s.[i] = '\n' then Enter else Char s.[i]) :: acc)
  in
  go 0 []
