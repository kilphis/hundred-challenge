# day90 追加設計書: 単語クイズを第3の対戦ゲームにする

材料: `design.md` 第6節(差し替え口の契約)・`design_make10.md`(第2のゲームの足し方)・`PROTOCOL.md`・`src/` と `web/` の実物(行番号は書いた時点)。
別セッションが同時に make10 の場面(魔法使い)を作り変えている。ここでは make10 の既存ファイルに手を入れない。**足す形**で書く。
単語データは著作物なので `data/`(`.gitignore` 済み)の中だけ。この設計書にも原文の引用は書かない(語数・形式だけ)。

## 1. 一言で・遊びの感じ

友達と1対1の**単語早押し**。同じ問題・同じ4択が2人に同時に出て、**先に正解を押した方が1点**、3点先取で勝ち。スマホの縦画面で、片手の親指だけで遊べる。
熱の出しどころ(わちゃわちゃ): ①相手の「考え中 / お手つき!」が見える ②先に取られた悔しさ(「あー、先に取られた」)と正解までの秒数 ③マッチポイントの表示 ④同じ部屋の他の試合も表の上で動いている。
勝負は単語の知識と反射神経。作るのは「問題の出し方」と「早押しの判定」だけで、勝ち上がり・切断・観戦は既存の仕組みに乗る。

## 2. データ(単語帳)

素材は授業の単語帳 PDF(40ページ)。抽出は `data/extract_unit6_1.py`(標準ライブラリだけ。`pdftotext` が要る)。別の PDF にも使い回せる。

```
uv run --no-project data/extract_unit6_1.py <pdf> data/<名前>.json   # 取れた語・欠けを標準エラーに出す
```

| 項目 | 結果 |
|---|---|
| ページ | 40。1ページ目は表紙。2〜40 は **1ページ=1語のカード**で、同じカードが3面付けで3回続く(13語×3=39) |
| 語数 | **13語**。品詞は名詞6・動詞4(句動詞2を含む)・形容詞2・前置詞1 |
| 画像だけのページ | **無い**(全ページに本文あり。OCR 不要) |
| 欠け | 発音記号 `ipa` が2語で空(`Make sense`・`Rely on`。3コピーとも無い)。品詞・定義・日本語の欠けは0 |
| 表記ゆれ | `(prep.)`/`(prep)`、`(phr.v.)`/`(v.phr.)` はコピー間で揺れていた → 3コピーの**多数決**で1つにし、品詞は `prep.` `v.phr.` の形にそろえた。`~`(ASCII)は `〜` にそろえた。発音記号もコピーによって抜けるので、多数決で埋まる |
| 折れ行 | 定義は行ごとに折れる → **空白でつなぐ**。日本語は折れても文が続く(「作動\|する」) → **空白なしでつなぐ**。最長は定義130字・日本語16字 |
| 見出しが同じ語 | `Function` が名詞と動詞の2枚 → `id` は `function-noun` / `function-verb`(同じ見出しは品詞を付けて区別。他は小文字のつづり) |
| `ja` が複数 | 13語中8語(「効率的な、能率的な」)。**`ja` は全文を選択肢の表記に使う**。`ja_list`(「、」で分割。全角かっこ内は分けない)は紛らわしさの判定にだけ使う |
| 原本の癖 | `Complex` の発音記号は `ˈkəmˈpleks`(強勢が2つ)。**原本のまま**にした |

`data/unit6_1.json` の形(1語。`pos_group` と `ja_list` は抽出が足した判定用の欄):

```jsonc
{ "id":"efficient", "word":"Efficient", "pos":"adj.", "pos_group":"adj", "ipa":"…",
  "def_en":"…", "ja":"効率的な、能率的な", "ja_list":["効率的な","能率的な"] }
// pos_group: noun | verb | adj | adv | prep | phrase。n./v. のような兼用は先頭を採る
```

**単語帳の登録簿** `data/decks.json`(作成済み): `[{"id":"unit6_1","title":"Unit 6-1 The Lazy Brain","file":"unit6_1.json"}]`。別の単元は JSON を `data/` に置き、ここに1行足すだけ(サーバー再起動で反映)。
**Unit 6-2 を足した(2026-12-23、ユーザー要望)**: `uv run --no-project data/extract_unit6_1.py "<6-2 の PDF>" data/unit6_2.json` で**スクリプトを直さずに取れた**(46ページ=表紙1+15語×3。15語・欠けは発音記号2語だけ・取り損ねたページ0。6-1 を同じスクリプトで再生成して出力が1バイトも変わらないことも確認)。登録簿に `unit6_2` を1行足しただけでロビーの単語帳に出た。さらに**合わせた帳** `unit6_all`(`"files": ["unit6_1.json","unit6_2.json"]` と複数ファイルを書く形。28語)を足した: 語数が増えて同じ問題の重なりが減る(袋が 84問になる)。誤答は常に**選んだ帳の中**から作る(合わせた帳では合わせた全体から。語の id が重なれば連番で区別)。単元ごとの帳(6-1・6-2)は残してあるので、ホストは「単元だけ」か「まとめて」を `setopt` で選べる。

