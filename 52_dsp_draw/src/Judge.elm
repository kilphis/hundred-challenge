module Judge exposing (Verdict, judge)

-- 手書きの線と答えの折れ線を、どちらも細かい点に刻んで距離を比べる。
--   coverage  = 一致度。答えの線全体のなぞれ具合と、角・端点(答えの折れ線の頂点)を押さえた割合を keyWeight で混ぜる
--   keyHit    = 角・端点のうち、手書きの線が tol 以内まで来ている割合
--   precision = 手書きの線のうち、答えの線かt軸(y=0)から tol 以内にある割合(余計な線が無い割合)
-- t軸の上は、答えがその辺りで0なので何本引いてもよい。

import Defs exposing (Pt, keyPass, keyWeight, passRate, sampleStep)


type alias Verdict =
    { coverage : Float, precision : Float, keyHit : Float, keys : List ( Pt, Bool ), ok : Bool }


judge : Float -> List (List Pt) -> List (List Pt) -> Verdict
judge tol target strokes =
    let
        tgt =
            List.concatMap (densify sampleStep) target

        drawn =
            List.concatMap (densify sampleStep) strokes

        keyPts =
            List.concat target
    in
    if List.isEmpty drawn then
        { coverage = 0, precision = 0, keyHit = 0, keys = List.map (\k -> ( k, False )) keyPts, ok = False }

    else
        let
            line =
                ratio (\p -> nearest p drawn <= tol) tgt

            keys =
                List.map (\k -> ( k, nearest k drawn <= tol )) keyPts

            keyHit =
                ratio Tuple.second keys

            cov =
                (1 - keyWeight) * line + keyWeight * keyHit

            prec =
                ratio (\( t, y ) -> min (abs y) (nearest ( t, y ) tgt) <= tol) drawn
        in
        { coverage = cov, precision = prec, keyHit = keyHit, keys = keys, ok = cov >= passRate && prec >= passRate && keyHit >= keyPass }


ratio : (a -> Bool) -> List a -> Float
ratio f xs =
    if List.isEmpty xs then
        1

    else
        toFloat (List.length (List.filter f xs)) / toFloat (List.length xs)


nearest : Pt -> List Pt -> Float
nearest ( px, py ) pts =
    List.foldl
        (\( qx, qy ) m -> min m (sqrt ((px - qx) ^ 2 + (py - qy) ^ 2)))
        1.0e9
        pts


{-| 折れ線を step 間隔の点に刻む -}
densify : Float -> List Pt -> List Pt
densify step pts =
    let
        segs =
            List.map2 (seg step) pts (List.drop 1 pts) |> List.concat
    in
    segs ++ (List.reverse pts |> List.take 1)


seg : Float -> Pt -> Pt -> List Pt
seg step ( ax, ay ) ( bx, by ) =
    let
        len =
            sqrt ((bx - ax) ^ 2 + (by - ay) ^ 2)

        n =
            max 1 (ceiling (len / step))
    in
    List.range 0 (n - 1)
        |> List.map
            (\i ->
                let
                    s =
                        toFloat i / toFloat n
                in
                ( ax + (bx - ax) * s, ay + (by - ay) * s )
            )
