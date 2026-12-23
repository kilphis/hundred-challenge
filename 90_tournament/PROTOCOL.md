# 通信の約束(サーバー ⇔ 画面)

サーバーが唯一の真実。画面は受け取った `state` を描き、入力を送るだけ。JSON のテキストフレーム `{ "t": 種類, ... }`。
時刻はすべてサーバーの epoch ミリ秒。画面は `state.now` と自分の `Date.now()` の差(offset)で合わせる。

## 起動と接続先

- そのフォルダで `./run.sh`(ホストは `http://localhost:8090`)。画面は `web/` を `/` で配る。
- 画面の接続先: `web/config.js` の `CONFIG.server` が空なら、画面を配ったサーバーの `/ws` と `/api`。URL に `?server=host:port` があればそちらへ(開発モード用)。
- `./run.sh --develop`: サーバーは `:8090`、画面は `_devkit/serve.py` が `:8091` で配り(dev.js を差し込み、操作を `web/feedback/` に保存)、入口は `http://localhost:8091/?server=localhost:8090`。この入口では `/screen/<コード>` が使えない(serve.py は静的配信だけ)ので、大画面は `?screen` などの画面側の合図で切り替えること。

## HTTP

| 道 | 誰が | 返り値 |
|---|---|---|
| `GET /api/info` | 誰でも | `{"isHost":true,"publicUrl":"https://xxx.trycloudflare.com"|null,"lanUrl":"http://192.168.0.5:8090"|null,"develop":false}`。`isHost` は「このサーバーのPCのブラウザ(ループバックかつ転送ヘッダー無し)」のときだけ true。トンネル・LAN 経由は false |
| `POST /api/rooms` | ホストのみ(それ以外は 403 `{"err":"host_only"}`) | 本文 `{"name":"あなた","play":true}`(develop 起動のときだけ `"seed":123` も可)。返り値 `{"code":"K7QD","pid":"p1","token":"<秘密>"}`。token をブラウザに保存し、`/ws` の `hi` に渡す。「秘密のホスト用 URL」は画面側が `?k=<token>#<コード>` の形で作る |
| `GET /api/rooms/<コード>` | 誰でも | 200 `{"code","phase","count"}` / 404 |
| 静的ファイル | 誰でも | `web/` の中身。`/`、`/screen/<コード>`、拡張子の無い道は `index.html`。拡張子つきで無いものは 404 |

develop 起動(`DEVELOP=1`)のときだけ、`/api/*` に `access-control-allow-origin: *` が付く(画面を `_devkit/serve.py` から配るため)。

## WebSocket

`/ws?code=K7QD`(`/ws/K7QD` でも可)。コードが無い部屋は 404 で、つながらない。つないだら最初に `hi` を送る。

### 画面 → サーバー

```jsonc
{"t":"hi","token":"…","name":"あや","role":"spectator"}   // token があれば元の人として復帰。無ければ name で新しく参加。role("player"|"spectator")は新規参加のときだけ・省略可(省略は席があれば参加者)。抽選のあと・参加者が満員のときは、参加を望んでも観戦者
{"t":"setrole","role":"player"}          // ロビーだけ: 参加者 ⇄ 観戦者を自分で切り替える(ホストも可)。抽選のあとは err not_in_lobby、参加者が上限(16)のとき観戦者→参加者は err players_full。「もう一度」では、敗退・抽選で外れた人(out)は参加者に戻り、自分で選んだ観戦者は観戦のまま
{"t":"hb","vis":"visible","on":true}     // 5秒ごと(画面が裏に回った・回線が変わったときもすぐ)。vis は "visible"|"hidden"、on は navigator.onLine。8秒届かないと「切断中」。vis・on は省略可(ホストの診断用)
{"t":"diag","code":1006,"hidden":true,"on":true,"ms":9000}   // つなぎ直せた直後に1回。切れたときの close code・そのときの画面の裏/回線・つながらなかった時間(ms)
{"t":"in","match":"r0m1","data":{"op":"pick","hand":"rock","n":1}}   // じゃんけん: 選ぶ(何度でも変えられる)
{"t":"in","match":"r0m1","data":{"op":"lock","n":1}}                 // 決定。確定後は変えられない。n は何回目の出し直しか(古い n は無視)
{"t":"host","op":"draw"}                                // 組み合わせを決める(ロビーのみ・席に着ける人が2人以上)。切断中の人と、画面が裏(hb の vis:"hidden")の人は観戦者になり、「もう一度」で席に戻る
{"t":"host","op":"rule","match":"r1m0","action":"a"}    // 裁定: "a" / "b" が勝ち、"coin" は乱数
{"t":"host","op":"addbot"}  {"t":"host","op":"rmbot","pid":"p5"}  {"t":"host","op":"kick","pid":"p3"}   // ロビーのみ
{"t":"host","op":"again"}                               // 優勝のあと、同じ顔ぶれでロビーへ
{"t":"host","op":"approve","conn":7}  {"t":"host","op":"deny","conn":7}   // claim の承認・却下
{"t":"claim","pid":"p3"}                // token を失った人の「これは私」。ホストが承認すると hello で新しい token が来る
{"t":"follow","match":"r0m1"}           // 受け付けるが何もしない(追う試合は画面側の状態)
```