**Unit 7-1 を足した(2026-12-23、管制塔の依頼)**: 58ページ=表紙1+19項目×3(17語。**Commit と Launch は語義が2つ**で別項目)。取れない項目は0、取り損ねたページ0。抽出スクリプトは3点だけ広げた(6-1・6-2 を再生成して出力が変わらないことを確認): ①見出しの品詞が `(n.)(v.)` と並ぶ形、②同じ見出し・品詞でも**訳が違えば別の語義**(id は `commit`・`commit-2`)、③日本語訳の `(名)`/`(動)` 札は区切りにして `ja_list` から外す。資料の誤記(動詞の Commit が `(n.)`)はスクリプトの `POS_FIX` で直した。登録簿に `unit7_1` と、6-1+6-2+7-1 の合わせた帳 `unit_all` を足した(7-2 が来たら1行足すだけ)。
サーバーは起動時に全部読み、読めない・語が `wq_min_words` 未満の帳は**名前つきでログに出して飛ばす**。さらに**組み込みの練習帳**(自作の約12語。名詞・動詞・形容詞を混ぜる)を必ず末尾に足す。`data/` が無い clone でも遊べて、テストと偽サーバーも著作物に依存しないため。
`data/` は `.gitignore` なので抽出スクリプトと `decks.json` も commit されない(未決 9)。web/ は公開 Pages なので**単語帳を web/ に置かない**。

## 3. 問題の形式と1問の進み方

| 形式 `form` | 出題(`prompt` / `hint`) | 選択肢 | 性格 |
|---|---|---|---|
| `en2ja` | `Complex` / `(adj.) ˈkəmˈpleks` | 日本語4つ | 速い。基本 |
| `ja2en` | `複雑な` / `(adj.)` | 英単語4つ | 速い。見た目で当てにくい |
| `def2en` | 英語の定義(答えの語は `＿＿` に伏せる) / `(adj.)` | 英単語4つ | 読むので遅い。語を使う力 |
| つづりを打つ | ― | ― | **今日はやらない**(スマホの変換・打ち間違いが勝敗を決める。早押しに向かない) |

推奨: 3形式を混ぜる(`defs.wq_forms`)。13語×3形式=**39問**が出題の種(使える組)。`def_en` が空の語は `def2en` から外す。

**1問の進み方**(早押し。2人に**同じ問題・同じ選択肢の並び**。単語クイズに覗き見の旨味は無いので別々にしない):
0. **出題形式の予告帯**(ユーザー決定 2026-12-23): 問題の最初に、画面中央へ大きな帯で形式を告げる(英→和「意味を選べ!」・和→英「英単語を選べ!」・定義→英「定義から単語を答えよ!」・つづり打ちが入れば「つづりを答えよ!」)。帯は `wq_intro_ms`(1.6 秒)で消え、その間は両者とも押せない。問題文と4択は帯が消えてから出る
1. 問題が出る。制限 `wq_move_ms`(12 秒)は**帯が消えてから**数える(`startAt = 出題時刻 + wq_intro_ms`、`deadlineAt = startAt + wq_move_ms`)。選択肢は1タップで確定(取り消し・決定ボタンは無し。速さが命)
2. **先に正解を押した方が1点**(サーバーが `in` を処理した順。同時に届けば先着)。押した瞬間に公開: 正解を緑、取った側の名前と**かかった秒数**、正解の語の全情報(語・品詞・発音・日本語)を `wq_reveal_hold_ms`(2 秒)見せる
3. **お手つき**(不正解を押す): その問題は**自分だけロック**(相手はまだ押せる)。1問につき押せるのは1回。相手が正解すれば相手の1点
4. **両者お手つき**、または時間切れ: 点なし。答えを見せて**新しい問題**に替える(`n` が増える。じゃんけんのあいこ、メイクテンの時間切れに相当)
5. 3点先取(`wq_need`)で試合終了。**結果は必ず a か b**: 先取り制なので同点のまま終わらない(2-2 の次の1問が実質サドンデス)。例外は「点なし」が `wq_void_cap`(3)回**連続**した場合(両方放置など)で、サーバー乱数のコイン(`reason=coin`)

**誤答の選択肢の作り方**(`quiz.distractors`。純関数・seed つき)。答えの語を除く候補から3つ:
1. 除外(紛らわしい・ヒントになる): ①見出しが同じ(`Function` の名詞と動詞) ②`ja_list` の要素が互いの部分文字列(`証明` と `証明する`、`効率` と `効率的な`) ③片方の語(4字以上)が他方の定義文に出てくる(`Subject` の定義に `experiment`) ④選択肢の表記が重複する
2. 残りから**同じ `pos_group` を優先**して3つ(足りなければ他の品詞から)。13語の帳では、候補はどの語でも11〜12語ある(同品詞は 0〜5)。除外で3つ未満になったら、①②③の順に緩める
3. 4つを `rng.shuffle`。正解の位置は `answer`(サーバー内だけ)

