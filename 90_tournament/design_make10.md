# day90 追加設計書: メイクテンを第2の対戦ゲームにする

土台は `design.md`(第4.1・5.2・6・9節)と `PROTOCOL.md`。元は day39 の Swift 製メイクテン(`39_make_ten/Sources/MakeTen/`。macOS の SwiftUI で、ブラウザでは動かない)。**規則を Gleam と JS に移植する**(型3の埋め込みは使えない)。
担当(Sonnet)の読み方: 第2章=規則の根拠、第3〜6章=決めたこと、第7・8章=作るファイルと関数、第10章=順番。第11章の未決は、ユーザーが答えていなければ推奨を採用して進める。

## 1. 一言で

各自のスマホに**同じ4つの数**が配られ、先に 10 を作った方がその試合に勝つ。1回戦〜決勝をこれで戦い、勝ち上がる。狙いは友達と遊んだときの「わちゃわちゃ感」(相手の進み具合が見える・早押し・「10!」の瞬間)。

| day39 から持ってくる | day39 から変える |
|---|---|
| 4つの数(1〜9)・四則・分数 `Frac`・「合体」の操作・先に 10 | 相手が CPU → 人間(またはボット)。**同じ問題**を2人に配る(day39 は別々) |
| 解ける問題を出す `newProblem`、答えの例 `solveTen` | HP3 の撃ち合い → 3問先取が既定(`need` で変えられる) |
| 合体の履歴 `history`(戻す・最初から) | 判定はクライアント → **サーバーが合体の記録 `merges` を `Frac` で再生して判定** |
| 3つの入力モードの考え方 | 入力を**順不同の1つ**に統合(第8章)。上級者の演算子・4種のテーマ・魔法使いの絵は持ってこない |

再設計の3点: ①**相手の進み具合**は「合体した回数(0〜3)」だけ見せる(式と途中の数は見せない)、②**スマホのタッチ**(大きい札と演算子ボタン、片手の親指)、③**早押し**(サーバーに先に届いた方が勝ち)。

## 2. メイクテンの規則(day39 の洗い出し)

| 項目 | 規則 | day39 の場所 |
|---|---|---|
| 数 | 1〜9 の整数を4つ。重複あり(各数は独立に一様) | `Logic.swift:105-110` |
| 使い方 | 4つ全部を1回ずつ使う。合体を3回して1枚にする | `MergeView.swift:92-95`、`Hand.swift:127` |
| 演算 | `+ − × ÷` の4つ(通常)。`^ log C P ‖‖ \|−\|` は「上級者」で、**今回は持ってこない** | `Ops.swift:12-16` |
| 数の型 | 分数 `Frac(n,d)`。約分し、分母は正。小数は使わない。**途中で負数・分数になってよい** | `Logic.swift:4-19` |
| ゼロ割 | 合体できない(「その組み合わせは計算できません」) | `Logic.swift:17`、`MergeView.swift:88-90` |
| 合体 | 数・演算子・数 の順に選ぶ → 2枚が消え、結果が**末尾に1枚**。「1つ戻す」は履歴を1つ戻し、「最初から」は全部戻す | `MergeView.swift:84-109` |
| 勝ち | 最後の1枚が `Frac(10)` と完全に等しい。違えば「最後は x でした」で続行(戻せる) | `MergeView.swift:95-98` |
| 問題 | 乱択して `canMakeTen`(総当たり)が真になるまで繰り返す=**解けることの保証** | `Logic.swift:64-79,105` |
| 答えの例 | `solveTen`: 最初に見つかった式を `(a + b)` の形で返し、最外のかっこだけ外す | `Logic.swift:82-99` |
| 対戦 | 先に 10 を作った側の 10 が相手に飛び、相手の HP が1減る。確定の瞬間に入力停止。同時は `score()` の `guard phase == .playing` で**先に呼ばれた方** | `DuelGame.swift:63-77` |
| 時間 | CPU が 14〜28 秒(上級者は1.5倍)。練習は 30 秒 | `DuelGame.swift:5`、`Logic.swift:102` |
| ポーランド記法 | **規則ではなく入力のしかた**。prefix=演算子→数→数、postfix=数 数 演算子(`stack`)。かっこを意識しないための入力。結果の式は同じ | `Logic.swift:22-62`、`Hand.swift:105-148` |

実測(JS で全数調べた): 順列 6561 通りのうち解けるのは 6189(94.3%)、組(多重集合)は 495 のうち 447。**分数が必要な組は 4 つだけ**(1158・1199・1337・3478。例 `8 ÷ (1 − 1 ÷ 5)`)。探索は葉 9216 個で、JS で1回約 0.4ms。

## 3. トーナメント用の規則決め

