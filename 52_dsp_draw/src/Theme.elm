module Theme exposing (..)

-- 見た目(黒板)の色と書体はこのファイルに集める。
-- 色相 160(深緑)。チョークは光らせず、粉っぽい白と黄で。


bg : String
bg =
    "#1f2a26"


panel : String
panel =
    "#26332e"


{-| 黒板の面。グラフ用紙の地 -}
paper : String
paper =
    "#2b3a34"


grid : String
grid =
    "#3b4d45"


axis : String
axis =
    "#9fb1a8"


{-| 自分で描く線・参照グラフの線(白チョーク) -}
chalk : String
chalk =
    "#f1f0e8"


text : String
text =
    "#e8e6dc"


mute : String
mute =
    "#8fa198"


{-| 問題の式・答えの太線(黄チョーク) -}
yellow : String
yellow =
    "#e9d78a"


ok : String
ok =
    "#9fd8b0"


ng : String
ng =
    "#f08a6c"


frame : String
frame =
    "#8a6b4a"


{-| 正解の回転演出の色。暗い面で見えるよう明るめ -}
spinHsl : Int -> String
spinHsl hue =
    "hsl(" ++ String.fromInt hue ++ ",70%,72%)"


font : String
font =
    "\"Hiragino Maru Gothic ProN\",\"Hiragino Sans\",\"Yu Gothic\",system-ui,sans-serif"


{-| 数式のチョーク書体(Mac の Chalkboard SE。y や t が読みやすい。無ければ Chalkduster、丸ゴシック) -}
chalkFont : String
chalkFont =
    "\"Chalkboard SE\",\"Chalkboard\",Chalkduster,\"Hiragino Maru Gothic ProN\",sans-serif"


{-| 線のかすれ具合(feDisplacementMap の scale。大きいほど粉っぽく崩れる) -}
chalkRough : String
chalkRough =
    "1.3"


{-| 式が出るリズム(秒)。「テン・テン・(間)・テンッ」= 左辺・「=」・右辺の順に出る -}
beatLhs : String
beatLhs =
    "0s"


beatEq : String
beatEq =
    "0.16s"


beatRhs : String
beatRhs =
    "0.62s"