**同じ大会内で同じ問題を重ねない工夫**(部屋に出題の履歴を持たない。`flow` の変更を最小にするため):
- 大会(`draw`)ごとに `tseed` を決め、全問 `pairs(deck, forms)` を `rng.shuffle(.., tseed)` した**袋**にする
- 試合は通し番号 `slot`(不戦でない試合の、ラウンド順の番号)を持ち、袋の `slot × (2×need−1)` 番目から**回して**読む。1試合の最大問題数(2×3−1=5)ずつ別の窓になるので、13語・3形式(39問)なら 7試合(8人の大会)までほぼ重ならない(同じ語を飛ばす分と点なしの追加問題で、窓が少しはみ出すことはある)。16人(15試合)や2形式(26問)では後半で重なる(許容。帳が小さいため)
- 1試合の中では、**同じ語を2回出さない**(`ja2en` のすぐあとに同じ語の `en2ja` が出ると答えが分かるので、袋を読むとき既出の語は飛ばす。語数が足りなければリセット)
- 完全に避けたいときは、部屋に「出題済み」を持つ案(未決 10)

## 4. 勝敗とトーナメント向けの規則

| 項目 | 決め(値は `defs`) |
|---|---|
| 本数 | `wq_need = 3`(3問先取) |
| 制限時間 | 形式ごと: 定義→英 `wq_move_def_ms = 20_000`、和→英・英→和 `wq_move_ms = 12_000`(帯のあとから数える)。切れたら点なしで次の問題。ボットの間合いも定義→英は `wq_bot_def_min_ms`〜`wq_bot_def_max_ms`(4〜14 秒) |
| お手つき | その問題だけ自分をロック。連打で当てられない |
| 点なしの連続 | `wq_void_cap = 3` 連続でコイン(結果は a か b。`reason=coin`) |
| 切断 | 既存の 5.3 のまま。`pause` で締切を止め、ボットの基準時刻も同じだけずらす |
| 放置 | 1人が答えない → 相手が取り続けて早く終わる。両者放置 → 点なしが続いてコイン。専用の不戦敗は作らない |
| 語が足りない | 袋が尽きたら先頭に戻る(重複は許容)。帳が `wq_min_words`(6)語未満なら選択肢に出さない(ログに理由) |
| `reason` | 既存の語(`played` `coin` `forfeit` `host`)。足さない |

## 5. 差し替え口への当てはめ

`rps.gleam`・`make10.gleam` と同じ形の関数を `wordquiz.gleam` が持つ(契約は `design.md` 6.1)。

| 契約 | 単語クイズ |
|---|---|
| `init(ctx)` | `ctx.opts["deck"]` の帳・`ctx.tseed`・`ctx.slot` から、この試合の袋の窓と最初の問題を作る。State を返す(下) |
| `input(s, side, data, now)` | `{"op":"pick","n":1,"i":2}` だけ。`Playing` かつ `n` が一致・`paused` でない・自分がロックされていない・`0<=i<4` のとき受理。正解なら `resolve`、不正解なら自分をロック(両者ロックなら `void`)。**それ以外は黙って無視** |
| `tick(s, now)` | `Playing` で締切 → `void`(点なし)。`Reveal` で保持時間が過ぎたら、決着済みなら `Outcome`、未決なら次の問題 |
| `view(s, side \| spec)` | 下の形。**`answer` と `word` は `Reveal` のときだけ**。`mine`(自分が押した番号)は本人だけ |
| `pause(s, on, now)` | `rps.pause` と同じ(残りを保存、再開で `until` と `started` をずらす) |
| `bot_move(s, side, now)` | 確率 `wq_bot_acc_pct`(70)で正解、外れたら誤答を1つ押す(人と同じ `accept` を通す) |
| `log(s)` | 終局後の履歴。要素は下 |

**State**: `phase(Playing|Reveal)`・`n`・`need`・`move_ms`・`deck`・`rest`(これから読む袋の窓)・`used`(この試合で出した語)・`q`(いまの問題: 語・形式・prompt・hint・choices・`answer`)・`foul:#(Bool,Bool)`・`mine:#(Option(Int),Option(Int))`・`wins`・`voids`・`until`・`paused`・`remaining`・`paused_at`・`started`・`shown`・`decided`・`log`・`rng`。

**`PROTOCOL.md` に足す節**(make10 の節のあと、`#### cue` の前。そのまま転記してよい):

