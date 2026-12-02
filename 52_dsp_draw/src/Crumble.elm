module Crumble exposing (Bit, duration, make, view)

-- 不正解のとき、手書きの線が細かく折れて崩れ落ちる演出。
-- 線を短い棒(Bit)に刻み、左から順に、重力・回転・薄れで落とす。乱数は使わず、番号から決まる値でばらつかせる。

import Defs exposing (Pt)
import Plot exposing (Frame)
import Theme
import Svg exposing (Svg)


type alias Bit =
    { cx : Float
    , cy : Float
    , ang : Float
    , len : Float
    , vx : Float
    , vy : Float
    , spin : Float
    , delay : Float
    , falls : Bool -- 落ちる棒か。false なら元の位置でぐらつくだけ
    , grav : Float
    , fade : Float
    , shake : Float
    }



-- ---------- 数値 ----------
-- 段ごとの崩れ方(棒の長さ・落ちる割合・速さなど)は Defs.tiers にある。ここは全段に共通のもの。


{-| 演出全体の長さ(秒) -}
duration : Float
duration =
    2.0


{-| 一致度の段 tierIdx に応じて、線を棒に刻んで落ち方を決める -}
make : Frame -> Int -> List (List Pt) -> List Bit
make f tierIdx strokes =
    let
        t =
            Defs.tier tierIdx
    in
    strokes
        |> List.concatMap (\s -> List.map2 Tuple.pair s (List.drop 1 s))
        |> List.concatMap (cut t.bitLen)
        |> List.indexedMap (bit f t)


{-| 1区間を len ごとの棒に割る -}
cut : Float -> ( Pt, Pt ) -> List ( Pt, Pt )
cut len ( ( ax, ay ), ( bx, by ) ) =
    let
        n =
            max 1 (round (sqrt ((bx - ax) ^ 2 + (by - ay) ^ 2) / len))

        at i =
            ( ax + (bx - ax) * toFloat i / toFloat n, ay + (by - ay) * toFloat i / toFloat n )
    in
    List.range 0 (n - 1) |> List.map (\i -> ( at i, at (i + 1) ))


bit : Frame -> Defs.Tier -> Int -> ( Pt, Pt ) -> Bit
bit f t i ( ( ax, ay ), ( bx, by ) ) =
    let
        cx =
            (ax + bx) / 2
    in
    { cx = cx
    , cy = (ay + by) / 2
    , ang = atan2 (by - ay) (bx - ax)
    , len = sqrt ((bx - ax) ^ 2 + (by - ay) ^ 2)
    , vx = (rnd i 1 - 0.5) * 1.4 * t.speed
    , vy = rnd i 2 * 1.2 * t.speed
    , spin = (rnd i 3 - 0.5) * 12 * t.speed
    , delay = (cx - f.tMin) * t.wave + rnd i 4 * 0.2
    , falls = rnd i 5 < t.fall
    , grav = t.gravity
    , fade = t.fade
    , shake = t.shake
    }


{-| 番号と種類から 0〜1 のばらつきを作る -}
rnd : Int -> Float -> Float
rnd i k =
    let
        v =
            sin (toFloat i * 12.9898 + k * 78.233) * 43758.5453
    in
    v - toFloat (floor v)


view : Frame -> Float -> List Bit -> List (Svg msg)
view f clock bits =
    List.map (viewBit f clock) bits


viewBit : Frame -> Float -> Bit -> Svg msg
viewBit f clock b =
    let
        age =
            clock - b.delay

        -- 落ちない棒は震えが時間とともに収まり、最後は元の位置に戻る
        calm =
            max 0 (1 - clock / duration)

        pose =
            if not b.falls then
                { x = b.cx + b.shake * sin (clock * 55 + b.spin * 9) * calm
                , y = b.cy + b.shake * cos (clock * 65 + b.spin * 5) * calm
                , ang = b.ang + 15 * b.shake * sin (clock * 40 + b.spin) * calm
                , opacity = 1
                }

            else if age < 0 then
                -- まだ形を保っている。落ちる直前ほど細かく震える
                { x = b.cx + b.shake * sin (clock * 60 + b.spin * 9) * (1 + clock)
                , y = b.cy + b.shake * cos (clock * 70 + b.spin * 5) * (1 + clock)
                , ang = b.ang
                , opacity = 1
                }

            else
                { x = b.cx + b.vx * age
                , y = b.cy + b.vy * age - 0.5 * b.grav * age * age
                , ang = b.ang + b.spin * age
                , opacity = max 0 (1 - age / b.fade)
                }

        h =
            b.len / 2
    in
    Plot.polyline f
        Theme.chalk
        3.5
        pose.opacity
        [ ( pose.x - h * cos pose.ang, pose.y - h * sin pose.ang ), ( pose.x + h * cos pose.ang, pose.y + h * sin pose.ang ) ]
