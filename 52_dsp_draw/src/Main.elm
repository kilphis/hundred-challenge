module Main exposing (main)

import Browser
import Browser.Events
import Crumble
import Defs exposing (Pt, Problem, problems, targetOf, tolDefault, tolMax, tolMin, x1, x2)
import Html exposing (Html, div, input, span, text)
import Html.Attributes as A
import Html.Events as E
import Html.Keyed as Keyed
import Json.Decode as D
import Judge exposing (Verdict)
import Plot exposing (mainFrame, refFrame)
import Spin
import Theme
import Svg
import Svg.Attributes as SA


type alias Model =
    { index : Int
    , strokes : List (List Pt) -- 引き終わった線(新しい順)
    , current : Maybe (List Pt) -- いま引いている線(新しい点が先頭)
    , verdict : Maybe Verdict
    , tol : Float
    , solved : Int
    , tried : Int
    , bits : List Crumble.Bit -- 崩れ落ちる線の破片
    , spin : Bool -- 正解の回転演出中か
    , clock : Float -- 判定からの経過秒
    }


type Msg
    = Down Pt
    | Move Pt
    | Up
    | Submit
    | Next
    | Clear
    | SetTol String
    | Key String
    | Tick Float


main : Program () Model Msg
main =
    Browser.element
        { init = \_ -> ( init, Cmd.none )
        , update = \msg m -> ( update msg m, Cmd.none )
        , view = view
        , subscriptions = subscriptions
        }


subscriptions : Model -> Sub Msg
subscriptions m =
    Sub.batch
        [ Browser.Events.onKeyDown (D.map Key (D.field "key" D.string))
        , if (List.isEmpty m.bits && not m.spin) || m.clock >= Crumble.duration then
            Sub.none

          else
            Browser.Events.onAnimationFrameDelta (\ms -> Tick (min 0.05 (ms / 1000)))
        ]


init : Model
init =
    { index = 0, strokes = [], current = Nothing, verdict = Nothing, tol = tolDefault, solved = 0, tried = 0, bits = [], spin = False, clock = 0 }


problem : Model -> Problem
problem m =
    List.drop (modBy (List.length problems) m.index) problems
        |> List.head
        |> Maybe.withDefault { text = "", terms = [] }


allStrokes : Model -> List (List Pt)
allStrokes m =
    case m.current of
        Just ps ->
            List.reverse ps :: m.strokes

        Nothing ->
            m.strokes


update : Msg -> Model -> Model
update msg m =
    case msg of
        Down p ->
            if m.verdict == Nothing then
                { m | current = Just [ p ] }

            else
                m

        Move p ->
            case m.current of
                Just ps ->
                    { m | current = Just (p :: ps) }

                Nothing ->
                    m

        Up ->
            { m | strokes = allStrokes m, current = Nothing }

        Submit ->
            let
                strokes =
                    allStrokes m
            in
            if m.verdict /= Nothing || List.isEmpty strokes then
                m

            else
                let
                    v =
                        Judge.judge m.tol (targetOf (problem m)) strokes
                in
                { m
                    | strokes = strokes
                    , current = Nothing
                    , verdict = Just v
                    , bits =
                        if v.ok then
                            []

                        else
                            Crumble.make mainFrame (Defs.tierOf v.coverage) strokes
                    , spin = v.ok
                    , clock = 0
                    , tried = m.tried + 1
                    , solved =
                        if v.ok then
                            m.solved + 1

                        else
                            m.solved
                }

        Next ->
            { m | index = m.index + 1, strokes = [], current = Nothing, verdict = Nothing, bits = [], spin = False }

        Clear ->
            { m | strokes = [], current = Nothing, verdict = Nothing, bits = [], spin = False }

        SetTol s ->
            { m | tol = String.toFloat s |> Maybe.withDefault m.tol }

        Key "Enter" ->
            update
                (if m.verdict == Nothing then
                    Submit

                 else
                    Next
                )
                m

        Key _ ->
            m

        Tick dt ->
            { m | clock = m.clock + dt }



-- ---------- 見た目 ----------


posDecoder : (Pt -> Msg) -> D.Decoder Msg
posDecoder toMsg =
    D.map2 (\x y -> toMsg (Plot.fromPx mainFrame ( x, y ))) (D.field "offsetX" D.float) (D.field "offsetY" D.float)