```jsonc
// 単語クイズの match.game(settings.game = "wordquiz")
{ "game":"wordquiz", "n":1,                 // n = 何問目か(点なしで問題が替わると増える)
  "status":"playing",                       // playing | revealing(公開中・まだ続く) | done(公開中・これで決着)
  "side":"a",                               // 自分の側。選手でなければ null
  "form":"en2ja",                           // en2ja | ja2en | def2en
  "prompt":"Complex", "hint":"(adj.) ˈkəmˈpleks",
  "choices":["複雑な","効率","実験","機能、働き"],   // 2人とも同じ並び。観戦者にも同じ
  "mine":null,                              // 自分がお手つきで押した番号。本人だけ(他は null)
  "foul":[false,true],                      // お手つきでロック中 [a,b]。何を押したかは出ない
  "answer":null, "word":null,               // 公開後だけ: 正解の番号 / {"word","pos","ipa","ja","def"}
  "result":null, "ms":null,                 // 公開後 "a"|"b"|"timeout"(点なし)と、取った側のかかった ms
  "wins":[1,0], "need":3, "voids":0,
  "totalMs":12000, "deadlineAt":1766450012000, "remainMs":0, "paused":false }
```
- `in` の `data`: `{"op":"pick","i":2}`。`n` は画面(`createGameSlot`)が付ける。**選択肢の文字でなく番号を送る**
- cue: 既存の `reveal` を使い回す(新しい型は足さない): `{"type":"reveal","match":"r0m1","n":1,"game":"wordquiz","result":"a","answer":0,"word":"Complex"}`。`result` が `timeout` のときは警告音(`cue_scenes.js` の既存の分岐がそのまま効く)
- `log` の要素: `{"n":1,"form":"en2ja","word":"Complex","pos":"adj.","ja":"複雑な","result":"a","ms":2410,"foul":[false,true]}`
- `settings`: `need`・`moveSec` は選ばれたゲームの値(3 と 12)。**新**: `settings.options = [{"key":"deck","value":"unit6_1","choices":[{"id":"unit6_1","label":"Unit 6-1 The Lazy Brain(13語)"}]}]`。選べる設定の無いゲームは `[]`
- `host` の新しい操作 `setopt`(ロビーだけ): `{"t":"host","op":"setopt","key":"deck","action":"unit6_1"}`。エラーは `bad_input`(知らない key・値)・`not_in_lobby`

## 6. ゲームと単語帳の選び方

- ゲーム: `setgame`(`design_make10.md` 第6章。実装済み)。画面のゲームのボタンは `web/games/index.js` の登録簿から自動で増える(ボタンのために `lobby.js` を変える必要は無い)。
- 単語帳: **ロビーでホストが選ぶ**(`setopt`)。持ち場は `Room.opts: Dict(String,String)`(`deck` → 帳の id)。`settings.options` で全員に見える。「もう一度」で変わらず残る。組み合わせを決めたあとは変えられない。
- なぜ `settings.deck` 専用の欄にしないか: 次のゲームが別の設定(難しさなど)を欲しがったとき、`Room`・`proto`・`view`・`lobby` を**また**触ることになるため。`options` を汎用の口にして、ゲームごとの中身は `games.options(id, opts)` だけが返す。
- 画面: `lobby.js` に「`settings.options` の各項目をボタンの列にする」を1回だけ足す(選んだものを `on`)。

## 7. サーバー実装(Gleam)

`gleam_json 3.1`・`simplifile 2.7`・`gleam_stdlib` は `gleam.toml` に既にある。**依存は足さない**。1ファイル約300行以内。数値は `defs`。

| ファイル | 中身 | 目安 |
|---|---|---|
| `src/deck.gleam`(新) | `Word`・`Deck`、`parse(text)->Result(Deck,String)`(必須欄の欠け・語数の検査)、`load_dir(dir)`(`decks.json` と各帳を読む)、`sample()`(組み込み)、`install`/`all`/`find`(`persistent_term` に置く。`@external(erlang,"persistent_term",…)` で足りる) | 130 |
| `src/quiz.gleam`(新) | `Form`・`Question`・`pairs`・`bag`・`window`・`distractors`・`make`(第3章。純関数) | 150 |
| `src/wordquiz.gleam`(新) | `State` と契約の関数。ボットの計画 `bot_plan(s, side)`(`games.gleam` に書かず、ここに置く) | 280 |
| `src/wordquiz_view.gleam`(新) | `view`・`log_json`(第5章の形) | 90 |
| `src/minigame.gleam` | `Ctx(seed, now, tseed, slot, opts)`・`Opt`・`Choice` を足す。共通の小物 `get`/`put`/`nothing`/`int_max0` も足し、wordquiz はそれを使う(rps・make10 の同じ複製は今は触らない) | +25 |
| `src/games.gleam` | `WordquizGame` の1行 + 各 `case` に1行(第9章の表)。`init(id, ctx)` に変える。`options(id, opts)`・`opt_ok(id, key, value)` を足す | +40 |
| `src/room.gleam` | `opts`・`tseed` の2欄 | +4 |
| `src/flow.gleam` | `draw` で `tseed` を決める。`start_round` で `Ctx` を作る(`slot` = その試合より前の、不戦でない試合の数)。`set_opt` | +25 |
| `src/view.gleam`(112-118) | `settings.options` | +14 |
| `src/proto.gleam`・`src/room_actor.gleam` | `Host` に `key` 欄。`"setopt"` の分岐(`on_host` の引数に `key` を足す) | +10 |
| `src/tournament.gleam` | 起動時に `deck.load_dir(env DECK_DIR 既定 "data")` | +3 |
| `src/defs.gleam` | 下の定数 | +22 |