host の操作はホスト(`hostPid` の人)だけが効く。それ以外は `err host_only`。

### サーバー → 画面

**1回の変化ごとの順序: `cue` を先に(積んだ順)、そのあと `state`。** 画面は cue を演出キューに積み、再生中は `state` を保留して、キューが空になってから反映する。ただし試合の中のゲーム表示(`match.game`)は保留せず、すぐ描いてよい。

```jsonc
// hi への返事。token は新しく参加したときと claim 承認のときだけ付く
{"t":"hello","pid":"p3","token":"9f2c…","role":"player","isHost":false,"now":1766450000000}

// token も name も無いとき(まだ誰でもない)。名前を入れるか、名前の一覧から claim する
{"t":"anon","phase":"running","people":[{"pid":"p3","name":"あや","role":"player","bot":false,"away":true}]}

{"t":"err","code":"need_name|host_only|bad_token|not_in_lobby|too_few|bad_input|room_full","msg":"…"}
{"t":"replaced"}                  // 同じ人が別のタブでつないだ。こちらは観戦表示にする
{"t":"claim_pending","pid":"p3"}  {"t":"claim_denied"}  {"t":"kicked"}
```

#### `state`(受け手ごとに作る。全員に毎回、全部送る)

```jsonc
{
  "t":"state", "now":1766450000000, "code":"K7QD", "seq":12,
  "phase":"lobby",                       // lobby | running | finished
  "hostPid":"p1",
  "you":{"pid":"p3","role":"player","isHost":false},   // 誰でもない接続には来ない(anon を使う)
  "settings":{"game":"rps","maxPlayers":16,"need":1,"moveSec":12,"awayWaitSec":60},
  "people":[ {"pid":"p1","name":"わたる","color":0,"bot":false,"role":"player","away":false} ],
      // role: player(勝ち残り・ロビーでは参加者) | out(敗退) | spectator(最初から観戦)
      // color: 0,1,2…(画面側のパレットの番号。人数を超えたら画面側で割る)
  "bracket":null,                        // lobby の間は null
  "champion":null,                       // 優勝した人の pid(finished のとき)
  "watchers":2,                          // 観戦者(spectator)の人数
  "claims":[],                           // ホストにだけ: [{"conn":7,"pid":"p3","name":"あや"}]
  "round":{"started":0,"nextStartAt":1766450004200}   // 開始済みの最後のラウンド(-1=まだ)と、次のラウンドが始まる予定時刻(0=予定なし)
}
```

`bracket`(running・finished のとき):

```jsonc
{
  "size":8, "rounds":3, "names":["準々決勝","準決勝","決勝"],
  "matches":[
    { "id":"r0m1", "round":0, "index":1,
      "a":{"pid":"p3","from":"seed"}, "b":{"pid":null,"from":"bye"},     // from: seed | bye | winner:<試合ID>
      "next":{"match":"r1m0","side":0},                                  // 決勝は null。side 0 = a 側
      "state":"waiting|ready|playing|done",
      "winner":null,                       // 0(a) | 1(b) | null
      "reason":"",                         // played | bye | forfeit | host | coin | ""
      "paused":false,                      // 切断を待っている
      "game":null,                         // playing の間だけ。受け手ごとの view(下)
      "log":[]                             // done のとき、出し直しの履歴(下)
    }
  ]
}
```

試合の並びは 1回戦(index 0…)、2回戦…、決勝の順。`a`/`b` は表のデータ上の側で、接続順・再接続順では変わらない。画面の上下・左右は「自分が手前」で描くこと。

#### じゃんけんの `match.game`

