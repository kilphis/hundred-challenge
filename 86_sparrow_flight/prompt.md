---
tags: [100日チャレンジ]
---


```つぶやき 2026-12-22 09:54 session:21fc2fa4



はい、国土交通省が公式に提供している PLATEAU 配信サービス（Web API / 3D Tiles 配信） があり、データを手動でダウンロードしなくても、URLを指定して直接3D都市モデルを読み込むことができます。APIキーの登録も不要です。 [1] (https://docs.plateauview.mlit.go.jp/), [2] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)

提供されている主なAPI・配信サービス

用途に合わせて2種類のAPIを組み合わせて使います。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/), [2] (https://docs.plateauview.mlit.go.jp/)

1. データカタログ API（欲しい都市のURLを探すAPI）

全国のどの都市・どの種類のデータが配信されているかを検索し、配信URL（JSON）を取得するAPIです。REST API と GraphQL API の両方が用意されています。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)
• REST API エンドポイント: GET https://api.plateauview.mlit.go.jp/datacatalog/plateau-datasets
• 取得できる情報: 自治体名（例：熊本市）、データ種別（建物、地形、道路など）、精細度（LOD1 / LOD2）、そして読み込み用の composite_url（tileset.json への直リンク）が返ってきます。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)

2. 3D Tiles / Terrain 配信（3D空間へ直接ストリーミングするAPI）

カタログAPIで取得した tileset.json のURLを Three.js などのレンダラーに渡すと、カメラの視界に入った建物データだけをリアルタイムに配信（ストリーミング）してくれます。 [1] (https://www.mlit.go.jp/plateau/learning/tpc12-2/), [2] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)
• URL例（LOD1・全都市共通の形式）: https://api.plateauview.mlit.go.jp/datacatalog/3dtiles/{データID}/tileset.json
• 自動更新対応: URLの年度部分を -latest に指定しておくと、新しい年度のデータが公開された際に自動で最新データへ切り替わります。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)

Three.js でAPIから読み込む際のポイント

Three.js から PLATEAU の 3D Tiles API を直接利用する場合、標準のローダーだけでは対応していないため、以下のライブラリと座標変換を組み合わせます。 [1] (https://github.com/NASA-AMMOS/3DTilesRendererJS), [2] (https://www.mlit.go.jp/plateau/learning/tpc12-2/)
1. レンダラーの導入: NASA公開のオープンソースライブラリ 3d-tiles-renderer を使うと、tileset.json のURLを渡すだけでストリーミング表示ができます。
2. 座標系の変換（重要）: PLATEAUの3D Tilesは地球の中心を原点とする座標系（ECEF）で配信されるため、そのまま読み込むと原点から約6,400km離れた位置に傾いて配置されます。PLATEAU公式のThree.jsチュートリアルで紹介されている変換コードを使い、対象エリアの地面が原点 (0, 0, 0) になるように回転・移動させて使います。 [1] (https://www.mlit.go.jp/plateau/learning/tpc12-2/), [2] (https://github.com/NASA-AMMOS/3DTilesRendererJS)
※なお、この配信サービスは現在「試験運用中」として公開されており、仕様やURLが変更される可能性がある点だけご留意ください。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)
よろしければ、以下のどちらから進めたいか教えてください。
• 特定エリアの配信URLを調べる方法（例：熊本市の tileset.json URLの取得）
• Three.js + 3d-tiles-renderer の最小サンプルコード（座標変換を含む読み込み実装）
ご希望に合わせて、具体的なコードやエンドポイントの叩き方をご案内します。


まず、このアニメーションを作りたい。ドット絵も3dモデルも。ドット絵で鳥が飛ぶ姿を見たいし、3dで鳥になって飛びたい。
そのために必要なコマ送りのための素材を作成したい。




壁打ち) 鳥の飛び方って二つあるねんな
パタパタっって飛ぶ飛び方と、
バタッ ヒューン　って弾丸みたいに飛ぶ飛び方。

この二つ、再現したい。



今までのプロンプトから私のやりたいことを整理して
```