```gleam
// defs.gleam に足す
pub const wq_need = 3
pub const wq_move_ms = 12_000
pub const wq_reveal_hold_ms = 2_000
pub const wq_void_cap = 3          // 点なしが連続したらコイン
pub const wq_choices = 4
pub const wq_forms = ["en2ja", "ja2en", "def2en"]
pub const wq_min_words = 6
pub const wq_bot_min_ms = 2_500    // ボットが答えるまでの幅
pub const wq_bot_max_ms = 9_000
pub const wq_bot_acc_pct = 70
// minigame.gleam に足す
pub type Ctx { Ctx(seed: Int, now: Int, tseed: Int, slot: Int, opts: Dict(String, String)) }
pub type Choice { Choice(id: String, label: String) }
pub type Opt { Opt(key: String, value: String, choices: List(Choice)) }
```

- **ボット**: `games.bot_wait` は `wordquiz.bot_plan(s, side)` を呼ぶだけ(`rps`・`make10` は計画を `games.gleam` に直書きしているが、それは真似しない)。`BotPlan(started, n, wq_bot_min_ms, wq_bot_max_ms, 0, 1)`。ボットが誤答してロックされたら `Error` を返す(もう動かない)。`clock.gleam` は変えない。
- **決定の順**: `accept` → 正解なら `resolve(side)`: `phase=Reveal`・`until=now+wq_reveal_hold_ms`・`wins` 加算・`voids=0`・`shown`・`ms=now-started`、`need` に達したら `decided=Some(Outcome(side,"played",wins))`、cue `reveal`。誤答は `foul` と `mine` を更新、両者ロックなら `void`。`void` は `voids+1`、`wq_void_cap` に達したらコイン。
- 乱数は `rng` だけ(同じ seed で同じ問題・同じ誤答・同じ並び)。

## 8. 画面実装

| ファイル | 中身 |
|---|---|
| `web/games/wordquiz.js`(新) | GameView `{mount, update, unmount}` と `normalize`(約 200 行) |
| `web/style_wordquiz.css`(新) | `.wq-*`。`index.html` と `mock.html` に `<link>` を1行ずつ(make10 と同じ) |
| `web/games/index.js` | `wordquiz: { name:"単語クイズ", create, normalize, ruleText, logLine }`(+8行) |
| `web/defs.js` | `D.wordquiz`(`warnMs`・文言。**規則の値は持たない**: `need` `totalMs` は view から読む) |
| `web/screens/lobby.js` | `settings.options` のボタン列(第6章。初回だけ) |
| `web/mock_wordquiz.js`(新)+`web/mock_net.js` | 偽サーバー(下)。**帳は自作の12語を JS に埋める**(著作物を web/ に置かない) |

**画面(スマホ縦、幅 360 で成立)** 上から: ①制限時間のバー(`rps-bar` と同じ作り。`totalMs`・`deadlineAt` は view から) ②相手の名札 + 点(★★☆)+状態(「考え中…」「お手つき!」) ③**問題カード**(`prompt` 大きく、`hint` 小さく。`def2en` は長いので 2〜4 行) ④**4択ボタン**(縦に4つ、各 56px 以上・全幅・最大2行・間隔 10px。親指で押せる位置) ⑤自分の名札と点。観戦者は選択肢を押せない。`touch-action: manipulation`・`user-select: none`。明るい配色(`style.css` の `--bg2` `--accent` `--good` `--bad`)。`html.calm` のときは動きを切る。
**押したとき**: 押した瞬間に手元で色を付け(楽観表示)、`ctx.send({op:"pick", i})`。サーバーの view が `revealing|done` なら公開: 正解を緑・自分の誤答を赤、「◯◯ が先に正解! 2.4秒」「あー、先に取られた」、`word` の全情報(語・品詞・発音・日本語)。お手つきなら自分の選択肢が赤で固まり、「お手つき! 相手の答えを待っています」。`mine` から再接続でも赤を戻す。
**演出(軽く)**: 取った側の名札がぽんと弾む・`sfx.play("reveal")`・`sfx.buzz`。時間切れは `warn`(cue の既存分岐)。残り `warnMs` 未満でバーが赤く `warn` 音。**マッチポイント**(どちらかが `need-1`)は名札の横に「あと1点!」。
**偽サーバー**: `createMockWordquiz(env)` が `{start, arm, view, input}` を返す(`mock_make10.js` と同じ口)。ボットは `D.wordquiz.mock` の時間で、一定の確率で正解。`mock_net.js` には今 make10 の分岐が 9 か所ある(第9章)。三つ目で `is10()` を増やすと 18 か所になるので、**`const mocks = {make10: mk, wordquiz: mw}` の表と `mockOf()` に置き換え**、以後は1行で足せる形にする(make10 の担当と衝突しないよう、置き換えは最後に1回だけ・差分を小さく)。`?game=wordquiz` で始められる。