| 項目 | 決め |
|---|---|
| 問題 | 試合ごとに seed 乱数で1つ作り、**2人に同じ4つ**。観戦者にも見える(秘密ではない) |
| 1問の勝敗 | 正解の `merges` が**サーバーに先に届いた方**がその問題を取る。サーバーの処理は1本ずつなので同時でも順番が付く。後から届いたものは、公開中(`Reveal`)なので無視 |
| 試合の勝敗 | `need`(既定 3)問先に取った方。結果は必ず a か b |
| 誤答の提出 | 3回合体して 10 でない記録は受理するが勝ちではない(進み具合は 3 のまま)。画面で戻せる |
| あきらめ `pass` | その問題を**自分だけ降りる**(以後その問題の入力を受けない)。両方が `pass` したら、時間切れを待たず即「時間切れ」扱い。試合の棄権ではない(試合の棄権は、切断の不戦敗とホスト裁定のまま) |
| 時間切れ | どちらも解けない: その問題を終え、**答えの例を見せ、問題を替えて続行**(`n` が増える)。連続 `timeout_cap`(既定 2)回でサーバー乱数のコイン(`reason=coin`)。時間切れは本数に数えない(じゃんけんの「あいこ」に相当) |
| 公開 | 解けたら `reveal_hold`(3.5 秒)、勝者の式を全員に見せる。そのあと次の問題か、試合の結果 |
| 切断 | 既存の 5.3 のまま(`pause` で期限を止める)。ボットの基準時刻も同じだけずらす |
| `reason` | 既存の語のまま(`played` `coin` `forfeit` `host`)。足さない |

## 4. 差し替え口への当てはめ

`src/make10.gleam` が `rps.gleam` と同じ形の関数を持つ。`games.gleam` に1行ずつ足す。

| 契約 | メイクテン |
|---|---|
| `init(seed, now)` | `make10_logic.new_problem(seed)` で 4つの数・答え `answer`(`List(Merge)`)・次の seed を得る。`State` を返す(下) |
| `input(s, side, data, now)` | `data` は2種(第5章)。`steps`: 検証して自分の記録を**置き換える**(冪等)。10 になる記録なら `resolve`。`pass`: 降りる。不正・古い `n`・公開中・`paused`・`pass` 済みは**黙って無視** |
| `tick(s, now)` | `Playing` で `now >= until` なら時間切れ。`Reveal` で `now >= until` なら、決着済みなら `Outcome` を返し、未決なら次の問題へ |
| `view(s, side \| spec)` | 第5章の形。**`answer` は `Reveal` のときだけ式の文字列にして出す**(下の表) |
| `pause(s, on, now)` | `remaining` を保存して `until` を止める。再開で `until = now + remaining`、`started` を止まっていた分だけ後ろへずらす(ボットの基準) |
| `bot_move(s, side, now)` | 人と同じ受け口 `accept` を通す。`answer` の先頭から `いまの数+1` 個の合体を送る |
| `log(s)` | 終局後に載る。要素は `{n, nums, result, expr}` |

状態(`make10.State`):
`phase`(`Playing|Reveal`)・`n`・`need`・`move_ms`・`nums`(4つ)・`answer`・`merges: #(List(Merge), List(Merge))`・`passed: #(Bool,Bool)`・`wins`・`timeouts`・`until`・`paused`・`remaining`・`paused_at`・`started`・`shown: Option(Round)`・`decided: Option(Outcome)`・`log`・`rng`。

**`view` が出すもの(受け手ごと)。答えを覗けないことがこの表の核心**:

| 項目 | 本人 | 相手の選手 | 観戦者 | 出る時 |
|---|---|---|---|---|
| `nums` | ○ | ○ | ○ | 常に |
| 自分の合体の記録 `mine` | ○ | ― | ― | 常に(再接続で画面を戻す用) |
| 合体した回数 `progress` `[a,b]` | ○ | ○ | ○ | 常に。**式・途中の数は出さない** |
| `passed` `[a,b]` | ○ | ○ | ○ | 常に |
| 答え・勝者の式 `expr` | ○ | ○ | ○ | `Reveal` のときだけ(勝者の式。時間切れなら答えの例) |

## 5. 型と通信の差分(`PROTOCOL.md` に足す節。そのまま転記してよい)

```jsonc
// メイクテンの match.game(settings.game = "make10")
{ "game":"make10", "n":1,                  // n = 何問目か(時間切れで問題が替わると増える)
  "status":"playing",                      // playing | revealing(公開中・まだ続く) | done(公開中・これで決着)
  "side":"a",                              // 自分の側。選手でなければ null
  "nums":[3,7,1,9],
  "mine":[{"a":0,"o":"+","b":1}],          // 自分の合体の記録。観戦者は null
  "progress":[1,0], "passed":[false,false],
  "result":null, "expr":null,              // 公開後 "a"|"b"|"timeout" と、式(例 "(3 + 7) × 1 × 1")
  "wins":[0,0], "need":1, "timeouts":0,
  "totalMs":45000, "deadlineAt":1766450045000, "remainMs":0, "paused":false }
```