view : Model -> Html Msg
view m =
    let
        p =
            problem m

        target =
            targetOf p

        drawn =
            if m.spin then
                Spin.view mainFrame m.clock (allStrokes m)

            else if List.isEmpty m.bits then
                List.map (Plot.polyline mainFrame Theme.chalk 3.5 1) (allStrokes m)

            else
                Crumble.view mainFrame m.clock m.bits

        answer =
            case m.verdict of
                Just v ->
                    List.map (Plot.polyline mainFrame Theme.yellow 9 0.3) target
                        ++ List.map
                            (\( k, hit ) ->
                                Plot.dot mainFrame
                                    (if hit then
                                        Theme.ok

                                     else
                                        Theme.ng
                                    )
                                    7
                                    k
                            )
                            v.keys

                Nothing ->
                    []
    in
    div [ A.class "wrap" ]
        [ Html.node "style" [] [ text css ]
        , chalkFilter
        , div [ A.class "refs" ]
            [ ref "x₁(t)" x1, ref "x₂(t)" x2 ]
        , div [ A.class "qrow" ]
            [ span [ A.class "qlabel" ] [ text "問題" ]
            , Keyed.node "div" [ A.class "qwin" ] [ ( String.fromInt m.index, exprView p.text ) ]
            , span [ A.class "score" ] [ text (String.fromInt m.solved ++ " / " ++ String.fromInt m.tried ++ " 正解") ]
            ]
        , Plot.plot mainFrame
            [ SA.class "board"
            , E.on "pointerdown" (posDecoder Down)
            , E.on "pointermove" (posDecoder Move)
            , E.on "pointerup" (D.succeed Up)
            , E.on "pointerleave" (D.succeed Up)
            ]
            (answer ++ drawn)
        , div [ A.class "bar" ]
            [ btn "判定 (Enter)" Submit (m.verdict == Nothing)
            , btn "次へ (Enter)" Next (m.verdict /= Nothing)
            , btn "消す" Clear False
            , span [ A.class "tol" ]
                [ text ("許容度 " ++ String.fromFloat m.tol)
                , input
                    [ A.type_ "range"
                    , A.min (String.fromFloat tolMin)
                    , A.max (String.fromFloat tolMax)
                    , A.step "0.05"
                    , A.value (String.fromFloat m.tol)
                    , E.onInput SetTol
                    ]
                    []
                ]
            ]
        , verdictView m.verdict
        ]


{-| 式を「左辺」「=」「右辺」に分け、テン・テン・(間)・テンッ の順に出す -}
exprView : String -> Html Msg
exprView full =
    let
        ( lhs, rhs ) =
            case String.split " = " full of
                a :: rest ->
                    ( a, String.join " = " rest )

                [] ->
                    ( full, "" )

        beat cls delay t =
            span [ A.class ("beat " ++ cls), A.style "animation-delay" delay ] [ text t ]
    in
    span [ A.class "expr" ]
        [ beat "b1" Theme.beatLhs lhs
        , beat "b2" Theme.beatEq " = "
        , beat "b3" Theme.beatRhs rhs
        ]


{-| 文字のふちを細かく崩して、チョークの粉っぽさを出す(SVG フィルタ) -}
chalkFilter : Html Msg
chalkFilter =
    Svg.svg [ SA.width "0", SA.height "0", SA.style "position:absolute" ]
        [ Svg.filter [ SA.id "chalk", SA.x "-5%", SA.y "-10%", SA.width "110%", SA.height "120%" ]
            [ Svg.feTurbulence [ SA.type_ "fractalNoise", SA.baseFrequency "0.9", SA.numOctaves "2", SA.result "n" ] []
            , Svg.feDisplacementMap [ SA.in_ "SourceGraphic", SA.in2 "n", SA.scale Theme.chalkRough, SA.xChannelSelector "R", SA.yChannelSelector "G" ] []
            ]
        ]


ref : String -> List (List Pt) -> Html Msg
ref name pieces =
    div [ A.class "ref" ]
        [ div [ A.class "refname" ] [ text name ]
        , Plot.plot refFrame [] (List.map (Plot.polyline refFrame Theme.chalk 2.5 1) pieces)
        ]


btn : String -> Msg -> Bool -> Html Msg
btn label msg primary =
    div
        [ A.class
            (if primary then
                "btn primary"

             else
                "btn"
            )
        , E.onClick msg
        ]
        [ text label ]


