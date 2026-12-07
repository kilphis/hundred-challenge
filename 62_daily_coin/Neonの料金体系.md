---
type: ainote
date: 2026-12-07
tags: [neon, postgres, クラウド, 料金]
source: https://neon.com/pricing (Last updated 2026-12-01)
---

# Neonの料金体系

Neon = クラウドの Postgres(PostgreSQL、データベースの一種)を貸すサービス。いまは Databricks の傘下(料金ページに「from Databricks」とある。傘下に入った時期は今回の資料では確かめていない)で、 DB を「Lakebase Postgres」と呼んで、認証・ファイル置き場・関数なども一緒に売っている。
day62(今日のコイン)を SQLite から Postgres に移すときの置き場所の候補。→ [[70_hundred_challenge/62_daily_coin/proposals|proposals]] のクラウドに置く提案と、接続文字列の入れ方の提案

## 一言でいうと

- **使った分だけ払う(従量課金)**。月額の基本料金も、プロジェクトごとの料金も無い
- お金がかかるのは主に **計算(DB が起きていた時間 × 大きさ)** と **保存(データの量)** の2つ
- 誰もアクセスしないと **5分で DB が眠り(scale-to-zero)、寝ている間の計算代は 0**
- **Free プランは期限なし・カード不要**。上限を超えても請求は来ず、止まるだけ(データは消えない)

## 単位の読み方

| 単位 | 何の略か | 意味 |
|---|---|---|
| CU | Compute Unit(計算の単位) | 約 4GB のメモリ + CPU + SSD をひとまとめにした大きさ。最小は 0.25 CU |
| CU-hour | Compute Unit-hour | 大きさ × 起きていた時間。0.25 CU で4時間 = 1 CU-hour。寝ている間は数えない |
| GB-month | ギガバイト・月 | 1GB を1か月置いておくと 1 GB-month。1時間ごとに測る |
| branch-month | ブランチ・月 | 余分なブランチ(DB の枝分かれコピー。git のブランチと同じ考え方)を1か月置いた量 |
| egress | 「外に出ること」(ラテン語 egressus) | DB からネットの外へ送ったデータ量 |

## 3つのプラン

| | Free | Launch | Scale |
|---|---|---|---|
| 料金 | 0円 | 使った分 | 使った分 |
| 向いている用途 | 試作・趣味 | 小さな会社・伸びている途中 | 本番の大きなサービス |
| 計算 | **100 CU-hour/プロジェクト/月** まで無料 | $0.106 / CU-hour | $0.222 / CU-hour |
| 大きさの上限(自動で伸び縮み) | 2 CU(8GB) | 16 CU(64GB) | 16 CU、固定なら 56 CU |
| 眠るまで | 5分(止められない) | 5分(止めることもできる) | 1分〜眠らない、自由 |
| 保存 | **1GB/プロジェクト、全体で 20GB** | $0.35 / GB-month(上限なし) | 同左 |
| 外への転送 | 5GB/プロジェクト/月 | 500GB まで込み、超えたら $0.09/GB | 同左 |
| プロジェクト数 | 100 | 100 | 1,000 |
| ブランチ | 10/プロジェクト | 10 込み、超えたら $1.50/本/月 | 25 込み、同左 |
| 巻き戻せる期間(instant restore) | 6時間(1GB まで) | 最大7日、$0.20/GB-month | 最大30日、同左 |
| ログイン機能(Auth)の利用者数 | 6万人/月 | 100万人/月 | 同左 |

- 請求は**組織(organization)ごと**。毎月末にまとめて請求、**$0.50 未満は請求されない**
- 読み取り専用の複製(read replica)も別の計算として CU-hour に数える
- ログイン機能(Managed Better Auth)・HTTP で DB を読む Data API・Realtime(試験中)は追加料金なし。ただしそれが DB に投げた問い合わせの計算代・転送代はかかる
- ファイル置き場(Object Storage)は $0.023/GB-month、Functions(サーバーで動く関数)は別料金。AI Gateway は前払いのクレジット制

## Free の上限に達したらどうなるか

| 使い切ったもの | 起きること | 戻るタイミング |
|---|---|---|
| 計算 100 CU-hour | DB が止まる(つながらなくなる) | 翌月の請求期間の頭、または有料にした瞬間 |
| 転送 5GB | 同上 | 同上 |
| 保存 1GB(全体 20GB) | 書き込みができなくなる | データを減らすか有料にする |
| ブランチ 10本 | 新しいブランチを作れない | — |