- 合体の1つ `{"a":i,"o":"+","b":j}`: **いまの札の並びの i 番目と j 番目**を `i o j` で合体(a が左)。2枚を除き、結果を末尾に足す(day39 と同じ)。`o` は `"+" "-" "*" "/"`(画面の表示は `+ − × ÷`。`−` は U+2212)。
- `in` の `data`(`n` は `createGameSlot` が付ける): `{"op":"steps","n":1,"steps":[合体,…]}`(0〜3個。全記録を毎回送る)、`{"op":"pass","n":1}`。
- cue: 既存の `reveal` を使い回す: `{"type":"reveal","match":"r0m1","n":1,"game":"make10","result":"a","expr":"…"}`(`result` は `a|b|timeout`)。新しい cue は足さない。既存の `matchEnd` `advance` はそのまま。
- `log` の要素: `{"n":1,"nums":[3,7,1,9],"result":"a","expr":"…"}`。
- `settings`: `need` と `moveSec` は**選ばれたゲームの値**にする(メイクテンなら 3 と 45)。`game` は `"rps"|"make10"`。
- `host` の新しい操作 `setgame`(第6章): `{"t":"host","op":"setgame","action":"make10"}`。エラーは既存の `bad_input`(知らないゲーム)・`not_in_lobby`。
- じゃんけんの形は一切変えない。画面は `settings.game` でゲームを選ぶ(`match_pane.js:18` が既にそうしている)。

## 6. ゲームの選び方

- **名前の注意**: `host` の `rule` は既に「裁定」(`match`+`action`)に使われている。衝突するので、新しい操作は **`setgame`** にする。`proto.gleam` は変えない(ゲーム id は既存の `action` 欄に入れる)。
- サーバー: `flow.set_game(r, id) -> Result(Room, String)`(ロビーだけ。`games.ids` に無い id は `bad_input`、ロビーでなければ `not_in_lobby`)。`room_actor.gleam` の `on_host`(262行付近)に `"setgame"` を1つ足す。`Room.game_id` は既にあり、`flow.start_round` が `games.init(game_id, …)` に渡している。**組み合わせを決めたあとは変えられない**。「もう一度」でロビーに戻れば選び直せる。
- 画面: `web/screens/lobby.js` のホストにだけ、ゲームの2択(`data-a="game" data-g="make10"`)。押すと `app.net.host("setgame", {action: id})`。`.rule` の行は `games[id].ruleText(settings)` で作る(じゃんけん「1本先取 · 制限 12 秒」、メイクテン「4つの数で10 · 3問先取 · 制限 45 秒」)。
- 表示だけだった他の設定(本数・制限時間)は**選べるようにしない**(既定のまま)。

## 7. サーバー実装

ファイル(1ファイル約300行以内。数値は `defs` へ):

| ファイル | 中身 | 目安 |
|---|---|---|
| `src/frac.gleam`(新) | `Frac` と四則 | 70行 |
| `src/make10_logic.gleam`(新) | `Merge`・`replay`・`solve`・`new_problem`・`expr` | 130行 |
| `src/make10.gleam`(新) | `State` と契約の関数 | 230行 |
| `src/make10_view.gleam`(新) | `view`・`log_json` | 70行 |
| `src/games.gleam` | `Make10Game` を足す。`init` は id で分岐(知らない id はじゃんけん=今のまま)。`ids=["rps","make10"]`・`need_of`・`move_ms_of`。`bot_wait` は `BotPlan` を返す | +70行 |
| `src/minigame.gleam` | `BotPlan` を足す | +10行 |
| `src/clock.gleam`(17-21, 31-33) | ボットの待ちをゲームごとの値と段階にする | 数行 |
| `src/view.gleam`(112-118) | `need`・`moveSec` を `games.need_of(game_id)` から | 数行 |
| `src/flow.gleam`・`room_actor.gleam` | `set_game`、`"setgame"` | +20行 |
| `src/defs.gleam` | 下の定数 | +16行 |

