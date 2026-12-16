(* どんどんモードの問題の種類(中身)。仕組みは variants.ml。
   1種類 = 題名・覚えること・スロットの並び。スロットごとに1つ選んでつなげたものが1問になる。
   選択肢は (打つキー, できる文字列)。mk と前後の $ は自動。<T>=Tab。
   種類の増減・選択肢の追加はこのファイルだけでよい。dune test が全部の打鍵が本当にその式になるかを確かめる。
   一覧は `dune exec test/test_variants.exe -- --table`。 *)

open Variants

let p s = (s, s)
let ps = List.map p
let fam name note slots = { name; note; slots }
let lit k t = [ (k, t) ]
let both xs ys f = List.concat_map (fun x -> List.map (fun y -> f x y) ys) xs (* f は1つ返す *)
let flat xs ys f = List.concat_map (fun x -> List.concat_map (fun y -> f x y) ys) xs (* f は list を返す *)

(* ---- 部品 ---- *)
let vars = ps [ "x"; "y"; "z"; "t"; "u"; "v"; "w"; "a"; "b"; "c"; "n"; "m"; "k"; "p"; "q" ]
let sq23 = [ ("sr", "^{2}"); ("cb", "^{3}") ]
let tab = lit "<T>" ""
let sets = [ ("RR", "\\mathbb{R}"); ("ZZ", "\\mathbb{Z}"); ("NN", "\\mathbb{N}"); ("QQ", "\\mathbb{Q}"); ("CC", "\\mathbb{C}") ]
let greek =
  [ ("@a", "\\alpha"); ("@b", "\\beta"); ("@g", "\\gamma"); ("@d", "\\delta"); ("@e", "\\epsilon"); ("@z", "\\zeta");
    ("@t", "\\theta"); ("@k", "\\kappa"); ("@l", "\\lambda"); ("@s", "\\sigma"); ("@o", "\\omega");
    ("@G", "\\Gamma"); ("@D", "\\Delta"); ("@L", "\\Lambda"); ("@S", "\\Sigma"); ("@O", "\\Omega") ]
let rel =
  [ (" = ", " = "); (" <= ", " \\leq "); (" >= ", " \\geq "); (" != ", " \\neq "); (" -> ", " \\to ");
    (" => ", " \\implies "); (" << ", " \\ll "); (" >> ", " \\gg "); (" simm ", " \\sim "); (" prop ", " \\propto ");
    (" === ", " \\equiv "); (" +- ", " \\pm "); (" ** ", " \\cdot "); (" xx ", " \\times ") ]
let arith = [ (" + ", " + "); (" - ", " - "); (" = ", " = "); (" <= ", " \\leq "); (" >= ", " \\geq ") ]
let accs = [ "hat"; "bar"; "dot"; "tilde"; "vec"; "und" ]
let acc_name = function "und" -> "underline" | a -> a
let accented =
  both (ps [ "x"; "y"; "z"; "v"; "w"; "a"; "b"; "u" ]) accs (fun (v, _) a -> (v ^ a, "\\" ^ acc_name a ^ "{" ^ v ^ "}"))

(* 式の部品(2項・3項の組み合わせ用)。(打鍵, 続きがあるとき括弧などの外へ出す打鍵, 文字) *)
let terms =
  [ ("x", "", "x"); ("y", "", "y"); ("a", "", "a"); ("b", "", "b"); ("n", "", "n"); ("t", "", "t");
    ("xsr", "", "x^{2}"); ("ycb", "", "y^{3}"); ("asr", "", "a^{2}"); ("tsr", "", "t^{2}");
    ("x_i", "<T>", "x_{i}"); ("a_n", "<T>", "a_{n}"); ("y_j", "<T>", "y_{j}"); ("xrdn", "<T>", "x^{n}");
    ("@a", "", "\\alpha"); ("@b", "", "\\beta"); ("@l", "", "\\lambda"); ("@t", "", "\\theta");
    ("xhat", "", "\\hat{x}"); ("vvec", "", "\\vec{v}"); ("ybar", "", "\\bar{y}");
    ("//a<T>b", "<T>", "\\frac{a}{b}"); ("//1<T>x", "<T>", "\\frac{1}{x}"); ("//x<T>2", "<T>", "\\frac{x}{2}");
    ("sqx", "<T>", "\\sqrt{ x }"); ("sqa", "<T>", "\\sqrt{ a }");
    ("(x + y", "<T>", "(x + y)"); ("(a - b", "<T>", "(a - b)");
    ("f(x", "<T>", "f(x)"); ("g(t", "<T>", "g(t)");
    ("RR", "", "\\mathbb{R}"); ("NN", "", "\\mathbb{N}") ]
