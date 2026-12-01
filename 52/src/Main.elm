module Main exposing (main)

import Browser
import Browser.Events
import Defs exposing (Pt, Problem, problems, targetOf, tolDefault, tolMax, tolMin, x1, x2)
import Html exposing (Html, div, input, span, text)
import Html.Attributes as A
import Html.Events as E
import Json.Decode as D
import Judge exposing (Verdict)
import Plot exposing (mainFrame, refFrame)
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


main : Program () Model Msg
main =
    Browser.element
        { init = \_ -> ( init, Cmd.none )
        , update = \msg m -> ( update msg m, Cmd.none )
        , view = view
        , subscriptions = \_ -> Browser.Events.onKeyDown (D.map Key (D.field "key" D.string))
        }


init : Model
init =
    { index = 0, strokes = [], current = Nothing, verdict = Nothing, tol = tolDefault, solved = 0, tried = 0 }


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
                    , tried = m.tried + 1
                    , solved =
                        if v.ok then
                            m.solved + 1

                        else
                            m.solved
                }

        Next ->
            { m | index = m.index + 1, strokes = [], current = Nothing, verdict = Nothing }

        Clear ->
            { m | strokes = [], current = Nothing, verdict = Nothing }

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
            List.map (Plot.polyline mainFrame "#1b1a18" 3.5 1) (allStrokes m)

        answer =
            if m.verdict /= Nothing then
                List.map (Plot.polyline mainFrame "#1a7f8e" 9 0.4) target

            else
                []
    in
    div [ A.class "wrap" ]
        [ Html.node "style" [] [ text css ]
        , div [ A.class "head" ]
            [ span [ A.class "expr" ] [ text p.text ]
            , span [ A.class "score" ] [ text (String.fromInt m.solved ++ " / " ++ String.fromInt m.tried ++ " 正解") ]
            ]
        , div [ A.class "refs" ]
            [ ref "x₁(t)" x1, ref "x₂(t)" x2 ]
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


ref : String -> List (List Pt) -> Html Msg
ref name pieces =
    div [ A.class "ref" ]
        [ div [ A.class "refname" ] [ text name ]
        , Plot.plot refFrame [] (List.map (Plot.polyline refFrame "#1b1a18" 2.5 1) pieces)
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
                            "おしい"
                        )
                    ]
                , text
                    ("  なぞれた割合 "
                        ++ pct v.coverage
                        ++ "  /  線が合っている割合 "
                        ++ pct v.precision
                        ++ "(どちらも 90% 以上で正解)。青緑の太線が答え。"
                    )
                ]


pct : Float -> String
pct x =
    String.fromInt (round (x * 100)) ++ "%"


css : String
css =
    """
body { margin:0; background:#ece7dc; color:#1b1a18; font:15px/1.6 "Hiragino Sans","Yu Gothic",system-ui,sans-serif; }
.wrap { max-width:760px; margin:0 auto; padding:20px 20px 40px; }
.head { display:flex; justify-content:space-between; align-items:baseline; margin-bottom:10px; }
.expr { font-family:"Hiragino Mincho ProN","Yu Mincho",serif; font-size:30px; letter-spacing:.04em; }
.score { color:#6b655a; }
.refs { display:flex; gap:14px; margin-bottom:12px; }
.ref { background:#f8f4ea; border:1px solid #d6cfbf; border-radius:6px; padding:6px 8px; }
.refname { font-size:13px; color:#6b655a; }
.board { display:block; border:1px solid #d6cfbf; border-radius:6px; touch-action:none; user-select:none; cursor:crosshair; max-width:100%; }
.bar { display:flex; gap:10px; align-items:center; margin:12px 0; flex-wrap:wrap; }
.btn { background:#f8f4ea; border:1px solid #d6cfbf; border-radius:6px; padding:6px 16px; cursor:pointer; user-select:none; }
.btn.primary { background:#1a7f8e; color:#fff; border-color:#1a7f8e; }
.tol { margin-left:auto; color:#6b655a; display:flex; gap:8px; align-items:center; }
.result { background:#f8f4ea; border:1px solid #d6cfbf; border-radius:6px; padding:10px 14px; color:#6b655a; }
.result.ok { border-left:5px solid #1a7f8e; color:#1b1a18; }
.result.ng { border-left:5px solid #a4492c; color:#1b1a18; }
.big { font-size:20px; font-weight:600; }
"""