```gleam
// frac.gleam。BEAM の Int は桁あふれしない(day39 の limit は要らない)
pub type Frac { Frac(n: Int, d: Int) }              // d > 0、約分済み。0 は Frac(0, 1)
pub fn of_int(n: Int) -> Frac
pub fn apply(a: Frac, op: String, b: Frac) -> Result(Frac, Nil)   // "/" で b が 0 → Error。知らない op → Error
pub fn show(f: Frac) -> String                      // "7" / "7/3"(負は "-7/3")
// make10_logic.gleam
pub type Merge { Merge(a: Int, op: String, b: Int) }   // minigame.Step と名前がぶつかるので Merge
pub fn replay(nums: List(Int), ms: List(Merge)) -> Result(List(Frac), Nil)  // 合体3個まで。a==b・範囲外・ゼロ割は Error
pub fn solve(nums: List(Int)) -> Result(List(Merge), Nil)                   // 早期終了の深さ優先
pub fn new_problem(seed: Int) -> #(List(Int), List(Merge), Int)             // 数・答え・次の seed
pub fn expr(nums: List(Int), ms: List(Merge)) -> String                     // solveTen と同じ: 各結果にかっこ、最外だけ外す。記号は `+ − × ÷`(day39 と同じ)
```

- `frac.gleam` の gcd は自前(再帰5行)。符号は分母に持たせない(`Frac(n, d)` で `d<0` なら両方の符号を反転)。`apply` は Swift の `Frac.init`(`Logic.swift:7-12`)と `divided`(`:17`)を写す。
- `solve` は Swift の `solveTen`(`Logic.swift:82-99`)を移す。**重くない**: 上の実測で葉 9216・JS で約 0.4ms。Gleam はそれより遅いが、`new_problem` の期待試行回数は 1.06 回(6189/6561 が解ける)。S1 のテストで「1000 問作って数秒以内」を確かめる。部屋のアクターを止めないよう、試行は最大 `m10_retry`(100)回で、尽きたら `m10_fallback`(`[1,2,3,4]`)。
- 乱数は `rng.below(s, 9) + 1` を4回。`solve` が `Error` なら同じ流れで引き直す。
- **判定 `accept(s, side, ms, now)`**: `replay(nums, ms)` が `Ok` で合体が3個以下なら `merges[side]` を置き換える。3個で残り1枚が `Frac(10)`(`is_ten`)なら `resolve(Some(side))`。
- `resolve`: `phase=Reveal`、`until = now + m10_reveal_hold_ms`、`wins` 加算、`timeouts=0`、`shown=Round(n, nums, "a"|"b", expr(勝者の記録))`、`need` に達したら `decided=Some(Outcome(side,"played",wins))`、cue `reveal` を返す。
- 時間切れ `timeout_round`: `timeouts+1`。`m10_timeout_cap` に達したら `rng` でコイン(`Outcome(k,"coin",wins)`)。`shown=Round(n, nums, "timeout", expr(answer))`。
- 次の問題へ(`Reveal` が終わり、未決): `n+1`、`new_problem(rng)`、`merges`・`passed` を空に、`until = now + move_ms`、`started = now`。
- **ボット**: `games.bot_wait` は `Ok(BotPlan(started, n, min_ms, max_ms, stage, stages))` を返す。メイクテンは `stages=3`・`stage`=いまの合体数、`min/max` は `defs.m10_bot_*`。`clock.bots` は `now >= started + bot_delay(pid, n, side, min, max) * (stage+1) / stages` で `bot_move` を呼ぶ(じゃんけんは `stages=1` なので動きは変わらない)。これでボットの合体の丸が 1→2→3 と順に点く。ボットは `pass` しない。
- `defs.gleam` に足す定数: `m10_target=10`・`m10_low=1`・`m10_high=9`・`m10_count=4`・`m10_move_ms=45_000`・`m10_need=3`・`m10_timeout_cap=2`・`m10_reveal_hold_ms=3_500`・`m10_bot_min_ms=12_000`・`m10_bot_max_ms=30_000`・`m10_retry=100`。

## 8. 画面実装

| ファイル | 中身 |
|---|---|
| `web/games/make10_logic.js`(新) | 純関数。DOM を知らない。サーバーと**同じ規則**(`frac` `apply` `replay` `isTen` `solve` `expr` `show` `newProblem(rand)` `tapToken`) |
| `web/games/make10.js`(新) | GameView `{mount, update, unmount}`(約 220 行) |
| `web/style_make10.css`(新) | `.m10-*`。`index.html` と `mock.html` に `<link>` を足す |
| `web/games/index.js` | `make10: { name:"メイクテン", create, normalize, ruleText, logLine }`。`rps` にも `ruleText`(`lobby.js:53` の文)と `logLine`(`result_pane.js:24` の手の履歴の行)を足す(**そのまま**移す。出力は変えない) |
| `web/defs.js` | `D.make10`(桁・演算子の表示・`warnMs`・`passConfirmMs`・mock 用の時間)。値は `defs.gleam` と同じものに「サーバーと同じ」とコメント |
| `web/mock_make10.js`(新)+`mock_net.js` | 偽サーバーのメイクテン(下) |
| `web/screens/lobby.js`・`result_pane.js` | ゲーム選び(第6章)、記録の行を `gameOf(id).logLine(r, {a,b})` に |