```つぶやき 2026-12-22 09:55 session:0b7b68ad
mndlコマンドの引数って一つだけ
```


```つぶやき 2026-12-22 09:55 session:0b7b68ad
mndlコマンドの引数って一つだけ？
```


```つぶやき 2026-12-22 09:55 session:0b7b68ad
mvdl
```


```つぶやき 2026-12-22 09:58 session:21fc2fa4



はい、国土交通省が公式に提供している PLATEAU 配信サービス（Web API / 3D Tiles 配信） があり、データを手動でダウンロードしなくても、URLを指定して直接3D都市モデルを読み込むことができます。APIキーの登録も不要です。 [1] (https://docs.plateauview.mlit.go.jp/), [2] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)

提供されている主なAPI・配信サービス

用途に合わせて2種類のAPIを組み合わせて使います。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/), [2] (https://docs.plateauview.mlit.go.jp/)

1. データカタログ API（欲しい都市のURLを探すAPI）

全国のどの都市・どの種類のデータが配信されているかを検索し、配信URL（JSON）を取得するAPIです。REST API と GraphQL API の両方が用意されています。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)
• REST API エンドポイント: GET https://api.plateauview.mlit.go.jp/datacatalog/plateau-datasets
• 取得できる情報: 自治体名（例：熊本市）、データ種別（建物、地形、道路など）、精細度（LOD1 / LOD2）、そして読み込み用の composite_url（tileset.json への直リンク）が返ってきます。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)

2. 3D Tiles / Terrain 配信（3D空間へ直接ストリーミングするAPI）

カタログAPIで取得した tileset.json のURLを Three.js などのレンダラーに渡すと、カメラの視界に入った建物データだけをリアルタイムに配信（ストリーミング）してくれます。 [1] (https://www.mlit.go.jp/plateau/learning/tpc12-2/), [2] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)
• URL例（LOD1・全都市共通の形式）: https://api.plateauview.mlit.go.jp/datacatalog/3dtiles/{データID}/tileset.json
• 自動更新対応: URLの年度部分を -latest に指定しておくと、新しい年度のデータが公開された際に自動で最新データへ切り替わります。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)

Three.js でAPIから読み込む際のポイント

Three.js から PLATEAU の 3D Tiles API を直接利用する場合、標準のローダーだけでは対応していないため、以下のライブラリと座標変換を組み合わせます。 [1] (https://github.com/NASA-AMMOS/3DTilesRendererJS), [2] (https://www.mlit.go.jp/plateau/learning/tpc12-2/)
1. レンダラーの導入: NASA公開のオープンソースライブラリ 3d-tiles-renderer を使うと、tileset.json のURLを渡すだけでストリーミング表示ができます。
2. 座標系の変換（重要）: PLATEAUの3D Tilesは地球の中心を原点とする座標系（ECEF）で配信されるため、そのまま読み込むと原点から約6,400km離れた位置に傾いて配置されます。PLATEAU公式のThree.jsチュートリアルで紹介されている変換コードを使い、対象エリアの地面が原点 (0, 0, 0) になるように回転・移動させて使います。 [1] (https://www.mlit.go.jp/plateau/learning/tpc12-2/), [2] (https://github.com/NASA-AMMOS/3DTilesRendererJS)
※なお、この配信サービスは現在「試験運用中」として公開されており、仕様やURLが変更される可能性がある点だけご留意ください。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)
よろしければ、以下のどちらから進めたいか教えてください。
• 特定エリアの配信URLを調べる方法（例：熊本市の tileset.json URLの取得）
• Three.js + 3d-tiles-renderer の最小サンプルコード（座標変換を含む読み込み実装）
ご希望に合わせて、具体的なコードやエンドポイントの叩き方をご案内します。


まず、このアニメーションを作りたい。ドット絵も3dモデルも。ドット絵で鳥が飛ぶ姿を見たいし、3dで鳥になって飛びたい。
そのために必要なコマ送りのための素材を作成したい。




壁打ち) 鳥の飛び方って二つあるねんな
パタパタっって飛ぶ飛び方と、
バタッ ヒューン　って弾丸みたいに飛ぶ飛び方。

この二つ、再現したい。


今までのプロンプトから私のやりたいことを整理して
後ついでに画像ファイルも名前をつけて
```