## 9. 新しいゲームを足すために触るファイル(事実)

`grep -ci 'make10\|m10'`(メイクテンの語が出る回数)と `rps\|rock\|hand` の回数から、**ゲーム固有の知識が共通ファイルに入り込んでいる所**:

| ファイル | rps / make10 の回数 | いまの足し方 | 単語クイズでは |
|---|---|---|---|
| `src/games.gleam` | 16 / 20 | **13 か所**に `case`(型 L15・`ids` L21・`need_of` L24・`move_ms_of` L31・`init` L43・`wrap` L50-56・`input` L58・`tick` L65・`pause` L72・`view` L79・`bot_move` L87・`bot_wait` L95・`log` L117)。`bot_wait`(L95-115)は両ゲームの内部の型を直に読む | 同じ13か所に1行ずつ +`options`/`opt_ok`。`bot_wait` は `wordquiz.bot_plan` に委ねて**1行** |
| `src/rps.gleam`・`src/make10.gleam` | ― | `get`/`put`/`nothing`/`stale`/`int_max0`/`pause` が**ほぼ同じ文面で2つ**ある | 3つ目を作らず `minigame` の共通の小物を使う |
| `src/defs.gleam` | 0 / 17 | ゲームごとの定数が同じ1枚に並ぶ(`m10_*` 17個) | `wq_*` を足す(+10個) |
| `src/flow.gleam` L94 | 0 / 0 | `games.init(id, seed, now)`。**ゲーム固有の設定(単語帳)や大会の情報を渡す口が無い** | 口を作る(`Ctx`)。**初めて設定が要る**ので初回だけ共通を触る |
| `src/room.gleam`・`view.gleam`・`proto.gleam`・`room_actor.gleam` | 0 / 0 | 設定は `game_id` だけ | `opts`・`options`・`key`・`setopt`(初回だけ。次のゲームの設定は `games.options` だけで足りる) |
| `web/mock_net.js` | 13 / 6 | `is10()` で分岐、**9 か所**(L22・38・39・44・68・74・119・154・161)。`["rps","make10"]` が L161 に直書き | 分岐を表に置き換えて、以後は1行 |
| `tools/sim.mjs` | 8 / 12 | `onMake10` と `game==='make10'` の分岐が約5か所 | 人間役と検査を `tools/sim_wordquiz.mjs` に分け、`sim.mjs` は `--game` で読み込む(+8行) |
| `web/games/index.js` | 6 / 3 | 登録簿に1項目 | 1項目(+8行) |
| `web/defs.js` | 3 / 2 | ゲームごとの `D.<id>`。**サーバーと同じ値を手で二重に持つ**(`D.make10` の「サーバーと同じ」) | 値は view から読み、二重にしない |
| `web/index.html`・`mock.html` | 0 / 1 | 各 css の `<link>` を1行ずつ | 1行ずつ(+2) |
| `PROTOCOL.md` | 8 / 5 | ゲームごとの節 | 節を1つ |
| `test/flow_test.gleam` | 5 / 11 | ボットの優勝テストを1つ | 1つ |

**触らなくて済むもの**(差し替え口が効いている所): `web/screens/match_pane.js`・`result_pane.js`・`watch_pane.js`(`gameOf(id)` と `createGameSlot` が共通)、`lobby.js` のゲームのボタンと規則の文(登録簿から自動)、`cue_scenes.js`・`bracket_*`(`reveal` cue を使い回す)、`clock.gleam`・`bracket.gleam`・`room_actor.gleam` の進行(`BotPlan` と `Step` が共通)。
**結論**: 画面側は「登録簿に1項目 + 自分のファイル」でほぼ足せる。サーバー側は `games.gleam` の13か所への1行が毎回要る(機械的)。単語クイズは「設定を渡す口」を初めて要求するので、初回だけ共通ファイルが増え、**4つ目からは `games.gleam`・`defs.gleam`・自分のファイル・登録簿・`PROTOCOL.md` で済む**見込み。

## 10. テスト(確かめは短く)