**入力(順不同)**: 札(数)を2枚と演算子を1つ、**どの順でも**選ぶと合体する。選んだ**数の順**が左右(a が左)。「3 → + → 7」「+ → 3 → 7」「3 → 7 → +」は同じ。day39 の merge・prefix・postfix(`Logic.swift:22-62`)を1つにまとめたもので、小さい画面で順番を覚えさせないため。`tapToken(sel, tok)` が純関数で `{sel, merge|null}` を返す:
- 数をタップ: すでに選んでいれば外す。2枚選び済みなら無視。
- 演算子をタップ: すでに演算子があれば**入れ替える**。
- 数2枚と演算子1つがそろったら合体。ゼロ割などは「その組み合わせは計算できません」を出し、選択を空にする。

**画面(スマホ縦、幅 360 で成立すること)**: 上から
1. 制限時間のバー(`rps-bar` と同じ作り。`totalMs` と `deadlineAt` は view から読む)
2. **相手の進み具合**: 相手の名札(`chip`)+ 丸3つ(合体した回数だけ塗る)+「考え中…」「あきらめた」。丸が増えるたびにぽんと弾み `tick` 音。これが「わちゃわちゃ」の主役
3. 札: 4枚が横並び(合体すると 3→2→1 枚になり、大きくなる)。1枚 64×84px 以上。分数は小さく(`7/3`)。選択中は縁取り。新しい札は「ぽん」と出る
4. 選びかけの式(`3 + ?`)
5. 演算子ボタン4つ(各 56px 以上、横一列)
6. 下段: 「1つ戻す」「最初から」「あきらめる」(1回目で「本当に?」に変わり `passConfirmMs` 以内にもう1度で確定)

タッチ: `touch-action: manipulation`、`user-select: none`。合体で `sfx.buzz(15)`。明るい配色(`style.css` の `--bg2` `--accent` `--good`)。`html.calm`(動きを減らす)のときはアニメーションを切る。

**状態の持ち方**: 画面は `merges`(自分の記録)を持ち、札は `replay(nums, merges)` から作る。合体・戻す・最初から のたびに `ctx.send({op:"steps", steps: merges})`(全記録。冪等)。サーバーを待たずに手元で動く。3回合体して 10 になったら入力を止め「10! 判定中…」を出し、サーバーの view が `revealing` になるまで待つ(先を越されたら「あー、先に取られた」)。`n` が変わったら手元をリセット。マウント直後に手元が空で `v.mine` が空でなければ、`v.mine` から戻す(再接続)。
**公開(`status` が `revealing|done`)**: 勝者側に大きな「10!」。式 `expr` を出し、負けた側は薄く。時間切れは「時間切れ! 答えの一例: …」。day39 の「できた 10 が相手に飛ぶ」は S5 で、CSS の `@keyframes` で簡単に(`bracket_fx.js` は表の SVG(`bv`)の上で動く部品なので、対戦画面の中では使えない。表の上では既存の `reveal` cue が輪を出す)。
**観戦者(`ctx.side === null`)**: 札は押せず、2人の名札と丸と制限時間バーと4つの数を小さく(`.watch-pane` の中。`rps` と同じく操作欄は隠す)。公開時に式。

**mock**(`web/mock_make10.js`): `{ start(m), view(m, side), input(m, side, data), botStep(m, side) }`。view は第5章の形そのまま。問題は `make10_logic.js` の `newProblem` で作り、ボットは `solve` の答えを `D.make10.mock` の時間で段階的に送る。`mock_net.js` は `room.settings.game` で rps と分岐する(`gameView` 40-46、`arm` 67 以降、`sendIn` 145、`host` 151 の `setgame`)。`mock.html?game=make10` で始められる。

## 9. テスト(確かめは短く)

