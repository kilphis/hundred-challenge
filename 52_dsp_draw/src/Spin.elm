module Spin exposing (duration, view)

-- 正解のとき、手書きの線がめちゃくちゃに回る演出。
-- 全体が中心まわりに回りつつ、線ごとにも自分の中心まわりで逆向きや別の速さで回る。回転数は整数なので、最後は元の位置に戻る。

import Defs exposing (Pt)
import Plot exposing (Frame)
import Theme
import Svg exposing (Svg)



-- ---------- 数値(回り方の調整はここ) ----------


{-| 演出の長さ(秒) -}
duration : Float
duration =
    1.8


{-| 全体の回転数 -}
wholeTurns : Float
wholeTurns =
    4


{-| 線ごとの回転数の基本(これに 0〜3 回と向きがばらつく) -}
strokeTurns : Float
strokeTurns =
    2


{-| 回転の最中に大きくなる割合 -}
pulse : Float
pulse =
    0.3


view : Frame -> Float -> List (List Pt) -> List (Svg msg)
view f clock strokes =
    let
        u =
            clamp 0 1 (clock / duration)

        -- 0→1 をなめらかに。真ん中がいちばん速い
        e =
            u * u * (3 - 2 * u)

        all =
            List.concat strokes

        ( gx, gy ) =
            centroid all

        k =
            1 + pulse * sin (pi * u)
    in
    strokes
        |> List.indexedMap
            (\i s ->
                let
                    ( sx, sy ) =
                        centroid s

                    turns =
                        toFloat (round (strokeTurns + 3 * rnd i)) * sign i

                    pts =
                        s
                            |> List.map (rotate ( sx, sy ) (2 * pi * turns * e))
                            |> List.map (rotate ( gx, gy ) (2 * pi * wholeTurns * e))
                            |> List.map (scale ( gx, gy ) k)

                    hue =
                        modBy 360 (round (u * 900) + i * 47 + 180)
                in
                Plot.polyline f
                    (if u >= 1 then
                        Theme.chalk

                     else
                        Theme.spinHsl hue
                    )
                    (3.5 + 3 * sin (pi * u))
                    1
                    pts
            )


centroid : List Pt -> Pt
centroid pts =
    let
        n =
            toFloat (max 1 (List.length pts))
    in
    ( List.sum (List.map Tuple.first pts) / n, List.sum (List.map Tuple.second pts) / n )


rotate : Pt -> Float -> Pt -> Pt
rotate ( cx, cy ) a ( x, y ) =
    let
        dx =
            x - cx

        dy =
            y - cy
    in
    ( cx + dx * cos a - dy * sin a, cy + dx * sin a + dy * cos a )


scale : Pt -> Float -> Pt -> Pt
scale ( cx, cy ) k ( x, y ) =
    ( cx + (x - cx) * k, cy + (y - cy) * k )


sign : Int -> Float
sign i =
    if rnd (i + 100) < 0.5 then
        -1

    else
        1


{-| 番号から 0〜1 のばらつきを作る -}
rnd : Int -> Float
rnd i =
    let
        v =
            sin (toFloat i * 12.9898 + 78.233) * 43758.5453
    in
    v - toFloat (floor v)