```つぶやき 2026-12-22 09:58 session:21fc2fa4



はい、国土交通省が公式に提供している PLATEAU 配信サービス（Web API / 3D Tiles 配信） があり、データを手動でダウンロードしなくても、URLを指定して直接3D都市モデルを読み込むことができます。APIキーの登録も不要です。 [1] (https://docs.plateauview.mlit.go.jp/), [2] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)

提供されている主なAPI・配信サービス

用途に合わせて2種類のAPIを組み合わせて使います。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/), [2] (https://docs.plateauview.mlit.go.jp/)

1. データカタログ API（欲しい都市のURLを探すAPI）

全国のどの都市・どの種類のデータが配信されているかを検索し、配信URL（JSON）を取得するAPIです。REST API と GraphQL API の両方が用意されています。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)
• REST API エンドポイント: GET https://api.plateauview.mlit.go.jp/datacatalog/plateau-datasets
• 取得できる情報: 自治体名（例：熊本市）、データ種別（建物、地形、道路など）、精細度（LOD1 / LOD2）、そして読み込み用の composite_url（tileset.json への直リンク）が返ってきます。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)

2. 3D Tiles / Terrain 配信（3D空間へ直接ストリーミングするAPI）

カタログAPIで取得した tileset.json のURLを Three.js などのレンダラーに渡すと、カメラの視界に入った建物データだけをリアルタイムに配信（ストリーミング）してくれます。 [1] (https://www.mlit.go.jp/plateau/learning/tpc12-2/), [2] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)
• URL例（LOD1・全都市共通の形式）: https://api.plateauview.mlit.go.jp/datacatalog/3dtiles/{データID}/tileset.json
• 自動更新対応: URLの年度部分を -latest に指定しておくと、新しい年度のデータが公開された際に自動で最新データへ切り替わります。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)

Three.js でAPIから読み込む際のポイント

Three.js から PLATEAU の 3D Tiles API を直接利用する場合、標準のローダーだけでは対応していないため、以下のライブラリと座標変換を組み合わせます。 [1] (https://github.com/NASA-AMMOS/3DTilesRendererJS), [2] (https://www.mlit.go.jp/plateau/learning/tpc12-2/)
1. レンダラーの導入: NASA公開のオープンソースライブラリ 3d-tiles-renderer を使うと、tileset.json のURLを渡すだけでストリーミング表示ができます。
2. 座標系の変換（重要）: PLATEAUの3D Tilesは地球の中心を原点とする座標系（ECEF）で配信されるため、そのまま読み込むと原点から約6,400km離れた位置に傾いて配置されます。PLATEAU公式のThree.jsチュートリアルで紹介されている変換コードを使い、対象エリアの地面が原点 (0, 0, 0) になるように回転・移動させて使います。 [1] (https://www.mlit.go.jp/plateau/learning/tpc12-2/), [2] (https://github.com/NASA-AMMOS/3DTilesRendererJS)
※なお、この配信サービスは現在「試験運用中」として公開されており、仕様やURLが変更される可能性がある点だけご留意ください。 [1] (https://docs.plateauview.mlit.go.jp/datasets/3d-tiles/)
よろしければ、以下のどちらから進めたいか教えてください。
• 特定エリアの配信URLを調べる方法（例：熊本市の tileset.json URLの取得）
• Three.js + 3d-tiles-renderer の最小サンプルコード（座標変換を含む読み込み実装）
ご希望に合わせて、具体的なコードやエンドポイントの叩き方をご案内します。


まず、このアニメーションを作りたい。ドット絵も3dモデルも。ドット絵で鳥が飛ぶ姿を見たいし、3dで鳥になって飛びたい。
そのために必要なコマ送りのための素材を作成したい。




壁打ち) 鳥の飛び方って二つあるねんな
パタパタっって飛ぶ飛び方と、
バタッ ヒューン　って弾丸みたいに飛ぶ飛び方。

この二つ、再現したい。


今までのプロンプトから私のやりたいことを整理して
後ついでに画像ファイルも名前をつけてpngに変換して
```