| 何を | どこで | 中身 |
|---|---|---|
| `Frac` | `test/frac_test.gleam` | 約分、負の分母、`0/d`、ゼロ割 `Error`、加減乗除の例 |
| 合体の再生 | `test/make10_test.gleam` | 第2章の例(`3 7 1 1` → 10、`3 3 1 1` の `1÷0` が不正、`1 1 5 8` が分数を通って 10)。a==b・範囲外・4個以上の記録は `Error` |
| 問題 | 同上 | 1000問すべてで `solve` が `Ok` かつ `replay` すると 10。試行上限と `m10_fallback` |
| 判定 | 同上 | 正解→勝者・`Reveal`・`need` に達すれば `Outcome`。同時: 先の入力が勝ち、後は無視。誤答は勝たない。古い `n`・`pass` 済み・`paused` は無視。両者 `pass` で時間切れ |
| 時間切れ | 同上 | 時計を `until` まで進める→問題が替わり `n` が増える。連続 `timeout_cap` 回でコイン(結果は a か b)。`pause` で `until` が止まる |
| **答えが出ない** | 同上 | `Playing` の `state_json`(両選手・観戦者)で `expr` が null、かつ `expr(nums, answer)` の文字列が JSON のどこにも含まれない。`Reveal` では含まれる |
| ボット | `test/flow_test.gleam` に足す | `game_id=make10` の部屋でボットだけ(N=2,3,5,8,16)が優勝まで通る(上限時間は 900_000ms)。同じ seed で同じ優勝者 |
| 規則の一致 | `spec/make10_cases.json`(新。`spec/` はまだ無い)+ Gleam と `web/test/make10_logic.test.mjs` | 10〜12 行の表 `{nums, merges, result: "10"|"7/3"|null}` を**両方のテストが読む**(Gleam と JS の移植のずれを検出) |
| 順不同入力 | `web/test/make10_logic.test.mjs` | `tapToken` の3つの順序、取り消し、演算子の入れ替え、3枚目の無視 |
| 結合 | `tools/sim.mjs --game make10` | 人間2+ボット2 で優勝まで(約1〜2分)。検査: `status=playing` で `expr`・`result` が null、観戦に `mine` が無い、`mine` は自分が送った記録だけ、全員が同じ優勝者、`--drop 1` の切断復帰。人間役は `make10_logic.js` の `solve` を 1〜5 秒後に送る。ホストが先に `setgame` を送る |

実行: サーバーは `gleam test`、画面は `node --test web/test/`、結合はそのフォルダで `./run.sh --no-lan --no-tunnel` を起動してから `node tools/sim.mjs --game make10 --humans 2 --bots 2`。

## 10. 作る順番

| 段 | 作るもの | 「できた」の確かめ方 |
|---|---|---|
| S1 | `frac.gleam`・`make10_logic.gleam`・`defs` の定数・`spec/make10_cases.json` | `gleam test` だけで、`Frac`・再生・問題生成(1000問)・`solve` が緑 |
| S2 | `make10.gleam`・`make10_view.gleam`・`games.gleam`・`flow.set_game`・`"setgame"`・`view.gleam` の settings | `gleam test` で判定・時間切れ・pause・答えが出ない・ボットだけの優勝(`flow_test`)が緑。**じゃんけんの既存テストも緑のまま** |
| S3 | `make10_logic.js`・`make10.js`・css・`games/index.js`・lobby の選択・`mock_make10.js` | `mock.html?game=make10` で、ホスト(自分)が札を選んで合体 → 10 で勝てる。時間切れ・あきらめ・観戦の表示を1回ずつ見る。スマホ幅(360px)で操作できる |
| S4 | `clock.gleam`/`BotPlan`(段階のボット)・`tools/sim.mjs --game make10` | `./run.sh` に対し sim が人間2+ボット2 で優勝まで通り OK。ボットの丸が 1→2→3 と点く |
| S5 | 仕上げ: 「10!」の飛ぶ演出(CSS)・時間切れ音(`reveal` scene で `c.result==="timeout"` なら `warn`)・振動・`result_pane` の記録の見た目 | 友達と1回遊ぶ。出た困りごとを `okimochi.md` に書き留める |

## 11. 未決(ユーザーに聞くこと)

ユーザーが答えていなければ、担当は推奨を既定にして進めてよい。ただし **`- [x]` を付けてよいのはユーザーだけ**(`- [x]` = ユーザーが確認した案)。未確認の既定は `- [ ]` のまま、行末に `← 既定で進行中(ユーザー未確認)` と書く。ユーザーが答えたら `defs` と設計書を直して `- [x]` にする。