| 何を | どこで | 中身 |
|---|---|---|
| 帳の読み込み | `test/wordquiz_test.gleam` | 組み込みの練習帳が読める。必須欄(`id` `word` `ja`)の欠け・語数不足は `Error`。`ipa`・`def_en` が空でも読め、`def_en` が空の語は `def2en` の種に入らない |
| 誤答の作り方 | 同 | 全語×全形式で、選択肢が4つで重複なし・正解が1つだけ。除外(同じ見出し・`ja` の包含・定義に出る語)が効く。同品詞が優先される。語が少ない帳でも3つ揃う(緩和)。`def2en` の定義に答えの語が出ない |
| 袋と窓 | 同 | 同じ `tseed` で同じ並び。`slot` が違うと窓が違う。1試合の中で同じ語が出ない。袋の長さ以内なら試合間で重ならない |
| 早押し | 同 | 正解の `pick` で勝者が決まる。**同時**(2つの `in` を続けて処理)では先の方だけが取る。後の `pick` は `Reveal` なので無視。古い `n`・範囲外の `i`・`paused` は無視 |
| お手つき | 同 | 不正解で自分だけロック(相手は押せる)。ロック後の再押しは無視。両者ロックで点なし・`n` が増える |
| 時間切れ・コイン | 同 | 時計を `until` まで進める → 点なしで次の問題。連続 `wq_void_cap` 回でコイン(結果は a か b)。`pause` で `until` が止まる |
| **答えが出ない** | 同 | `Playing` の view(a・b・観戦者)で `answer`・`word`・`result` が null。公開後は出る。`mine` は本人だけ。a と b の `choices` が同じ |
| ボット | `test/flow_test.gleam` に足す | `game_id=wordquiz` の部屋でボットだけ(N=2,3,5,8,16)が優勝まで通る。同じ seed で同じ優勝者。ボットが誤答するとロックされ動かなくなる |
| 既存のゲーム | 既存のテスト | じゃんけん・メイクテンのテストが**緑のまま**(`games.init` の引数を変えた影響) |
| 結合 | `tools/sim.mjs --game wordquiz` | 人間2+ボット2 で優勝まで。検査: `playing` の間 `answer`/`word` が null、観戦に `mine` が無い、全員が同じ優勝者、`--drop 1` の切断復帰 |

実行: サーバーは `gleam test`、結合はそのフォルダで `./run.sh --no-lan --no-tunnel` を起動してから `node tools/sim.mjs --game wordquiz --humans 2 --bots 2`。

## 11. 作る順番

| 段 | 作るもの | 「できた」の確かめ方 |
|---|---|---|
| W1 データ | `deck.gleam`・`quiz.gleam`・`defs` の定数・組み込みの練習帳・`test/wordquiz_test.gleam` の帳と誤答と袋 | `gleam test` が緑。`unit6_1.json`(13語)が読めて、全語×全形式の問題が作れる。抽出スクリプトの再実行で同じ JSON(済) |
| W2 ゲーム | `wordquiz.gleam`・`wordquiz_view.gleam`・`minigame` の `Ctx`・`games`・`room`・`flow`(`tseed`・`Ctx`・`set_opt`)・`view`・`proto`/`room_actor`(`setopt`)・`tournament`(読み込み) | `gleam test`: 早押し・お手つき・時間切れ・pause・答えが出ない・ボットだけの優勝が緑。**既存のテストも緑のまま** |
| W3 画面 | `wordquiz.js`・css・`index.js`・`lobby.js` の options・`mock_wordquiz.js`・`mock_net.js` の表化 | `mock.html?game=wordquiz` で自分が押して勝てる。お手つき・時間切れ・観戦の表示を1回ずつ。360px で押せる(撮影は1ラウンド2枚まで) |
| W4 ボットと結合 | `sim_wordquiz.mjs`・`sim.mjs` の読み込み | `./run.sh` に対し sim が人間2+ボット2 で優勝まで OK。ホストが `setopt` した帳が `settings.options` に出る |
| W5 仕上げ | マッチポイント・音・振動・`logLine`・正解の語の全情報の表示 | 友達と1回遊ぶ。困りごとを `okimochi.md` に書き留める |

## 12. 未決(ユーザーに聞くこと)

ユーザーが答えていなければ、担当は推奨を既定にして進めてよい。チェック済み(`x` を入れる)にしてよいのはユーザーだけ。未確認の既定は未チェックのまま、行末に印を付ける。答えが出たら `defs` と設計書を直してユーザーがチェックする。

