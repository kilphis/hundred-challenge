(* tools/extract_defaults.mjs が Latex Suite 1.14.7 の既定スニペットから生成した。手で編集しない。 *)
(* 取り込んだ 194 件。関数の replacement で落とした 5 件:
   - dm(tAw) Display Math
   - /(\\?)([A-Za-z]+)(\d)/(rmA) Auto letter subscript for variables and greek letters, add space after other macros
   - /\\[A-Za-z]{2,}/(mAU) Disable snippets while typing macros
   - /\\[A-Za-z]{2,}/(mA) Insert space after macros if not part of another macro
   - /iden(\d)/(mA) N x N identity matrix
*)

let variables = [
  ({xx|${GREEK}|xx}, {xx|(?:alpha|beta|gamma|Gamma|delta|Delta|epsilon|varepsilon|zeta|eta|theta|vartheta|Theta|iota|kappa|lambda|Lambda|mu|nu|xi|Xi|omicron|pi|Pi|rho|varrho|sigma|Sigma|tau|upsilon|Upsilon|phi|varphi|Phi|chi|psi|Psi|omega|Omega)|xx});
  ({xx|${SYMBOL}|xx}, {xx|(?:parallel|perp|partial|nabla|hbar|ell|infty|oplus|ominus|otimes|oslash|square|star|dagger|vee|wedge|subseteq|subset|supseteq|supset|emptyset|exists|nexists|forall|implies|impliedby|iff|setminus|neg|lor|land|bigcup|bigcap|cdot|times|simeq|approx)|xx});
  ({xx|${MORE_SYMBOLS}|xx}, {xx|(?:leq|geq|neq|gg|ll|equiv|sim|propto|rightarrow|leftarrow|Rightarrow|Leftarrow|leftrightarrow|to|top|mapsto|cap|cup|in|sum|prod|exp|ln|log|det|dots|vdots|ddots|pm|mp|int|iint|iiint|oint)|xx});
  ({xx|${ACCENT}|xx}, {xx|(?:dot|ddot|hat|bar|tilde|vec|underline|overline|mathbf|mathcal|mathrm|mathbb)|xx});
]