- **データは消えない**。眠っていても放置で消されることもない(ただし廃止予定の Azure リージョンの Free プロジェクトは、90日使わないと消される)

## 公式の目安額(Postgres の計算 + 保存だけ)

| 使い方 | 計算 | 保存 | Launch | Scale |
|---|---|---|---|---|
| ときどき使う小さな DB(眠れる) | 140 CU-h | 1GB | $15 | $31 |
| 小さいが常に起きている DB | 190 CU-h | 5GB | $22 | $44 |
| 常に負荷がある DB | 720 CU-h | 10GB | $80 | $163 |
| 本番で人が多い | 3,000 CU-h | 100GB | $353 | $701 |

計算式は「CU-hour × 単価 + GB-month × $0.35」。

## 使いすぎを防ぐ道具

- **自動で伸びる大きさに上限を付ける** → 計算代の天井になる
- **使いすぎのお知らせ(spending notifications、Launch 以上)** → 月の金額の 80%・100% でメール。止めはしない
- **使用量の上限(consumption limits、API で設定)** → プロジェクトごとに上限を超えたら DB を止める
- 使わないブランチを消す、巻き戻せる期間を短くする

## day62(今日のコイン)に当てはめると

- 保存: ユーザーとコインの数字だけなので、1GB には遠く届かない
- 転送: ランキングの数字のやりとりだけなので、5GB にもまず届かない
- **気をつけるのは計算の 100 CU-hour**。最小の 0.25 CU で起きっぱなしだと、100 ÷ 0.25 = **400時間 ≒ 16.7日** で使い切る。つまり **1日中起きっぱなしだと月の後半に DB が止まる**
  - Neon 公式も「つなぎっぱなしの接続や定期的な処理があると眠れず、24時間起きたままになる」と注意している
  - coins の設定で確かめたこと: 本番は Neon の **pooler(PgBouncer、接続を束ねる中継役)** につなぎ、接続を **5本開いたまま** 持つ(`coins/config/runtime.exs` の `pool_size` 5)。その接続を管理する DBConnection は、既定で **約1秒ごとに使っていない接続へ生存確認(ping)を送る**(`idle_interval` 既定 1000ms。`deps/db_connection/lib/db_connection.ex`)
  - **わかっていないこと**: pooler を挟んでいるので、その ping が DB 本体まで届いて眠りを妨げるのか、pooler の手前で止まって DB は眠れるのか。資料だけでは決まらない → Neon Console のプロジェクト画面で、アプリを起動したまま誰も触らずに 10分以上置いたとき、compute が「Idle(眠っている)」になるかを見れば分かる
  - 眠れるなら、ときどき遊ばれる程度のサイトは Free で足りる(公式の「ときどき使う」例が 140 CU-hour で、100 に近い大きさ)
- 有料(Launch)にした場合: 起きっぱなし 0.25 CU なら 0.25 × 730時間 ≒ 183 CU-hour × $0.106 ≒ **$19/月**(約3,000円)。眠れるなら数ドル
- **リージョン(DB が置かれる場所)**: 東京は無い。いちばん近いのは **シンガポール(aws-ap-southeast-1)**。アプリ側もシンガポール近くに置くと速い

## 古い情報に注意

料金体系は途中で今の従量課金に変わっている(Neon ブログ「new usage-based pricing」。本文は未読で、変わった時期も確かめていない)。古いドキュメント(neon.tech/docs/…)には「Launch に 1,200 compute-hour 込み」「超えたら $0.16/時間」などの古い数字が載っている(検索結果の要約による)。数字を見るときは「Last updated」を確かめる。

[文献の把握度(HTML)](2026-12-07_Neonの料金体系_把握度.html)

## 出典

- [Neon Pricing Plans](https://neon.com/pricing)(2026-12-01 更新。この表の大半はここから)
- [Plans | Neon Docs](https://neon.com/docs/introduction/plans)
- [Cost optimization | Neon Docs](https://neon.com/docs/introduction/cost-optimization)(つなぎっぱなしで眠れない話)
- [Scale to Zero | Neon Docs](https://neon.com/docs/introduction/scale-to-zero)
- [Regions | Neon Docs](https://neon.com/docs/introduction/regions)
- [New usage-based pricing(Neon ブログ)](https://neon.com/blog/new-usage-based-pricing)(料金体系の変更。検索結果の要約だけで本文は未読)
