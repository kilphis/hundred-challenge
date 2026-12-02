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


{-| 一致度のうち、答えの角・端点を押さえたかが占める割合(残りは線全体のなぞれ具合) -}
keyWeight : Float
keyWeight =
    0.5


{-| 角・端点を押さえた割合がこれ以上でないと正解にならない(1 = すべて) -}
keyPass : Float
keyPass =
    1


{-| 判定のために線を刻む間隔(グラフの単位) -}
sampleStep : Float
sampleStep =
    0.05



-- ---------- 一致度の段(20% 刻み)ごとの崩れ方 ----------
-- 段 0 = 0〜20%、段 1 = 20〜40%、…、段 4 = 80〜100%。正解(Spin)は段 4 のときだけ。


type alias Tier =
    { name : String -- 段の呼び名
    , bitLen : Float -- 棒の長さ(グラフの単位)。短いほど粉々
    , fall : Float -- 落ちる棒の割合。残りは元の位置でぐらつくだけ
    , speed : Float -- 飛び散る速さ・回る速さの倍率
    , gravity : Float -- 重力(グラフの単位 / 秒²)
    , wave : Float -- 左端から右端へ崩れが走る時間差(秒 / 単位)
    , fade : Float -- 落ち始めてから消えるまで(秒)
    , shake : Float -- 落ちる前・ぐらつきの震えの大きさ(グラフの単位)
    }


tiers : List Tier
tiers =
    [ { name = "粉々", bitLen = 0.05, fall = 1, speed = 2.5, gravity = 14, wave = 0.015, fade = 0.8, shake = 0.04 }
    , { name = "崩落", bitLen = 0.1, fall = 1, speed = 1, gravity = 9, wave = 0.05, fade = 1.2, shake = 0.02 }
    , { name = "半壊", bitLen = 0.1, fall = 0.5, speed = 0.8, gravity = 9, wave = 0.05, fade = 1.2, shake = 0.03 }
    , { name = "欠け", bitLen = 0.15, fall = 0.15, speed = 0.5, gravity = 7, wave = 0.04, fade = 1.0, shake = 0.04 }
    , { name = "ぐらつき", bitLen = 0.15, fall = 0, speed = 1, gravity = 9, wave = 0.05, fade = 1.2, shake = 0.05 }
    ]


{-| 一致度(0〜1)がどの段か。0.6 ちょうどは段 3 -}
tierOf : Float -> Int
tierOf coverage =
    clamp 0 4 (floor (coverage * 5 + 1.0e-9))


tier : Int -> Tier
tier i =
    List.drop i tiers
        |> List.head
        |> Maybe.withDefault { name = "", bitLen = 0.1, fall = 1, speed = 1, gravity = 9, wave = 0.05, fade = 1.2, shake = 0.02 }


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