- [x] **勝ち方・本数**(→ 第13章で HP 2(2先取)に更新): ①1問勝負 ②2問先取 ③3問先取(day39 の HP3 に相当)。推奨 **3**(わちゃわちゃを速く回す。`defs.m10_need` で変えられる) ← ユーザー確認済み(2026-12-23「3本先取じゃなかったっけ?」。実装が 1 のままだったのを 3 に直した: `defs.m10_need`・`D.make10.need`)
- [x] **時間切れ**: ①問題を替えて続行(連続2回でコイン) ②すぐコイン ③時間切れの時点で合体回数が多い方の勝ち(同数はコイン)。推奨 **①** ← ユーザー確認済み(2026-12-23)
- [x] **1問の制限時間**: ①30秒 ②45秒 ③60秒。推奨 **②**(day39 の CPU は 14〜28 秒。人と人は長めに) ← ユーザー確認済み(2026-12-23)
- [x] **相手の進み具合**(→ 第13章で「相手の玉を見せる」に更新): ①合体した回数だけ ②見せない ③回数と途中の数。推奨 **①**(③は覗き見になる) ← ユーザー確認済み(2026-12-23)
- [x] **分数**: ①day39 のまま許す(必要な組は 495 中 4) ②整数だけ(割り切れる割り算のみ)。推奨 **①**(day39 の規則のまま。移植の差が出ない) ← ユーザー確認済み(2026-12-23)
- [x] **問題の難しさ**(→ 第13章で「段階つき・2人別問題」に更新): ①解けるだけ(day39 と同じ) ②解の数で簡単すぎ・難しすぎを外す。推奨 **①** ← ユーザー確認済み(2026-12-23)
- [x] **入力のしかた**: ①順不同(数2枚+演算子1つ) ②day39 の「数→演算子→数」だけ ③札をドラッグで重ねる。推奨 **①** ← ユーザー確認済み(2026-12-23)
- [x] **あきらめ(`pass`)**: ①入れる ②入れない(時間切れを待つ)。推奨 **①** ← ユーザー確認済み(2026-12-23)
- [x] **ボットの速さ**: ①12〜30秒で3段階に合体 ②5〜15秒。推奨 **①**(人間が勝てる速さ。`defs` で変える) ← ユーザー確認済み(2026-12-23)
- [x] **「10!」の演出**: ①day39 の「10 が相手へ飛ぶ」を CSS で簡単に(S5) ②簡素(文字を出すだけ)。推奨 **①** ← ユーザー確認済み(2026-12-23)

## 12. やらないこと(今日の範囲外)

他のゲームの追加 / 型3(外部ページの埋め込み) / 既存のじゃんけんの変更(`ruleText`・`logLine` を足すだけで、出力は同じ) / 状態の保存・復元 / 上級者の演算子(`^ log C P ‖‖ |−|`)とその切替 / day39 の4種のテーマ・魔法使いの絵・HP の撃ち合い / ポーランド記法の別モード(順不同入力が兼ねる) / 本数・制限時間のロビーでの変更(ゲームの選択だけ) / 問題の難易度調整 / 途中参加や観戦者の予想 / チャット

## 13. 対戦場面(魔法使い)— 2026-12-23 ユーザー決定で規則を変更(第1〜12章は残す。食い違うところはこの章が優先)

メイクテンの対戦を、day39 の魔法使いの対戦場面そのままにする。第3・4章の「同じ問題を2人に」「相手の進み具合は回数だけ」は**やめる**。

### 13.1 決まったこと(ユーザー確認済み)

- [x] **問題は2人別々**(day39 と同じ)。相手の玉(いまの札)も見せる。別問題なので覗き見で得にならない。← 第3・4章を置き換え
- [x] **難易度の段階**: 解の数で問題を 易・中・難 に分類。ラウンドごとに段階をランダムに選び、**2人に同じ段階の問題**(別の数)を出す(運の差を抑える)。← 第11章「問題の難しさ」を更新(①解けるだけ → 段階つき)
- [x] **HP 制**: HP 2(2先取)。10 を作った側の 10 が相手へ飛んで相手の HP が1減り、互いに**新しい4つの数**が配られる。時間切れは従来どおり(問題を替えて続行・連続2回でコイン)。← 第11章「勝ち方・本数」(3問先取)を更新。`defs.m10_need = 2`
- [x] **縦のスマホ**: 場面を画面幅に縮めて上に置く**表示専用**。操作は下の大きな数札(別担当)。観戦者・大画面は場面を大きく出す。
- [x] **見た目**: day39 の魔法使い・数の玉・HP・背景を SVG に移植。テーマ4つ(夜・墨絵・絵本調・ネオン)。**絵本調(day39 `shots/duel.png` の左下)が既定**、他は切替。

### 13.2 難易度の定義

**解の数 `count(nums)`** = 4つの数(順不同の組)から、`+ − × ÷`(分数・負数は途中で可。第2章と同じ)で 10 を作る**式の種類の数**。式の木のうち、次の2つで同じになるものを1つに数える:
1. 交換法則: `+` と `×` の左右の入れ替え(`3+7` と `7+3`)
2. 結合法則: 同じ演算の入れ子(`(3+7)+1` と `3+(7+1)` は `3+7+1` の1つ)。`−` と `÷` は並べ替えない。

つまり「正準形」: `+`/`×` は同じ演算の入れ子を平らにして項を文字列順に並べる。`−`/`÷` は左右そのまま。正準形の文字列の**異なる数**が `count`。同じ値の札(`1 1 5 8` の1と1)は区別しない(札の位置でなく値で数える)。解けない組は `count=0`。

**段階**(`defs.m10_tier_hard_max=6`・`m10_tier_easy_min=22`): `count ≤ 6` → **難(2)**、`count ≥ 22` → **易(0)**、その間 → **中(1)**。495 通りの組のうち 解なし 48 を除く 447 を、およそ 3 等分する仕切り(実測: 易 149・中 157・難 141。分布は `node tools/gen_tiers.mjs --stats`)。どの段階も空ではない。