let snippets : Snippet.raw list = [
  { Snippet.trigger = {xx|mk|xx}; re_literal = false; replacement = {xx|${}$0{}$|xx}; options = {xx|tA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|mk|xx}; re_literal = false; replacement = {xx|\($0\)|xx}; options = {xx|TA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([^\\\w])beg|xx}; re_literal = true; replacement = {xx|[[0]]\begin{$0}
$1
\end{$0}|xx}; options = {xx|MA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([^\\\w])beg|xx}; re_literal = true; replacement = {xx|[[0]]\begin{$0} $1 \end{$0}|xx}; options = {xx|nA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@a|xx}; re_literal = false; replacement = {xx|\alpha|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@b|xx}; re_literal = false; replacement = {xx|\beta|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@g|xx}; re_literal = false; replacement = {xx|\gamma|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@G|xx}; re_literal = false; replacement = {xx|\Gamma|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@d|xx}; re_literal = false; replacement = {xx|\delta|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@D|xx}; re_literal = false; replacement = {xx|\Delta|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@e|xx}; re_literal = false; replacement = {xx|\epsilon|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|:e|xx}; re_literal = false; replacement = {xx|\varepsilon|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@z|xx}; re_literal = false; replacement = {xx|\zeta|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@t|xx}; re_literal = false; replacement = {xx|\theta|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@T|xx}; re_literal = false; replacement = {xx|\Theta|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|:t|xx}; re_literal = false; replacement = {xx|\vartheta|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@i|xx}; re_literal = false; replacement = {xx|\iota|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@k|xx}; re_literal = false; replacement = {xx|\kappa|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@l|xx}; re_literal = false; replacement = {xx|\lambda|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@L|xx}; re_literal = false; replacement = {xx|\Lambda|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@s|xx}; re_literal = false; replacement = {xx|\sigma|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@S|xx}; re_literal = false; replacement = {xx|\Sigma|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@u|xx}; re_literal = false; replacement = {xx|\upsilon|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@U|xx}; re_literal = false; replacement = {xx|\Upsilon|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@o|xx}; re_literal = false; replacement = {xx|\omega|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|@O|xx}; re_literal = false; replacement = {xx|\Omega|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|ome|xx}; re_literal = false; replacement = {xx|\omega|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|Ome|xx}; re_literal = false; replacement = {xx|\Omega|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\n\s*\"|xx}; re_literal = true; replacement = {xx|
\text{$0 } $1|xx}; options = {xx|mrA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|text|xx}; re_literal = false; replacement = {xx|\text{$0}$1|xx}; options = {xx|mA|xx}; priority = -1; desc = {xx||xx} };
  { Snippet.trigger = {xx|"|xx}; re_literal = false; replacement = {xx|\text{$0}$1|xx}; options = {xx|mA|xx}; priority = -1; desc = {xx||xx} };
  { Snippet.trigger = {xx|sr|xx}; re_literal = false; replacement = {xx|^{2}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|cb|xx}; re_literal = false; replacement = {xx|^{3}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|rd|xx}; re_literal = false; replacement = {xx|^{$0}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx|Raise to (D)the power of|xx} };
  { Snippet.trigger = {xx|_|xx}; re_literal = false; replacement = {xx|_{$0}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|sts|xx}; re_literal = false; replacement = {xx|_\text{$0}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|sq|xx}; re_literal = false; replacement = {xx|\sqrt{ $0 }$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|(\d)rt|xx}; re_literal = true; replacement = {xx|\sqrt[[[0]]]{ $0 }$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx|Nth RooT|xx} };
  { Snippet.trigger = {xx|//|xx}; re_literal = false; replacement = {xx|\frac{$0}{$1}$2|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\bee|xx}; re_literal = true; replacement = {xx|e^{ $0 }$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|invs|xx}; re_literal = false; replacement = {xx|^{-1}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([^\\])(exp|log|ln)|xx}; re_literal = true; replacement = {xx|[[0]]\[[1]]|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|conj|xx}; re_literal = false; replacement = {xx|^{*}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|Re|xx}; re_literal = false; replacement = {xx|\mathrm{Re}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|Im|xx}; re_literal = false; replacement = {xx|\mathrm{Im}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|bf|xx}; re_literal = false; replacement = {xx|\mathbf{$0}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|rm|xx}; re_literal = false; replacement = {xx|\mathrm{$0}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([^\\])(det)|xx}; re_literal = true; replacement = {xx|[[0]]\[[1]]|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|trace|xx}; re_literal = false; replacement = {xx|\mathrm{Tr}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([a-zA-Z])hat|xx}; re_literal = false; replacement = {xx|\hat{[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([a-zA-Z])bar|xx}; re_literal = false; replacement = {xx|\bar{[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([a-zA-Z])dot|xx}; re_literal = false; replacement = {xx|\dot{[[0]]}|xx}; options = {xx|rmA|xx}; priority = -1; desc = {xx||xx} };
  { Snippet.trigger = {xx|([a-zA-Z])ddot|xx}; re_literal = false; replacement = {xx|\ddot{[[0]]}|xx}; options = {xx|rmA|xx}; priority = 1; desc = {xx||xx} };
  { Snippet.trigger = {xx|([a-zA-Z])tilde|xx}; re_literal = false; replacement = {xx|\tilde{[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([a-zA-Z])und|xx}; re_literal = false; replacement = {xx|\underline{[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([a-zA-Z])vec|xx}; re_literal = false; replacement = {xx|\vec{[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([a-zA-Z]),\.|xx}; re_literal = false; replacement = {xx|\mathbf{[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([a-zA-Z])\.,|xx}; re_literal = false; replacement = {xx|\mathbf{[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${GREEK}),\.|xx}; re_literal = false; replacement = {xx|\boldsymbol{\[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${GREEK})\.,|xx}; re_literal = false; replacement = {xx|\boldsymbol{\[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|hat|xx}; re_literal = false; replacement = {xx|\hat{$0}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|bar|xx}; re_literal = false; replacement = {xx|\bar{$0}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|dot|xx}; re_literal = false; replacement = {xx|\dot{$0}$1|xx}; options = {xx|mA|xx}; priority = -1; desc = {xx||xx} };
  { Snippet.trigger = {xx|ddot|xx}; re_literal = false; replacement = {xx|\ddot{$0}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|cdot|xx}; re_literal = false; replacement = {xx|\cdot|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|tilde|xx}; re_literal = false; replacement = {xx|\tilde{$0}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|und|xx}; re_literal = false; replacement = {xx|\underline{$0}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|vec|xx}; re_literal = false; replacement = {xx|\vec{$0}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|pmod|xx}; re_literal = false; replacement = {xx|\pmod{${0:n}}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx|Parenthesized modulo (\pmod{n})|xx} };
  { Snippet.trigger = {xx|(\\${GREEK}|[A-Za-z])_{(\d+)}(\d)|xx}; re_literal = false; replacement = {xx|[[0]]_{[[1]][[2]]}|xx}; options = {xx|rmA|xx}; priority = -1; desc = {xx|Combine subscripts for variables and greek letters|xx} };
  { Snippet.trigger = {xx|\\(${ACCENT})\{(\\${GREEK}|[A-Za-z])\}(?:_\{(\d+)\})?(\d)|xx}; re_literal = false; replacement = {xx|\[[0]]{[[1]]}_{[[2]][[3]]}|xx}; options = {xx|rmA|xx}; priority = -1; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${ACCENT})\{\\(${ACCENT})\{(\\${GREEK}|[A-Za-z])\}\}(?:_\{(\d+)\})?(\d)|xx}; re_literal = false; replacement = {xx|\[[0]]{\[[1]]{[[2]]}}_{[[3]][[4]]}|xx}; options = {xx|rmA|xx}; priority = -1; desc = {xx||xx} };
  { Snippet.trigger = {xx|xnn|xx}; re_literal = false; replacement = {xx|x_{n}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\xii|xx}; re_literal = false; replacement = {xx|x_{i}|xx}; options = {xx|mA|xx}; priority = 1; desc = {xx||xx} };
  { Snippet.trigger = {xx|xjj|xx}; re_literal = false; replacement = {xx|x_{j}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|xp1|xx}; re_literal = false; replacement = {xx|x_{n+1}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|ynn|xx}; re_literal = false; replacement = {xx|y_{n}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|yii|xx}; re_literal = false; replacement = {xx|y_{i}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|yjj|xx}; re_literal = false; replacement = {xx|y_{j}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|ooo|xx}; re_literal = false; replacement = {xx|\infty|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|sum|xx}; re_literal = false; replacement = {xx|\sum|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|prod|xx}; re_literal = false; replacement = {xx|\prod|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\sum|xx}; re_literal = false; replacement = {xx|\sum_{${0:i}=${1:1}}^{${2:N}} $3|xx}; options = {xx|m|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\prod|xx}; re_literal = false; replacement = {xx|\prod_{${0:i}=${1:1}}^{${2:N}} $3|xx}; options = {xx|m|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|lim|xx}; re_literal = false; replacement = {xx|\lim_{ ${0:n} \to ${1:\infty} } $2|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|+-|xx}; re_literal = false; replacement = {xx|\pm|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|-+|xx}; re_literal = false; replacement = {xx|\mp|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|...|xx}; re_literal = false; replacement = {xx|\dots|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|nabl|xx}; re_literal = false; replacement = {xx|\nabla|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|xx|xx}; re_literal = false; replacement = {xx|\times|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|**|xx}; re_literal = false; replacement = {xx|\cdot|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|para|xx}; re_literal = false; replacement = {xx|\parallel|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|deg|xx}; re_literal = false; replacement = {xx|\degree|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|===|xx}; re_literal = false; replacement = {xx|\equiv|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|!=|xx}; re_literal = false; replacement = {xx|\neq|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|>=|xx}; re_literal = false; replacement = {xx|\geq|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|<=|xx}; re_literal = false; replacement = {xx|\leq|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|>>|xx}; re_literal = false; replacement = {xx|\gg|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|<<|xx}; re_literal = false; replacement = {xx|\ll|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|simm|xx}; re_literal = false; replacement = {xx|\sim|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|sim=|xx}; re_literal = false; replacement = {xx|\simeq|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|prop|xx}; re_literal = false; replacement = {xx|\propto|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|<->|xx}; re_literal = false; replacement = {xx|\leftrightarrow |xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|->|xx}; re_literal = false; replacement = {xx|\to|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|!>|xx}; re_literal = false; replacement = {xx|\mapsto|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|=>|xx}; re_literal = false; replacement = {xx|\implies|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|=<|xx}; re_literal = false; replacement = {xx|\impliedby|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|and|xx}; re_literal = false; replacement = {xx|\cap|xx}; options = {xx|wmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|orr|xx}; re_literal = false; replacement = {xx|\cup|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|inn|xx}; re_literal = false; replacement = {xx|\in|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|notin|xx}; re_literal = false; replacement = {xx|\not\in|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\\|xx}; re_literal = false; replacement = {xx|\setminus|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|sub=|xx}; re_literal = false; replacement = {xx|\subseteq|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|sup=|xx}; re_literal = false; replacement = {xx|\supseteq|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|eset|xx}; re_literal = false; replacement = {xx|\emptyset|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|set|xx}; re_literal = false; replacement = {xx|\{ $0 \}$1|xx}; options = {xx|wmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|(n?)e\\xi sts|xx}; re_literal = true; replacement = {xx|\[[0]]exists|xx}; options = {xx|mA|xx}; priority = 1; desc = {xx||xx} };
  { Snippet.trigger = {xx|LL|xx}; re_literal = false; replacement = {xx|\mathcal{L}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|HH|xx}; re_literal = false; replacement = {xx|\mathcal{H}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|CC|xx}; re_literal = false; replacement = {xx|\mathbb{C}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|RR|xx}; re_literal = false; replacement = {xx|\mathbb{R}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|ZZ|xx}; re_literal = false; replacement = {xx|\mathbb{Z}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|NN|xx}; re_literal = false; replacement = {xx|\mathbb{N}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|QQ|xx}; re_literal = false; replacement = {xx|\mathbb{Q}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([^\\])(${GREEK})|xx}; re_literal = false; replacement = {xx|[[0]]\[[1]]|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx|Add backslash before Greek letters|xx} };
  { Snippet.trigger = {xx|([^\\])(${SYMBOL})|xx}; re_literal = false; replacement = {xx|[[0]]\[[1]]|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx|Add backslash before symbols|xx} };
  { Snippet.trigger = {xx|\\(${GREEK}|${SYMBOL}) sr|xx}; re_literal = false; replacement = {xx|\[[0]]^{2}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${GREEK}|${SYMBOL}) cb|xx}; re_literal = false; replacement = {xx|\[[0]]^{3}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${GREEK}|${SYMBOL}) rd|xx}; re_literal = false; replacement = {xx|\[[0]]^{$0}$1|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${GREEK}) hat|xx}; re_literal = false; replacement = {xx|\hat{\[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${GREEK}) dot|xx}; re_literal = false; replacement = {xx|\dot{\[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${GREEK}) bar|xx}; re_literal = false; replacement = {xx|\bar{\[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${GREEK}) vec|xx}; re_literal = false; replacement = {xx|\vec{\[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${GREEK}) tilde|xx}; re_literal = false; replacement = {xx|\tilde{\[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|\\(${GREEK}) und|xx}; re_literal = false; replacement = {xx|\underline{\[[0]]}|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|par|xx}; re_literal = false; replacement = {xx|\frac{ \partial ${0:y} }{ \partial ${1:x} } $2|xx}; options = {xx|m|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|par([0-9])|xx}; re_literal = true; replacement = {xx|\frac{ \partial^{[[0]]} ${0:y} }{ \partial ${1:x}^{[[0]]} } $2|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|parn|xx}; re_literal = true; replacement = {xx|\frac{ \partial^{${0:n}} ${1:y} }{ \partial ${2:x}^{${0:n}} } $2|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|pa([A-Za-z])([A-Za-z])|xx}; re_literal = true; replacement = {xx|\frac{ \partial [[0]] }{ \partial [[1]] } |xx}; options = {xx|rm|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|ddt|xx}; re_literal = false; replacement = {xx|\frac{d}{dt} |xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([^\\])int|xx}; re_literal = true; replacement = {xx|[[0]]\int|xx}; options = {xx|mA|xx}; priority = -1; desc = {xx||xx} };
  { Snippet.trigger = {xx|\int|xx}; re_literal = false; replacement = {xx|\int $0 \, d${1:x} $2|xx}; options = {xx|m|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|dint|xx}; re_literal = false; replacement = {xx|\int_{${0:0}}^{${1:1}} $2 \, d${3:x} $4|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx|Definite integral|xx} };
  { Snippet.trigger = {xx|oint|xx}; re_literal = false; replacement = {xx|\oint|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|iint|xx}; re_literal = false; replacement = {xx|\iint|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|iiint|xx}; re_literal = false; replacement = {xx|\iiint|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|oinf|xx}; re_literal = false; replacement = {xx|\int_{0}^{\infty} $0 \, d${1:x} $2|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|infi|xx}; re_literal = false; replacement = {xx|\int_{-\infty}^{\infty} $0 \, d${1:x} $2|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([^\\])(arcsin|sin|arccos|cos|arctan|tan|csc|sec|cot)|xx}; re_literal = true; replacement = {xx|[[0]]\[[1]]|xx}; options = {xx|rmA|xx}; priority = 0; desc = {xx|Add backslash before trig funcs|xx} };
  { Snippet.trigger = {xx|(arccsc|arcsec|arccot)|xx}; re_literal = true; replacement = {xx|\operatorname{[[0]]}$0|xx}; options = {xx|mA|xx}; priority = 1; desc = {xx|Inverse trig functions, Are not built-in MathJax functions|xx} };
  { Snippet.trigger = {xx|U|xx}; re_literal = false; replacement = {xx|\underbrace{ ${VISUAL} }_{ $0 }|xx}; options = {xx|mv|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|O|xx}; re_literal = false; replacement = {xx|\overbrace{ ${VISUAL} }^{ $0 }|xx}; options = {xx|mv|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|B|xx}; re_literal = false; replacement = {xx|\underset{ $0 }{ ${VISUAL} }|xx}; options = {xx|mv|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|C|xx}; re_literal = false; replacement = {xx|\cancel{ ${VISUAL} }|xx}; options = {xx|mv|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|K|xx}; re_literal = false; replacement = {xx|\cancelto{ $0 }{ ${VISUAL} }|xx}; options = {xx|mv|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|S|xx}; re_literal = false; replacement = {xx|\sqrt{ ${VISUAL} }|xx}; options = {xx|mv|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|kbt|xx}; re_literal = false; replacement = {xx|k_{B}T|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|msun|xx}; re_literal = false; replacement = {xx|M_{\odot}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|dag|xx}; re_literal = false; replacement = {xx|^{\dagger}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|o+|xx}; re_literal = false; replacement = {xx|\oplus |xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|ox|xx}; re_literal = false; replacement = {xx|\otimes |xx}; options = {xx|wmA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|bra|xx}; re_literal = false; replacement = {xx|\bra{$0} $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|ket|xx}; re_literal = false; replacement = {xx|\ket{$0} $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|brk|xx}; re_literal = false; replacement = {xx|\braket{ $0 | $1 } $2|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|outer|xx}; re_literal = false; replacement = {xx|\ket{${0:\psi}} \bra{${0:\psi}} $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|pu|xx}; re_literal = false; replacement = {xx|\pu{ $0 }|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|cee|xx}; re_literal = false; replacement = {xx|\ce{ $0 }|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|he4|xx}; re_literal = false; replacement = {xx|{}^{4}_{2}He |xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|he3|xx}; re_literal = false; replacement = {xx|{}^{3}_{2}He |xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|iso|xx}; re_literal = false; replacement = {xx|{}^{${0:4}}_{${1:2}}${2:He}|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|([pbBvV]mat)|xx}; re_literal = true; replacement = {xx|\begin{[[0]]rix}
$0
\end{[[0]]rix}|xx}; options = {xx|rMA|xx}; priority = 0; desc = {xx|Matrix environments with new lines|xx} };
  { Snippet.trigger = {xx|(matrix|cases|array)|xx}; re_literal = true; replacement = {xx|\begin{[[0]]}
$0
\end{[[0]]}|xx}; options = {xx|rMA|xx}; priority = 0; desc = {xx|Miscellaneous environments with new lines|xx} };
  { Snippet.trigger = {xx|([pbBvV]mat)|xx}; re_literal = true; replacement = {xx|\begin{[[0]]rix}$0\end{[[0]]rix}|xx}; options = {xx|rnA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|(matrix|cases|align|array)|xx}; re_literal = true; replacement = {xx|\begin{[[0]]}$0\end{[[0]]}|xx}; options = {xx|rnA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|align|xx}; re_literal = false; replacement = {xx|\begin{aligned}
$0
\end{aligned}|xx}; options = {xx|rMA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|align|xx}; re_literal = false; replacement = {xx|\begin{aligned}$0\end{aligned}|xx}; options = {xx|nA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|avg|xx}; re_literal = false; replacement = {xx|\langle $0 \rangle $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|norm|xx}; re_literal = false; replacement = {xx|\lvert $0 \rvert $1|xx}; options = {xx|mA|xx}; priority = 1; desc = {xx||xx} };
  { Snippet.trigger = {xx|Norm|xx}; re_literal = false; replacement = {xx|\lVert $0 \rVert $1|xx}; options = {xx|mA|xx}; priority = 1; desc = {xx||xx} };
  { Snippet.trigger = {xx|ceil|xx}; re_literal = false; replacement = {xx|\lceil $0 \rceil $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|floor|xx}; re_literal = false; replacement = {xx|\lfloor $0 \rfloor $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|mod|xx}; re_literal = false; replacement = {xx||$0|$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|(|xx}; re_literal = false; replacement = {xx|(${VISUAL})|xx}; options = {xx|mv|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|[|xx}; re_literal = false; replacement = {xx|[${VISUAL}]|xx}; options = {xx|mv|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|{|xx}; re_literal = false; replacement = {xx|{${VISUAL}}|xx}; options = {xx|mv|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|(|xx}; re_literal = false; replacement = {xx|($0)$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|{|xx}; re_literal = false; replacement = {xx|{$0}$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|[|xx}; re_literal = false; replacement = {xx|[$0]$1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|lr(|xx}; re_literal = false; replacement = {xx|\left( $0 \right) $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|lr{|xx}; re_literal = false; replacement = {xx|\left\{ $0 \right\} $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|lr[|xx}; re_literal = false; replacement = {xx|\left[ $0 \right] $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|lr||xx}; re_literal = false; replacement = {xx|\left| $0 \right| $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|lra|xx}; re_literal = false; replacement = {xx|\left< $0 \right> $1|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx||xx} };
  { Snippet.trigger = {xx|tayl|xx}; re_literal = false; replacement = {xx|${0:f}(${1:x} + ${2:h}) = ${0:f}(${1:x}) + ${0:f}'(${1:x})${2:h} + ${0:f}''(${1:x}) \frac{${2:h}^{2}}{2!} + \dots$3|xx}; options = {xx|mA|xx}; priority = 0; desc = {xx|Taylor expansion|xx} };
]