let mid = List.map (fun (k, e, t) -> (k ^ e, t)) terms
let last = List.map (fun (k, _, t) -> (k, t)) terms

(* ---- 種類の表 ---- *)
let all : family list =
  [
    fam "2乗・3乗" "sr は ^{2}、cb は ^{3}。打ったらそのまま次へ。" [ vars; sq23 ];
    fam "好きな指数" "rd は ^{ } を出して中へ。指数は自分で打ちます。"
      [ vars; List.map (fun e -> ("rd" ^ e, "^{" ^ e ^ "}")) [ "n"; "m"; "k"; "n+1"; "n-1"; "-1"; "2n"; "i"; "10" ] ];
    fam "添字" "_ は _{ } を出して中へ。打ち終えたらそのまま続けられます。"
      [ vars; List.map (fun i -> ("_" ^ i, "_{" ^ i ^ "}")) [ "i"; "j"; "k"; "n"; "m"; "0"; "1"; "2"; "i+1"; "n-1"; "ij" ] ];
    fam "添字と指数" "添字を打ったら Tab で外へ出て、続けて指数。"
      [ vars; List.map (fun i -> ("_" ^ i, "_{" ^ i ^ "}")) [ "i"; "j"; "k"; "n" ]; tab; sq23 ];
    fam "添字の短縮" "xnn・ynn・xp1 などは、1語で添字つきの変数が出ます。"
      [ [ ("xp1", "x_{n+1}"); ("xnn", "x_{n}"); ("ynn", "y_{n}"); ("yii", "y_{i}"); ("yjj", "y_{j}") ];
        [ (" = ", " = "); (" + ", " + "); (" - ", " - "); (" <= ", " \\leq ") ];
        [ ("xnn", "x_{n}"); ("ynn", "y_{n}"); ("xjj", "x_{j}"); ("yii", "y_{i}") ] ];
    fam "分数" "// で分数。Tab で分子から分母へ。"
      [ lit "//" "\\frac{"; ps [ "1"; "a"; "x"; "y"; "n"; "p"; "dy"; "du" ]; lit "<T>" "}{";
        ps [ "2"; "b"; "x"; "y"; "m"; "q"; "dx"; "dt" ]; lit "" "}" ];
    fam "式の分数" "分子・分母に足し算や引き算の式を入れます。Tab で分母へ。"
      [ lit "//" "\\frac{"; ps [ "a + b"; "x - 1"; "x + 1"; "n + 1"; "a - b"; "1 - x"; "2x"; "x + y" ]; lit "<T>" "}{";
        ps [ "c"; "2"; "x + 1"; "x - 1"; "n"; "a + b"; "y"; "2y" ]; lit "" "}" ];
    fam "分母に根号" "分母の中で sq を使います。穴の中でもスニペットは展開できます。"
      [ lit "//" "\\frac{"; ps [ "1"; "a"; "x"; "2"; "n" ]; lit "<T>sq" "}{\\sqrt{ "; vars; lit "" " }}" ];
    fam "分子に根号" "分子の中で sq。根号を抜けて、さらに分数の分子も出てから分母へ(Tab を3回)。"
      [ lit "//sq" "\\frac{\\sqrt{ "; ps [ "a"; "x"; "n"; "b"; "y" ]; lit "<T><T><T>" " }}{"; ps [ "2"; "b"; "x"; "n"; "c" ]; lit "" "}" ];
    fam "分子に指数" "分子に sr・cb を打ってから Tab で分母へ。"
      [ lit "//" "\\frac{"; vars; sq23; lit "<T>" "}{"; ps [ "2"; "3"; "n"; "y"; "m" ]; lit "" "}" ];
    fam "ルート" "sq は \\sqrt{ } を出します(中に空白が入ります)。"
      [ lit "sq" "\\sqrt{ ";
        ps [ "x"; "y"; "n"; "a"; "x + 1"; "x - 1"; "2x"; "1 - x" ]
        @ [ ("xsr + ysr", "x^{2} + y^{2}"); ("asr + bsr", "a^{2} + b^{2}"); ("bsr - 4ac", "b^{2} - 4ac"); ("1 - xsr", "1 - x^{2}") ];
        lit "" " }" ];
    fam "n 乗根" "数字+rt で \\sqrt[n]{ }。数字はそのまま角括弧に入ります。"
      [ List.map (fun d -> (d ^ "rt", "\\sqrt[" ^ d ^ "]{ ")) [ "3"; "4"; "5" ]; ps [ "x"; "a"; "n"; "x + 1"; "2" ]; lit "" " }" ];
    fam "ギリシャ文字の式" "@ のあとに英字。大文字は @G のように大文字で。"
      [ greek; arith; greek ];
    fam "ギリシャ文字と添字・指数" "ギリシャ文字の直後に _ や sr を続けられます。"
      [ greek; [ ("_i", "_{i}"); ("_j", "_{j}"); ("_n", "_{n}"); ("_0", "_{0}"); ("_1", "_{1}"); ("sr", "^{2}"); ("cb", "^{3}"); ("rdn", "^{n}") ] ];
    fam "文字の上の記号" "文字のあとにトリガーを続けると、その文字を包みます(x + hat → \\hat{x})。" [ accented ];
    fam "記号つきの式" "記号つきの文字を2つ、関係の記号でつなぎます。"
      [ accented; [ (" -> ", " \\to "); (" = ", " = "); (" ** ", " \\cdot "); (" xx ", " \\times "); (" + ", " + ") ]; accented ];
    fam "関係の記号" "<= >= != -> => ** などの短縮。前後の空白は普通に打ちます。"
      [ ps [ "x"; "y"; "a"; "b"; "n"; "m"; "f"; "A" ]; rel; ps [ "x"; "y"; "a"; "b"; "0"; "1"; "n"; "B" ] ];
    fam "数の集合に属する" "inn は \\in。RR ZZ NN QQ CC は黒板太字。"
      [ ps [ "x"; "y"; "z"; "n"; "m"; "k"; "a"; "t" ]; lit " inn " " \\in "; sets ];
    fam "集合の演算" "orr は \\cup、and は \\cap、sub= は \\subseteq。"
      [ ps [ "A"; "B"; "C"; "S"; "T"; "X"; "Y" ];
        [ (" orr ", " \\cup "); (" and ", " \\cap "); (" sub= ", " \\subseteq "); (" sup= ", " \\supseteq ") ];
        ps [ "A"; "B"; "C"; "S"; "T"; "X"; "Y" ] ];
    fam "数の空間" "RR のあとに rd で次元を打ちます。2乗・3乗は sr・cb でも。"
      [ sets; [ ("rdn", "^{n}"); ("rdm", "^{m}"); ("rdk", "^{k}"); ("rd2", "^{2}"); ("sr", "^{2}"); ("cb", "^{3}"); ("rdn+1", "^{n+1}") ] ];
    fam "関数の値" "( を打つと ( ) が出て中に入ります。最後の ) は打たなくてよい。"
      [ ps [ "f"; "g"; "h"; "u"; "v"; "F"; "G" ]; lit "(" "(";
        ps [ "x"; "t"; "n"; "y"; "x, y"; "x + 1"; "x - 1"; "2x"; "t - 1"; "n + 1" ]; lit "" ")" ];
    fam "関数の定義" "括弧は Tab で外へ出ます。右辺は sq・// などをそのまま。"
      [ ps [ "f"; "g"; "h"; "u" ]; lit "(" "(";
        List.concat_map
          (fun v ->
            [ (v ^ "<T> = " ^ v ^ "sr", v ^ ") = " ^ v ^ "^{2}"); (v ^ "<T> = " ^ v ^ "cb", v ^ ") = " ^ v ^ "^{3}");
              (v ^ "<T> = sq" ^ v, v ^ ") = \\sqrt{ " ^ v ^ " }"); (v ^ "<T> = //1<T>" ^ v, v ^ ") = \\frac{1}{" ^ v ^ "}");
              (v ^ "<T> = 2" ^ v ^ " + 1", v ^ ") = 2" ^ v ^ " + 1"); (v ^ "<T> = ln " ^ v, v ^ ") = \\ln " ^ v);
              (v ^ "<T> = ee" ^ v, v ^ ") = e^{ " ^ v ^ " }"); (v ^ "<T> = ee-" ^ v, v ^ ") = e^{ -" ^ v ^ " }") ])
          [ "x"; "t"; "u"; "n" ] ];
    fam "ln・log・exp" "ln log exp は前に \\ を付けて出ます。そのあと空白を打って引数。"
      [ [ ("ln", "\\ln"); ("log", "\\log"); ("exp", "\\exp") ]; lit " " " ";
        ps [ "x"; "y"; "n"; "x + 1"; "2x"; "1 - x"; "t"; "a + b" ] ];
    fam "e の指数" "ee は e^{ } を出して中へ。中に式をそのまま打てます。"
      [ lit "ee" "e^{ "; ps [ "x"; "-x"; "2x"; "-t"; "x + 1" ] @ [ ("i@t", "i\\theta"); ("@l t", "\\lambda t"); ("-@l t", "-\\lambda t"); ("i@o t", "i\\omega t"); ("-xsr", "-x^{2}") ];
        lit "" " }" ];
    fam "総和・総乗" "sum・prod のあと Tab で範囲が出ます。i・1・N は打てば置き換わり、そのまま Tab でも通れます。"
      [ [ ("sum", "\\sum"); ("prod", "\\prod") ]; lit "<T>" "";
        List.concat_map
          (fun i ->
            flat [ "1"; "0" ] [ "n"; "N"; "m"; "10" ] (fun lo hi ->
                List.map
                  (fun (bk, bt) -> (i ^ "<T>" ^ lo ^ "<T>" ^ hi ^ "<T>" ^ bk, "_{" ^ i ^ "=" ^ lo ^ "}^{" ^ hi ^ "} " ^ bt))
                  [ ("a_" ^ i, "a_{" ^ i ^ "}"); ("x_" ^ i, "x_{" ^ i ^ "}"); (i ^ "sr", i ^ "^{2}"); ("//1<T>" ^ i, "\\frac{1}{" ^ i ^ "}") ]))
          [ "i"; "j"; "k" ] ];
    fam "定積分" "dint のあと Tab で下端・上端・被積分関数・変数の順に。打てば置き換わります。"
      [ lit "dint" "\\int_{";
        List.concat_map
          (fun v ->
            flat [ ("0", "0"); ("a", "a"); ("-1", "-1") ] [ ("1", "1"); ("b", "b"); ("ooo", "\\infty") ] (fun (lk, lt) (hk, ht) ->
                List.map
                  (fun (ik, it) -> (lk ^ "<T>" ^ hk ^ "<T>" ^ ik ^ "<T>" ^ v, lt ^ "}^{" ^ ht ^ "} " ^ it ^ " \\, d" ^ v ^ " "))
                  [ (v, v); (v ^ "sr", v ^ "^{2}"); (v ^ "cb", v ^ "^{3}"); ("1", "1") ]))
          [ "x"; "t"; "u" ] ];
    fam "極限" "lim のあと Tab で行き先へ。式を打ち終えたら Tab で分数の外へ。"
      [ lit "lim"
          "\\lim_{ ";
        List.concat_map
          (fun v ->
            both [ ("", "\\infty"); ("0", "0"); ("1", "1"); ("a", "a") ] [ ("//1<T>" ^ v, "\\frac{1}{" ^ v ^ "}"); (v ^ "sr", v ^ "^{2}"); (v, v) ]
              (fun (tk, tt) (bk, bt) -> (v ^ "<T>" ^ tk ^ "<T>" ^ bk, v ^ " \\to " ^ tt ^ " } " ^ bt)))
          [ "n"; "x"; "k"; "h" ] ];
    fam "括弧の外へ" "( の中を打ち終えたら Tab で外へ。続けて指数など。"
      [ lit "(" "("; ps [ "a + b"; "a - b"; "x + 1"; "x - 1"; "x + y"; "n + 1"; "1 - x"; "2x + 1" ]; lit "<T>" ")"; sq23 ];
    fam "括弧の積" "(a + b)(a - b) の形。1つめの括弧は Tab で出てから次の ( を打ちます。"
      [ [ ("(a + b<T>(a - b", "(a + b)(a - b)"); ("(x + y<T>(x - y", "(x + y)(x - y)"); ("(p + q<T>(p - q", "(p + q)(p - q)");
          ("(x + 1<T>(x - 1", "(x + 1)(x - 1)"); ("(a + b<T>(c + d", "(a + b)(c + d)"); ("(x - a<T>(x - b", "(x - a)(x - b)") ] ];
    fam "区間" "( [ は閉じ括弧が自動で付きます。∞ は ooo。"
      [ flat [ ("(", ")"); ("[", "]") ]
          [ ("0", "0", "1", "1"); ("a", "a", "b", "b"); ("-1", "-1", "1", "1"); ("0", "0", "ooo", "\\infty"); ("x", "x", "y", "y"); ("-ooo", "-\\infty", "0", "0") ]
          (fun (o, c) (ka, ta, kb, tb) -> [ (o ^ ka ^ ", " ^ kb, o ^ ta ^ ", " ^ tb ^ c) ]) ];
    fam "三平方の形" "同じ形をくり返す式。sr・cb と空白だけで打てます。"
      [ List.concat_map
          (fun (a, b, c) ->
            List.map
              (fun (k, e) -> (a ^ k ^ " + " ^ b ^ k ^ " = " ^ c ^ k, a ^ e ^ " + " ^ b ^ e ^ " = " ^ c ^ e))
              [ ("sr", "^{2}"); ("cb", "^{3}") ])
          [ ("a", "b", "c"); ("x", "y", "z"); ("u", "v", "w"); ("m", "n", "k"); ("p", "q", "t") ] ];
    fam "展開の式" "括弧は Tab で抜けて sr。両辺を打ち分けます。"
      [ List.concat_map
          (fun (a, b) ->
            [ ("(" ^ a ^ " + " ^ b ^ "<T>sr = " ^ a ^ "sr + 2" ^ a ^ b ^ " + " ^ b ^ "sr",
               "(" ^ a ^ " + " ^ b ^ ")^{2} = " ^ a ^ "^{2} + 2" ^ a ^ b ^ " + " ^ b ^ "^{2}");
              ("(" ^ a ^ " - " ^ b ^ "<T>sr = " ^ a ^ "sr - 2" ^ a ^ b ^ " + " ^ b ^ "sr",
               "(" ^ a ^ " - " ^ b ^ ")^{2} = " ^ a ^ "^{2} - 2" ^ a ^ b ^ " + " ^ b ^ "^{2}");
              ("(" ^ a ^ " + " ^ b ^ "<T>(" ^ a ^ " - " ^ b ^ "<T> = " ^ a ^ "sr - " ^ b ^ "sr",
               "(" ^ a ^ " + " ^ b ^ ")(" ^ a ^ " - " ^ b ^ ") = " ^ a ^ "^{2} - " ^ b ^ "^{2}") ])
          [ ("a", "b"); ("x", "y"); ("p", "q"); ("u", "v") ] ];
    fam "分数の不等式" "括弧の中を Tab で出る回数が増える総合。分子から分母へも Tab。"
      [ both [ ("f", "g", "h"); ("u", "v", "w"); ("F", "G", "H"); ("p", "q", "r") ] [ (" <= ", " \\leq "); (" >= ", " \\geq "); (" = ", " = "); (" != ", " \\neq ") ]
          (fun (f, g, h) (rk, rt) ->
            (f ^ "(x<T>" ^ rk ^ "//" ^ g ^ "(x<T><T><T>" ^ h ^ "(x", f ^ "(x)" ^ rt ^ "\\frac{" ^ g ^ "(x)}{" ^ h ^ "(x)}")) ];
    fam "2つの項" "式の部品を2つ、記号でつなぎます。Tab で外へ出てから続けます。" [ mid; arith @ rel; last ];
    fam "3つの項" "部品を3つ。出口の Tab を忘れずに。" [ mid; arith; mid; arith; last ];
  ]

(* 練習の13レッスンも、1問だけの種類として混ぜる *)
let pool : family list = all @ List.map of_exercise Exercises.all