**出題**: ラウンドごとに段階 `tier` を `rng.below(3)` で選ぶ(= 易中難が等確率)。その段階の組(`make10_tier_table` の `easy|mid|hard` から一様に1つ)を、2人それぞれに別々に引き、各自の並びを `rng` で並べ替える(組が同じでも並びは別)。2人が**同じ組を引くことはありうる**(許容)。
- 表 `src/make10_tier_table.gleam` は生成物(`node tools/gen_tiers.mjs --write`)。実行時に 495 通りを数え直さない。
- `src/make10_tier.gleam` に Gleam 側の `count`(同じ定義)を持ち、`test/make10_tier_test.gleam` が**全 495 組で表と一致**することを確かめる(JS 生成器と Gleam のずれの検出)。段階がすべて非空・解けない組が表に無いこと、出題が必ず解ける問題で 2人が同じ段階になることも確かめる。
- 答え(`answer`)は 2 人ぶん別々に持つ(`solve`)。ボットは自分の側の答えを使う。

### 13.3 view の形と cue

形は `PROTOCOL.md` の make10 の節が正。第5章からの差分:

| 項目 | 変更 |
|---|---|
| `nums` | 自分の問題(観戦者は a 側)。形は今までどおり(平らな4つ)=操作盤が壊れない |
| `orbs` | **新**。`[a側の玉, b側の玉]`。各側の「いまの札」を表示用の文字列で(`"7"` `"7/3"` `"10"`)。式・合体の記録は載せない。相手の玉も本人に見える |
| `tier` | **新**。0易 1中 2難 |
| `hp` | **新**。`[a,b]` = `need - 相手の勝ち数`。公開中はもう減った後の値(場面は、飛ぶ 10 が当たるまで古い値を見せる) |
| `expr`(timeout) | 時間切れのとき、自分の問題の答えの一例(観戦者は a 側) |
| log の `nums` | `[a側の4つ, b側の4つ]`。`tier` も付く(画面担当の `logLine` は `r.nums.join` を直す) |

**cue**: 新しい型は足さない。既存の `reveal` に `hp` と `tier` を足す。`result` が `a|b` なら **attack**(その側の 10 が相手へ飛ぶ)。場面は cue が来なくても、view の遷移(`playing` → `revealing|done` で `result` が a|b)から同じ演出を出せる(同じ `n` は1度だけ)。

### 13.4 サーバーの変更

| ファイル | 変更 |
|---|---|
| `src/make10_tier.gleam`(新) | `count`・`tier_of`・`pick(rng, tier)`(段階から組を引く)・`new_round(seed)` → 段階と、2人ぶんの 数・答え・次の seed |
| `src/make10_tier_table.gleam`(新・生成物) | 段階ごとの組の表 |
| `src/make10.gleam` | `nums` `answer` を `#(…, …)` に。`tier`・`hp`(= need - 相手の wins)。`accept` は自分の問題 `get(s.nums, side)` で再生・判定。`resolve`/`timeout_round`/次の問題は 2 人別の問題を配る |
| `src/make10_view.gleam` | `nums`(自分の)・`orbs`・`tier`・`hp`。log に `tier`・nums は2つ |
| `src/defs.gleam` | `m10_need=2`・`m10_tier_hard_max`・`m10_tier_easy_min`・`m10_tiers=3` |
| `src/games.gleam` | `bot_wait` を 2 人別の答えに合わせる(段階の計画は同じ) |
| `tools/gen_tiers.mjs`・`tools/sim.mjs` | 表の生成器、sim の検査(`orbs`・`hp`・`tier`・別問題)を足す |

画面側(場面 = 私の持ち場): `web/games/make10_scene.js`(+ `_scene_art.js` `_scene_defs.js` `make10_scene.css`)。公開 API は `createScene(el, opts)` → `{ update(view, info?), attack(cue), setTheme(name), destroy() }`。座標は 900×480 の viewBox(day39 の 900×560 のうち下の入力欄を除く。LX=200 RX=700 footY=400 headY=230)、画面幅に合わせて縮む。
- 自分が左(魔法使いの「あなた」)、相手が右。観戦者は a が左。選手 b は自分(b)が左になる。
- 絵は day39 の `SceneArt.swift`(背景・魔法使い)、`SceneParts.swift`(玉・HP)、`DuelView.swift`(玉の位置・ふわふわ・飛ぶ10・命中の揺れ)、`Theme.swift`(4つの色)を SVG に移植。
- 数・色・時間(飛ぶ 0.85 秒・命中 0.75 秒)は `make10_scene_defs.js`。`html.calm` では動きを切る。