```jsonc
{
  "game":"rps", "n":1,                     // n = 何回目の出し直しか(あいこで増える)
  "status":"choosing",                     // choosing | revealing(公開中・まだ続く) | done(公開中・これで決着)
  "side":"a",                              // 自分の側 "a" | "b"。選手でない人は null
  "mine":"rock",                           // 自分が選んでいる手。決定前でも本人にだけ載る。他の人は null
  "locked":false, "oppLocked":true,        // 選手: 自分・相手が決定済みか。観戦者: locked=a側、oppLocked=b側
  "hands":null,                            // 公開前は必ず null(相手の手は通信に出ない)。公開後は ["rock","paper"]([a,b])
  "result":null,                           // 公開後 "a" | "b" | "draw"
  "auto":[false,false],                    // 公開後、その手が「おまかせ」(時間切れでランダム)だったか [a,b]
  "wins":[0,0], "need":1, "drawCount":0,   // 取った勝ち数、先に取る数、いまのあいこの連続回数
  "deadlineAt":1766450012000,              // choosing の締切 / revealing の終わり。サーバー時刻
  "remainMs":0, "paused":false             // paused のとき、止まった残り時間(再開すると deadlineAt が動く)
}
```

`log` の要素(終局後。手は公開済みなので載せる): `{"n":1,"hands":["rock","paper"],"result":"b","auto":[false,false]}`。

#### メイクテンの `match.game`(`settings.game = "make10"`)

2人は**別々の問題**を解く(ただし同じ難易度の段階 `tier`)。先に自分の問題で 10 を作った側の 10 が相手へ飛び、相手の HP が1減る。互いに新しい問題が配られる。HP は `need - 相手の勝ち数`(既定 2 = 2先取)。相手の玉(いまの札)も見える。覗き見で得にならない(問題が別なので)。

```jsonc
{ "game":"make10", "n":1,                  // n = 何問目か(だれかが 10 を作る/時間切れで問題が替わると増える)
  "status":"playing",                      // playing | revealing(公開中・まだ続く) | done(公開中・これで決着)
  "side":"a",                              // 自分の側。選手でなければ null
  "tier":1,                                // この n の難易度の段階: 0=易 1=中 2=難。2人とも同じ(解の数で分類。design_make10.md 第13章)
  "nums":[3,7,1,9],                        // 自分の問題(最初の4つ)。観戦者は a 側の問題
  "orbs":[["3","7","1","9"],["2","8"]],    // [a側, b側] の「いまの玉」(合体後の札)。合体のたびに減り、10 を作ると ["10"]。分数は "7/3"・負は "-7/3"。式は載せない
  "mine":[{"a":0,"o":"+","b":1}],          // 自分の合体の記録。観戦者は null
  "progress":[1,0], "passed":[false,false],// 合体した回数 / あきらめた側
  "hp":[2,1],                              // 残り HP [a,b]。= need - 相手の勝ち数。公開中(revealing/done)は、すでに減った後の値
  "result":null, "expr":null,              // 公開後 "a"|"b"|"timeout" と式(勝者の式。timeout は自分の問題の答えの一例。観戦者は a 側)。playing の間は必ず null
  "wins":[0,1], "need":2, "timeouts":0,    // wins = 取った問題数(= 相手に当てた数)
  "totalMs":45000, "deadlineAt":1766450045000, "remainMs":0, "paused":false }
```

- 合体 `{"a":i,"o":"+","b":j}`: いまの札の i 番目と j 番目を `i o j`(a が左)で合体。2枚を除き、結果を末尾に足す。`o` は `"+" "-" "*" "/"`。
- 画面 → サーバー(`in` の `data`。`n` は画面が付ける): `{"op":"steps","n":1,"steps":[合体,…]}`(0〜3個。全記録を毎回送る。冪等。**自分の問題 `nums` に対する**記録)、`{"op":"pass","n":1}`(その問題を自分だけ降りる)。不正・古い `n`・公開中・切断中・`pass` 済みは黙って無視。
- 先に正解の記録(3個で 10)が届いた方が勝ち(攻撃)。その瞬間に `status` が `revealing`/`done` になり、`result` は攻撃した側(a|b)、`hp` はもう減っている。どちらも解けないと時間切れ(答えの例を見せて、2人に新しい問題を配る。連続 2 回でコイン)。
- 問題が替わる(`n` が増える)とき、`nums`・`orbs`・`tier` が全部入れ替わる。段階 `tier` は問題ごとにランダム(2人は同じ)。
- cue は既存の `reveal` を使い回す(新しい型は足さない): `{"type":"reveal","n":1,"game":"make10","result":"a|b|timeout","expr":"…","hp":[a,b],"tier":1}`。**`result` が a|b のとき「その側の 10 が相手へ飛ぶ」= attack**(場面の `attack(cue)` に渡す。`timeout` は渡さなくてよい)。cue が来なくても `view` の遷移(`playing` → `revealing|done` かつ `result` が a|b)だけで場面は同じ演出を出せる。
- `log` の要素: `{"n":1,"tier":1,"nums":[[3,7,1,9],[2,4,6,8]],"result":"a","expr":"…"}`(`nums` は [a側, b側] の2つの問題)。
- `settings.need` / `settings.moveSec` は選ばれたゲームの値(メイクテン 2 と 45。HP 2)。
- ホストのゲーム選択(ロビーだけ): `{"t":"host","op":"setgame","action":"make10"}`。エラーは `bad_input`(知らない id)・`not_in_lobby`。