- [ ] **問題の形式**: ①英→和・和→英・定義→英の3つを混ぜる ②英→和・和→英だけ(速い) ③つづり打ちも足す。推奨 **①**(13語でも 39問になり重なりにくい。③は変換・誤字が勝敗を決める) ← 既定で進行中(ユーザー未確認)
- [ ] **進め方**: ①早押し(先に正解した方が1点) ②同時に答えて速さと正誤で採点。推奨 **①**(1問ずつ決着してトーナメントの熱が出る。②は待ちが長い) ← 既定で進行中(ユーザー未確認)
- [ ] **先取点**: ①2 ②3 ③5。推奨 **②**(1試合 40〜60 秒。`defs.wq_need`) ← 既定で進行中(ユーザー未確認)
- [ ] **制限時間**: ①8秒 ②12秒 ③20秒。推奨 **②**(定義の形式は読むので8秒は短い) ← 既定で進行中(ユーザー未確認)
- [ ] **お手つきの扱い**: ①その問題だけ自分をロック ②数秒の休みのあと再挑戦 ③相手に1点。推奨 **①**(当てずっぽうの連打を防ぎ、単純) ← 既定で進行中(ユーザー未確認)
- [ ] **点なし(両者お手つき・時間切れ)**: ①新しい問題で続行、3回連続でコイン ②すぐコイン ③そのまま次へ(上限なし)。推奨 **①** ← 既定で進行中(ユーザー未確認)
- [ ] **単語帳の選び方**: ①ロビーでホストが選ぶ(`setopt`) ②参加者の多数決 ③全部の帳を混ぜる。推奨 **①**(今は1帳。混ぜると誤答が別単元の語になる) ← 既定で進行中(ユーザー未確認)
- [ ] **誤タップ対策**: ①1タップで確定(速さ優先) ②押したあと「これでOK?」 ③長押し。推奨 **①**(お手つきは自分だけのロックで済む。②③は早押しを殺す) ← 既定で進行中(ユーザー未確認)
- [ ] **`data/` の扱い**: `.gitignore` が `data/` ごと除外のため、抽出スクリプトと `decks.json` も commit されない。①そのまま(手元だけ) ②`data/*` に直して `!data/*.py` と `!data/decks.json` だけ追跡する(単語の JSON は除外のまま)。推奨 **②**(スクリプトは著作物でなく、別の PDF にも使い回すため。`.gitignore` の編集は設計担当の範囲外なので、決まったら実装担当が直す) ← 既定で進行中(ユーザー未確認)
- [ ] **同じ問題の重なり**: ①窓方式(部屋に履歴を持たない。小さい帳では後半で重なる) ②部屋に「出題済み」を持ち、尽きるまで絶対に重ねない(`Room` と `flow.finish_match` も変える)。推奨 **①**(今の帳は 39問・8人で足りる。足りなくなったら②) ← 既定で進行中(ユーザー未確認)
- [ ] **形式ごとの制限時間**: 定義→英 20 秒・和→英/英→和 12 秒(全形式 12 秒だと定義文を読む時間が足りないという実感から。値は `defs` の `wq_move_def_ms`・`wq_move_ms`)。画面のバーの全長は view の `totalMs` を優先 ← 既定で進行中(ユーザー未確認)
- [ ] **出題形式を選べる**: ロビーでホストが `form`(混ぜる(既定)/ 英→和 / 和→英 / 定義→英)を `setopt` で選ぶ。帳(`deck`)と同じ口(`settings.options`・「もう一度」でも残る)。**遊べない形式**(その形式の問題が `wq_min_words`=6 本に満たない。定義が無い語ばかりの帳の「定義→英」)は、選択肢に出さず、選択後に帳を替えて使えなくなったら実際の出題は混ぜる ← 既定で進行中(ユーザー未確認)
- [x] **出題形式の予告帯**: 各問題の最初に形式を告げる帯を出す(文言は `web/defs.js` の `D.wordquiz.intro`、長さは `defs.wq_intro_ms`)。帯の間は押せず、制限時間は帯のあとから。cue は足さず、view の `startAt` だけで表す(再接続しても state から出る。`reveal` cue は変えない)。ユーザーの要望(別セッション経由・2026-12-23)
- [ ] **待ち時間の単語学習(波2)**: ロビー・勝ち抜け待機・通信待ちの「ひま」に、枠(`idle_slot`)へ単語カード(語・品詞・訳・定義。タップで語⇄意味、「次へ」)を出す。サーバーは `{"t":"study"}` に**要求した人だけ**へ `cards`(5枚)を返す(`src/study.gleam` の純関数。`proto`・`room_actor` は数行)。答えの保護は、進行中の全試合の出題語を除く(小さな帳は自分の試合の語だけ)。カードの出どころは選んだ単語帳。成績・復習は持たない(§13) ← 既定で進行中(ユーザー未確認)
- [ ] **ボットの強さ**: ①正答率70%・2.5〜9 秒 ②正答率50%・4〜12 秒。推奨 **①**(人間が勝てる速さ。`defs` で変える) ← 既定で進行中(ユーザー未確認)

## 13. やらないこと(今日の範囲外)

音声(発音の読み上げ)/ つづりを打つ形式 / 他の単元の PDF の自動取り込み画面(JSON を置いて `decks.json` に足すだけ)/ アカウント・成績の保存・苦手語の記録 / 間違えた語の復習画面 / 帳を試合ごとに変える / 単語帳の画面側での編集 / 状態の保存・復元 / 本数・制限時間のロビーでの変更(帳の選択だけ)/ 型3(外部ページの埋め込み)/ 既存の rps・make10 の複製(`get`/`put`…)の整理(別担当が触っている間は触らない)。
