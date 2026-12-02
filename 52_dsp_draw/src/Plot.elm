module Plot exposing (Frame, dot, fromPx, mainFrame, plot, polyline, refFrame)

-- グラフ用紙(軸・目盛り・線)を SVG で描く部品。

import Defs exposing (Pt)
import Theme
import Html exposing (Html)
import Svg exposing (Svg)
import Svg.Attributes as SA


type alias Frame =
    { tMin : Float, tMax : Float, yMin : Float, yMax : Float, scale : Float }


mainFrame : Frame
mainFrame =
    { tMin = -3, tMax = 6, yMin = -2, yMax = 3, scale = 80 }


refFrame : Frame
refFrame =
    { tMin = -1, tMax = 5, yMin = -0.7, yMax = 1.5, scale = 50 }


toPx : Frame -> Pt -> Pt
toPx f ( t, y ) =
    ( (t - f.tMin) * f.scale, (f.yMax - y) * f.scale )


fromPx : Frame -> Pt -> Pt
fromPx f ( x, y ) =
    ( f.tMin + x / f.scale, f.yMax - y / f.scale )


{-| 用紙(格子・軸・目盛り)の上に children を重ねた svg。attrs は svg 自身に付く -}
plot : Frame -> List (Svg.Attribute msg) -> List (Svg msg) -> Html msg
plot f attrs children =
    let
        w =
            (f.tMax - f.tMin) * f.scale

        h =
            (f.yMax - f.yMin) * f.scale
    in
    Svg.svg
        ([ SA.width (String.fromFloat w)
         , SA.height (String.fromFloat h)
         , SA.viewBox ("0 0 " ++ String.fromFloat w ++ " " ++ String.fromFloat h)
         ]
            ++ attrs
        )
        [ Svg.rect [ SA.width "100%", SA.height "100%", SA.fill Theme.paper ] []
        , Svg.g [ SA.pointerEvents "none" ] (grid f ++ axes f ++ children)
        ]


grid : Frame -> List (Svg msg)
grid f =
    let
        ts =
            List.range (ceiling f.tMin) (floor f.tMax) |> List.map toFloat

        ys =
            List.range (ceiling f.yMin) (floor f.yMax) |> List.map toFloat

        vline t =
            seg Theme.grid 1 (toPx f ( t, f.yMin )) (toPx f ( t, f.yMax ))

        hline y =
            seg Theme.grid 1 (toPx f ( f.tMin, y )) (toPx f ( f.tMax, y ))
    in
    List.map vline ts ++ List.map hline ys


axes : Frame -> List (Svg msg)
axes f =
    let
        ts =
            List.range (ceiling f.tMin) (floor f.tMax) |> List.map toFloat

        ys =
            List.range (ceiling f.yMin) (floor f.yMax) |> List.map toFloat

        ( ox, oy ) =
            toPx f ( 0, 0 )

        fs =
            if f.scale >= 70 then
                "14"

            else
                "11"

        tick t =
            if t == 0 then
                label (ox - 12) (oy + 15) fs "0"

            else
                label (Tuple.first (toPx f ( t, 0 )) - 4) (oy + 15) fs (String.fromFloat t)

        ytick y =
            if y == 0 then
                Svg.g [] []

            else
                label (ox - 16) (Tuple.second (toPx f ( 0, y )) + 4) fs (String.fromFloat y)
    in
    [ seg Theme.axis 1.5 (toPx f ( f.tMin, 0 )) (toPx f ( f.tMax, 0 ))
    , seg Theme.axis 1.5 (toPx f ( 0, f.yMin )) (toPx f ( 0, f.yMax ))
    , label (Tuple.first (toPx f ( f.tMax, 0 )) - 12) (oy - 6) fs "t"
    ]
        ++ List.map tick ts
        ++ List.map ytick ys


seg : String -> Float -> Pt -> Pt -> Svg msg
seg color w ( x1, y1 ) ( x2, y2 ) =
    Svg.line
        [ SA.x1 (String.fromFloat x1)
        , SA.y1 (String.fromFloat y1)
        , SA.x2 (String.fromFloat x2)
        , SA.y2 (String.fromFloat y2)
        , SA.stroke color
        , SA.strokeWidth (String.fromFloat w)
        ]
        []


label : Float -> Float -> String -> String -> Svg msg
label x y size s =
    Svg.text_
        [ SA.x (String.fromFloat x), SA.y (String.fromFloat y), SA.fontSize size, SA.fill Theme.axis ]
        [ Svg.text s ]


{-| 点を描く -}
dot : Frame -> String -> Float -> Pt -> Svg msg
dot f color r p =
    let
        ( x, y ) =
            toPx f p
    in
    Svg.circle
        [ SA.cx (String.fromFloat x)
        , SA.cy (String.fromFloat y)
        , SA.r (String.fromFloat r)
        , SA.fill color
        , SA.stroke Theme.paper
        , SA.strokeWidth "2"
        ]
        []


{-| 折れ線を描く -}
polyline : Frame -> String -> Float -> Float -> List Pt -> Svg msg
polyline f color width opacity pts =
    Svg.polyline
        [ SA.points
            (pts
                |> List.map
                    (\p ->
                        let
                            ( x, y ) =
                                toPx f p
                        in
                        String.fromFloat x ++ "," ++ String.fromFloat y
                    )
                |> String.join " "
            )
        , SA.fill "none"
        , SA.stroke color
        , SA.strokeWidth (String.fromFloat width)
        , SA.strokeOpacity (String.fromFloat opacity)
        , SA.strokeLinecap "round"
        , SA.strokeLinejoin "round"
        ]
        []