#### 単語クイズの `match.game`(`settings.game = "wordquiz"`)

同じ問題・同じ4択が2人に同時に出る**早押し**。先に正解を押した方が1点、3点先取。お手つき(不正解)はその問題だけ自分をロック。両者お手つき・時間切れは点なしで新しい問題(連続 3 回でコイン)。

```jsonc
{ "game":"wordquiz", "n":1,                 // n = 何問目か(点なしで問題が替わると増える)
  "status":"playing",                       // playing | revealing(公開中・まだ続く) | done(公開中・これで決着)
  "side":"a",                               // 自分の側。選手でなければ null
  "form":"en2ja",                           // en2ja | ja2en | def2en
  "prompt":"Complex", "hint":"(adj.) ˈkəmˈpleks",
  "choices":["複雑な","効率","実験","機能、働き"],   // 2人とも同じ並び。観戦者にも同じ
  "mine":null,                              // 自分が押した番号。本人だけ(他は null)
  "foul":[false,true],                      // お手つきでロック中 [a,b]。何を押したかは出ない
  "answer":null, "word":null,               // 公開後だけ: 正解の番号 / {"word","pos","ipa","ja","def"}
  "result":null, "ms":null,                 // 公開後 "a"|"b"|"timeout"(点なし)と、取った側のかかった ms
  "wins":[1,0], "need":3, "voids":0,
  "startAt":1766450001600,                  // 回答が開く時刻。問題の最初に出題形式の帯(下)が出て、startAt で消える。制限時間は startAt から
  "totalMs":12000, "deadlineAt":1766450013600, "remainMs":0, "paused":false }  // deadlineAt = startAt + totalMs。totalMs は形式ごと(定義→英 20000、和→英・英→和 12000)
```
- **制限時間は形式ごと**: 定義→英は定義文を読む分だけ長く 20 秒(`wq_move_def_ms`)、和→英・英→和は 12 秒(`wq_move_ms`)。バーの全長は view の `totalMs`(画面は `settings.moveSec` ではなくこちらを使う)。`settings.moveSec` は 12 のまま(ロビーの規則の一行は「制限 12 秒(定義は 20 秒)」と出す)。ボットの間合いも形式で変わる(定義→英は 4〜14 秒、ほかは 2.5〜9 秒)
- **出題形式の帯**(cue ではなく view の `startAt` で表す): 問題が替わると、`startAt` まで(`wq_intro_ms` = 1.6 秒)は両者とも押せない(サーバーは `startAt` より前の `pick` を黙って無視)。画面は `playing` かつ `now < startAt` の間、画面中央に形式の帯(`form` ごとの文言は画面の defs。英→和「意味を選べ!」・和→英「英単語を選べ!」・定義→英「定義から単語を答えよ!」)を出し、問題文と選択肢は `startAt` で出す。帯の有無が state だけで決まるので、再接続した人にも残りの間だけ同じ帯が出て、見逃しても表は正しい。ボットの間合いも `startAt` から数える
- `in` の `data`: `{"op":"pick","n":1,"i":2}`(`n` は画面が付ける)。**選択肢の文字でなく番号を送る**。公開中・切断中・古い `n`・範囲外・ロック中は黙って無視
- cue は既存の `reveal` を使い回す: `{"type":"reveal","match":"r0m1","n":1,"game":"wordquiz","result":"a","answer":0,"word":"Complex"}`。`result` が `timeout` なら点なし
- `log` の要素: `{"n":1,"form":"en2ja","word":"Complex","pos":"adj.","ja":"複雑な","result":"a","ms":2410,"foul":[false,true]}`
- `settings.need` / `settings.moveSec` は選ばれたゲームの値(単語クイズ 3 と 12)
- **`settings.options`**(新。選べる設定の無いゲームは `[]`): `[{"key":"deck","value":"unit6_1","choices":[{"id":"unit6_1","label":"Unit 6-1 The Lazy Brain(13語)"}]}]`。`value` が選択中。いまは単語クイズの `deck`(単語帳)と `form`(出題形式)
- **`form`(出題形式)**: `value` は `mix`(既定。3形式を混ぜる)| `en2ja` | `ja2en` | `def2en`。`choices` は `[{"id":"mix","label":"混ぜる"},{"id":"en2ja","label":"英→和"},…]`。**いまの単語帳で遊べない形式は `choices` に出ない**(その形式の問題が `wq_min_words`(6)本に満たない。例: 定義が無い語ばかりの帳の「定義→英」)。選んだあとで帳を替えて使えなくなったら、`value` は `mix` に見え、実際の出題も混ぜる。1つに決めると、その試合の全問がその形式(予告帯の文言も毎問同じ)
- ホストの設定選び(ロビーだけ): `{"t":"host","op":"setopt","key":"deck","action":"unit6_1"}`(`action` が値)。エラーは `bad_input`(知らない key・値)・`not_in_lobby`。選んだ設定は「もう一度」でも残る
- **`study`(待ち時間の単語学習。単語クイズだけ)**: 画面 → `{"t":"study"}`(ロビー・勝ち抜け待機・通信待ちの枠が要るときに送る。画面の口は `net.send(m)` = 生の1メッセージ)。サーバーは**要求した人だけ**に `{"t":"study","cards":[{"word":"Complex","pos":"adj.","ja":"複雑な","def":"…"}, …]}` を返す(`state`・`cue` は増やさない)。枚数は `defs.study_cards`(5)。
  - カードはその部屋の単語帳(`settings.options` の `deck`)から。単語クイズ以外・帳が無いときは `"cards":[]`。`def` は定義文(無い語は空文字)。同じ要求の中で語は重ならない。要求のたびに選びが変わる
  - **答えを漏らさない**: 進行中(`playing`)の全試合の「いま出題中の語」(同じ見出しの別語義も)を除いて選ぶ。小さな帳でそれだと枚数が足りないときは、要求した人が選手の試合の語だけ除く。通信待ち(相手の切断で試合が止まっている間)も、止まっている問題の語は出ない
  - 画面側(GameDef の任意の `idle`): `idle.mount(el, ctx)` → `{ update(st), destroy() }`、`ctx = { send(data), on(type, fn), st() }`。単語クイズは `web/games/wordquiz_study.js`(タップで語⇄意味・「次へ」・同じ語が続かない・先読みが `ttlMs` を過ぎたら捨てて取り直す)。`idle` を持たないゲームは枠に何も出ない

