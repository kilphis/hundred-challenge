(* 練習(エクササイズ)。お手本の打鍵列を先に見せ、その通りに打って手に覚えさせる。
   keys の書き方は Engine.keys_of_notation(<T>=Tab)。text は keys を打った結果で、dune test が一致を確かめる。
   増減・並べ替えはこのファイルだけでよい。 *)

type t = {
  title : string;
  note : string; (* 何を覚える回か。1〜2文 *)
  text : string;
  keys : string;
}

let all : t list =
  [
    { title = "数式に入る"; note = "mk でインライン数式に入ります。閉じる $ は自動で付き、カーソルは中に入ります。";
      text = "$x$"; keys = "mkx" };
    { title = "二乗"; note = "sr は ^{2}、cb は ^{3} になります。波括弧は自動です。";
      text = "$x^{2}$"; keys = "mkxsr" };
    { title = "添字"; note = "_ を打つと _{ } が出て、カーソルは括弧の中。打ち終えたら先へ進めます。";
      text = "$a_{i}$"; keys = "mka_i" };
    { title = "ギリシャ文字"; note = "@ のあとに英字(@a = α, @b = β)。空白は普通に打ちます。";
      text = "$\\alpha + \\beta$"; keys = "mk@a + @b" };
    { title = "分数と Tab"; note = "// で分数。Tab で分子から分母へ移ります。";
      text = "$\\frac{a}{b}$"; keys = "mk//a<T>b" };
    { title = "ルート"; note = "sq は \\sqrt{ } を出します(中に空白が入ります)。";
      text = "$\\sqrt{ x }$"; keys = "mksqx" };
    { title = "括弧から Tab で出る"; note = "( で ( ) が出ます。Tab を押すと閉じ括弧の外へ出られます。";
      text = "$(a + b)^{2}$"; keys = "mk(a + b<T>sr" };
    { title = "文字の上の記号"; note = "文字のあとにトリガーを続けると、その文字を包みます(x + hat → \\hat{x}、v + vec → \\vec{v})。-> は \\to。";
      text = "$\\hat{x} \\to \\vec{v}$"; keys = "mkxhat -> vvec" };
    { title = "黒板太字と指数"; note = "RR は ℝ。rd は ^{ } を出して、中に指数を打ちます。";
      text = "$\\mathbb{R}^{n}$"; keys = "mkRRrdn" };
    { title = "入れ子"; note = "// の分母の中で、さらに sq を使います。穴の中で新しいスニペットを展開できます。";
      text = "$\\frac{1}{\\sqrt{ x }}$"; keys = "mk//1<T>sqx" };
    { title = "穴を巡る(総和)"; note = "sum のあとの Tab で \\sum_{i=1}^{N} が展開し、続く Tab で既定の i・1・N を通り過ぎます。";
      text = "$\\sum_{i=1}^{N} a_{i}$"; keys = "mksum<T><T><T><T>a_i" };
    { title = "極限"; note = "lim の穴(n, \\infty)を Tab で巡り、分数を打って、Tab で分数の外へ出ます。";
      text = "$\\lim_{ n \\to \\infty } \\frac{1}{n} = 0$"; keys = "mklim<T><T>//1<T>n<T> = 0" };
    { title = "総合"; note = "ここまでの組み合わせ。<= は \\leq。括弧の中・分数の中で Tab を使い分けます。";
      text = "$f(x) \\leq \\frac{g(x)}{h(x)}$"; keys = "mkf(x<T> <= //g(x<T><T><T>h(x" };
  ]