verdictView : Maybe Verdict -> Html Msg
verdictView mv =
    case mv of
        Nothing ->
            div [ A.class "result" ] [ text "式のグラフを手書きで描いて、判定。線は何本引いてもよい。" ]

        Just v ->
            div [ A.class ("result " ++ (if v.ok then "ok" else "ng")) ]
                [ span [ A.class "big" ]
                    [ text
                        (if v.ok then
                            "正解"

                         else
                            "不正解(" ++ (Defs.tier (Defs.tierOf v.coverage)).name ++ ")"
                        )
                    ]
                , text
                    ("  一致度 "
                        ++ pct v.coverage
                        ++ "  /  線が合っている割合 "
                        ++ pct v.precision
                        ++ "(どちらも 90% 以上で正解)。角・端点 "
                        ++ String.fromInt (List.length (List.filter Tuple.second v.keys))
                        ++ "/"
                        ++ String.fromInt (List.length v.keys)
                        ++ "(すべて押さえて正解)。青緑の太線が答え、印は 青緑=押さえた 赤=外した。"
                    )
                ]


pct : Float -> String
pct x =
    String.fromInt (round (x * 100)) ++ "%"


css : String
css =
    ":root { --bg:" ++ Theme.bg ++ "; --panel:" ++ Theme.panel ++ "; --grid:" ++ Theme.grid ++ "; --text:" ++ Theme.text ++ "; --mute:" ++ Theme.mute
        ++ "; --yellow:" ++ Theme.yellow ++ "; --ok:" ++ Theme.ok ++ "; --ng:" ++ Theme.ng ++ "; --frame:" ++ Theme.frame ++ "; --font:" ++ Theme.font ++ "; --chalkfont:" ++ Theme.chalkFont ++ "; }"
        ++ """
body { margin:0; min-height:100vh; color:var(--text); font:15px/1.6 var(--font); background:var(--bg); }
body::before { content:""; position:fixed; inset:0; pointer-events:none; opacity:.14; mix-blend-mode:overlay;
  background-image:url("data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='220' height='220'><filter id='n'><feTurbulence type='fractalNoise' baseFrequency='.85' numOctaves='2' stitchTiles='stitch'/><feColorMatrix values='0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0 0 0 .9 0'/></filter><rect width='100%' height='100%' filter='url(%23n)'/></svg>"); }
.wrap { position:relative; z-index:1; max-width:720px; margin:0 auto; padding:24px 20px 40px; }
.refs { display:flex; gap:16px; margin-bottom:16px; }
.ref { flex:1; padding:8px 10px 10px; border-radius:8px; background:var(--panel); border:1px solid #3a4a43; }
.ref svg { display:block; width:100%; height:auto; border-radius:4px; }
.refname { font-size:14px; color:var(--mute); margin:0 0 6px 2px; }
.qrow { display:flex; align-items:baseline; gap:18px; margin:0 0 14px; }
.qlabel { font-size:.9rem; letter-spacing:.3em; color:var(--mute); white-space:nowrap; }
.qwin { flex:1; overflow:hidden; padding:6px 0; }
.expr { display:inline-block; font:700 38px/1.2 var(--chalkfont); letter-spacing:.02em; white-space:pre; color:var(--yellow); filter:url(#chalk);
}
.beat { display:inline-block; opacity:0; animation:pop .13s ease-out both; }
.beat.b3 { animation-name:pop3; animation-duration:.2s; }
@keyframes pop { from { opacity:0; transform:scale(1.5); } to { opacity:1; transform:scale(1); } }
@keyframes pop3 { from { opacity:0; transform:scale(2); } 60% { opacity:1; transform:scale(.94); } to { opacity:1; transform:scale(1); } }
.score { color:var(--mute); white-space:nowrap; letter-spacing:.08em; }
.board { display:block; border-radius:8px; touch-action:none; user-select:none; cursor:crosshair; max-width:100%;
  border:6px solid var(--frame); box-shadow:0 6px 14px rgba(0,0,0,.4), inset 0 0 40px rgba(0,0,0,.25); }
.bar { display:flex; gap:10px; align-items:center; margin:18px 0 14px; flex-wrap:wrap; }
.btn { padding:6px 18px; border-radius:6px; cursor:pointer; user-select:none; color:var(--text);
  background:var(--panel); border:1px solid #4a5d54; transition:.15s; }
.btn:hover { border-color:var(--yellow); transform:translateY(-1px); }
.btn.primary { background:var(--yellow); color:#222; border-color:var(--yellow); }
.tol { margin-left:auto; color:var(--mute); display:flex; gap:10px; align-items:center; letter-spacing:.06em; }
.tol input { accent-color:var(--yellow); }
.result { padding:12px 18px; border-radius:8px; color:var(--mute); min-height:3.2em; background:var(--panel); border:1px solid #3a4a43; }
.result.ok, .result.ng { color:var(--text); }
.result.ok { border-color:var(--ok); }
.result.ng { border-color:var(--ng); }
.big { font:600 32px var(--font); letter-spacing:.12em; }
.ng .big { color:var(--ng); }
.ok .big { color:var(--ok); }
"""