#### `cue`(演出のきっかけ。`seq` は部屋の通し番号。画面が見逃しても `state` で表は必ず合う)

```jsonc
{"t":"cue","seq":13,"type":"draw","at":1766450000000,"order":["p3",null,"p5","p2"]}
   // 組み合わせ決定。order は1回戦の枠を表の上から並べた pid(不在=不戦は null)。2試合で4要素
{"t":"cue","seq":14,"type":"bye","at":…,"match":"r0m0","pid":"p3"}                 // 不戦勝で進む(抽選の直後に人数分)
{"t":"cue","seq":15,"type":"roundStart","at":…,"round":0,"name":"準々決勝"}
{"t":"cue","seq":16,"type":"matchStart","at":…,"match":"r0m1","a":"p5","b":"p2"}
{"t":"cue","seq":17,"type":"reveal","at":…,"match":"r0m1","n":1,"hands":["rock","paper"],"result":"b","auto":[false,false]}
{"t":"cue","seq":18,"type":"matchEnd","at":…,"match":"r0m1","winner":"p2","loser":"p5","reason":"played"}
{"t":"cue","seq":19,"type":"advance","at":…,"match":"r0m1","pid":"p2","to":"r1m0","side":0}   // 勝者が次の枠へ。決勝では出ない
{"t":"cue","seq":30,"type":"champion","at":…,"pid":"p2"}
{"t":"cue","seq":20,"type":"away","at":…,"match":"r0m1","pid":"p5"}     // 切断で試合が止まった
{"t":"cue","seq":21,"type":"back","at":…,"match":"r0m1","pid":"p5"}     // 戻って再開した
{"t":"cue","seq":22,"type":"forfeit","at":…,"match":"r0m1","pid":"p5"}  // おまかせ連続超過・切断のまま時間切れで不戦敗(matchEnd も続く)
```

1回の変化で出る順(例): 勝負が決まる → `reveal`(公開の瞬間) …公開の間 `reveal_hold`(約2.6秒)をはさんで… → `matchEnd` → `advance`(最終戦なら `champion`)。ラウンドの最後の試合が終わると、約3.8秒後に次の `roundStart` と各試合の `matchStart`。

## 観戦者・敗退者

全員が同じ表全体を受け取る。違いは `you.role` と、`match.game` の `side` / `mine`(選手でなければ null)だけ。後出しできないよう、公開前は誰の `hands` も null。
