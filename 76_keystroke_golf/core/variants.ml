(* どんどんモードの問題の作り手(仕組み)。中身=問題の種類は variant_defs.ml。
   1種類(family)は「選択肢のスロット」の並び。各スロットから1つずつ選んでつなげたものが1問になる。
   選択肢は (打つキー, できる文字列) の組。mk と前後の $ は自動で付く。
   選び方の番号(0 .. size-1)から問題を作れるので、全部を並べずに数えられ、テストでも抜き取れる。 *)

type part = string * string

type family = {
  name : string; (* 画面に出す題名 *)
  note : string; (* 何を覚える種類か。1〜2文 *)
  slots : part list list;
}

let size f = List.fold_left (fun a s -> a * List.length s) 1 f.slots

(* i 番目の問題。最後のスロットがいちばん細かく変わる(混合基数) *)
let nth f i : Exercises.t =
  let rec go i = function
    | [] -> []
    | s :: rest ->
        let inner = List.fold_left (fun a s -> a * List.length s) 1 rest in
        List.nth s (i / inner) :: go (i mod inner) rest
  in
  let ps = go i f.slots in
  {
    Exercises.title = f.name;
    note = f.note;
    keys = "mk" ^ String.concat "" (List.map fst ps);
    text = "$" ^ String.concat "" (List.map snd ps) ^ "$";
  }

(* 練習の1レッスンを、選択肢が1つだけの種類にする(mk と $ を外す) *)
let of_exercise (e : Exercises.t) : family =
  let n = String.length e.keys and m = String.length e.text in
  { name = e.title; note = e.note; slots = [ [ (String.sub e.keys 2 (n - 2), String.sub e.text 1 (m - 2)) ] ] }

let total fs = List.fold_left (fun a f -> a + size f) 0 fs

(* 選択肢が1つだけの種類は、増やした種類より出にくくする *)
let weight f = if size f = 1 then 1 else 3

(* 種類をえらんでから、その中の1問をえらぶ(式の数が多い種類だけが出続けないように)。
   avoid が true の問題(直前と同じ・直近に出した)は引き直す。30回で諦める。
   rnd n は 0 .. n-1 の乱数。 *)
let pick ~(rnd : int -> int) ~(avoid : Exercises.t -> bool) (fs : family list) : Exercises.t =
  let tw = List.fold_left (fun a f -> a + weight f) 0 fs in
  let rec find r = function
    | [ f ] -> f
    | f :: rest -> if r < weight f then f else find (r - weight f) rest
    | [] -> invalid_arg "Variants.pick"
  in
  let rec draw n =
    let f = find (rnd tw) fs in
    let ex = nth f (rnd (size f)) in
    if n > 0 && avoid ex then draw (n - 1) else ex
  in
  draw 30