```つぶやき 2026-12-22 10:06 session:42ca66a4
ターミナル内で画像を表示する方法は？
```


```つぶやき 2026-12-22 10:07 session:42ca66a4
ghosttyだよ
orcaの時もたまにある
```


```つぶやき 2026-12-22 10:13 session:21fc2fa4
何か質問ある？
CLAUDE.mdを作って欲しい
次のセッションで作成していくことになる
```


```つぶやき 2026-12-22 10:29 session:42ca66a4
chafaと言うコマンドがこのmacに導入されたね
hlpなどのメモを更新しといて
```


```つぶやき 2026-12-22 10:32 session:21fc2fa4
3dの画像は二つない？
```


```つぶやき 2026-12-22 10:34 session:21fc2fa4
mvdl orig_jpeg/
新しい画像を作ってみた
どう？助かる？
```


```つぶやき 2026-12-22 11:07 session:aacffa63
じゃあタスクを執行してください
今日の芯は両方ですが、あなたの担当は3Dです
PLATEAUを舞台に使います。流石に全部というわけではないでしょう。まず狭い範囲だけで行うます
飛び方の切り替えですが、まず羽ばたきをspaceで行うようにします。キーの押し方で変化するようにするといいでしょう
他に質問は？
```


```つぶやき 2026-12-22 11:09 session:21fc2fa4
羽ばたきの打ち下ろしと弾丸飛行の三面図も作ってみた
```


```つぶやき 2026-12-22 11:11 session:5f107e94
あなたはドット絵で鳥をwasdで操作できるようにしてください
```


```つぶやき 2026-12-22 11:21 session:5f107e94
この2dアプリを分離しようか
```


```つぶやき 2026-12-22 11:22 session:d7ee4b18
84とか64とか、作らずに飛んじゃったフォルダの扱いどうしよう
```


```つぶやき 2026-12-22 11:22 session:5f107e94
ごめん分離って100日チャレンジの別のdayに分離しようって感じ
```


```つぶやき 2026-12-22 11:25 session:5f107e94
削除していいよ
```


```つぶやき 2026-12-22 11:32 session:aacffa63
今はしなくていいけど、圧縮処理を工夫すれば良さげだよね
あと、小さな黒い鳥が映える、って書いてあるけど、私がそもそも作りたいのは自分が鳥を操作して飛び回す3人称視点のものだよ
描画に関してはgpuを使えばいいんじゃない？素人意見だけど
```


```つぶやき 2026-12-22 11:45 session:aacffa63
AとCを切り替えられるようにして実装しよう。
作るものを整理しよう
後続セッションのためにCLAUDE.mdを作り直して
```


```つぶやき 2026-12-22 17:42 session:dd7d7268
飛ぶ舞台を用意するために、オープンな3dデータを使った。(ちょうど講義でオープンデータに触れていたこともあって。)だけど、飛んでて気持ちのいいものにはならなかった。そりゃそうだ、無駄なデータも多すぎる。pngを壁に貼り付けてたっぽいんだけど、これを白一色に染めた建物などに適当に配色してればもっと軽くいけたんじゃないかと思う。
- 鳥の飛ぶ感覚はあまり気持ちのいいものとはいえなかった。多分、弾丸のように加速する感覚がなかったってのもあると思う。あと、タイミングが合ってたらエフェクトが鳴るようにしてもよかった。てか今実装しようかな

これを今改善して
```
