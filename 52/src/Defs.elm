module Defs exposing (..)

-- 調整で変わるもの(問題・数値)はこのファイルに集める。
-- 信号は「折れ線の部品(Piece)」の並び。縦に切り立つ辺は同じ t の点を2つ並べて書く。
-- y(t) = coef * base(a*t + b)  の項(Term)を足したものが問題の答え。
-- 項どうしの台(値が0でない範囲)は重ならない前提(重なると足し算にならない)。


type alias Pt =
    ( Float, Float )


type alias Piece =
    List Pt


type alias Term =
    { coef : Float, a : Float, b : Float, base : List Piece }


type alias Problem =
    { text : String, terms : List Term }



-- ---------- 数値 ----------


tolDefault : Float
tolDefault =
    0.25


tolMin : Float
tolMin =
    0.1


tolMax : Float
tolMax =
    0.6


{-| なぞれた割合・線が合っている割合が、どちらもこれ以上なら正解 -}
passRate : Float
passRate =
    0.9


{-| 判定のために線を刻む間隔(グラフの単位) -}
sampleStep : Float
sampleStep =
    0.05



-- ---------- 与えられる信号 ----------


x1 : List Piece
x1 =
    [ [ ( 0, 0 ), ( 2, 1 ), ( 2, 0 ) ] ]


x2 : List Piece
x2 =
    [ [ ( 3, 0 ), ( 3, 1 ), ( 4, 1 ), ( 4, 0 ) ] ]



-- ---------- 問題 ----------


term : Float -> Float -> Float -> List Piece -> Term
term coef a b base =
    { coef = coef, a = a, b = b, base = base }


problems : List Problem
problems =
    [ { text = "y(t) = x₁(−t + 1)", terms = [ term 1 -1 1 x1 ] }
    , { text = "y(t) = 2x₁(t) + x₂(t)", terms = [ term 2 1 0 x1, term 1 1 0 x2 ] }
    , { text = "y(t) = x₁(t / 2)", terms = [ term 1 0.5 0 x1 ] }
    , { text = "y(t) = x₁(t − 1)", terms = [ term 1 1 -1 x1 ] }
    , { text = "y(t) = x₁(t) − x₂(t)", terms = [ term 1 1 0 x1, term -1 1 0 x2 ] }
    , { text = "y(t) = 2x₁(2t)", terms = [ term 2 2 0 x1 ] }
    ]


{-| 問題の答えの折れ線 -}
targetOf : Problem -> List Piece
targetOf p =
    p.terms
        |> List.concatMap (\tm -> List.map (List.map (mapPt tm)) tm.base)


mapPt : Term -> Pt -> Pt
mapPt tm ( tp, v ) =
    ( (tp - tm.b) / tm.a, tm.coef * v )
