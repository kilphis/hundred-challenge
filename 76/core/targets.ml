(* お題(ゴルフの「ホール」)。式の文字列だけを書く。par は辞書から探索で求める(ここには書かない)。
   増減・調整はこのファイルだけでよい。 *)

type t = { title : string; text : string }

let all : t list =
  [
    { title = "二乗"; text = "$x^{2}$" };
    { title = "分数"; text = "$\\frac{a}{b}$" };
    { title = "ギリシャ文字"; text = "$\\alpha + \\beta$" };
    { title = "ルート"; text = "$\\sqrt{ x^{2} + y^{2} }$" };
    { title = "ベクトルと矢印"; text = "$\\hat{x} \\to \\vec{v}$" };
    { title = "実数の n 乗"; text = "$\\mathbb{R}^{n}$" };
    { title = "総和"; text = "$\\sum_{i=1}^{N} a_{i}$" };
    { title = "積分"; text = "$\\int_{0}^{1} x^{2} \\, dx$" };
    { title = "極限"; text = "$\\lim_{ n \\to \\infty } \\frac{1}{n} = 0$" };
    { title = "括弧つき分数"; text = "$f(x) \\leq \\frac{g(x)}{h(x)}$" };
  ]
