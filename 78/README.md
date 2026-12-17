# レシート冷蔵庫(day78)

レシートの写真から品目と金額を読み取り、元の写真と見比べて iPad で確認する。賞味期限の管理(冷蔵庫の中身)に育てる前の、「撮る → 読む → 確認する」の部分。

- 技術: Swift(SwiftUI / Vision `RecognizeDocumentsRequest` / VisionKit の書類スキャナ)。読み取りは端末内。外へ画像を送らない
- 初めて使ったもの: Swift・SwiftUI・XcodeGen・iOS 26 の Vision 文書認識
- 制限なし(2026-12-17、技術スタックの縛りを外した日)

## 動かす

| 何をする | どうする |
|---|---|
| Safari で試す(Mac が読む) | このフォルダで `./run.sh` → 出た `http://<Mac のアドレス>:8780/` を iPad の Safari で開く(同じ Wi-Fi)。「撮影」で撮る、または「サンプルを読む」 |
| iPad アプリ(iPad が読む) | `cd App && xcodegen generate` → `ReceiptFridge.xcodeproj` を Xcode で開き、Signing の Team を選んで iPad に Run |
| 読み取りだけ CLI で | `swift build -c release && .build/release/receipt-cli parse 写真.jpg` |
| テスト | `./make_fixtures.sh`(ledger のレシートから作る)→ `swift test` |

サンプル写真と OCR の結果は個人のレシートなので git に入れていない。`make_fixtures.sh` で `ledger/documents/2026` から作り直す。

## 仕組み

```
写真 ─ Vision(RecognizeDocumentsRequest) ─ 行 + 傾いた枠
     ─ Layout: 読む向きを揃える(横向き・斜めでも可)
     ─ Parser: 品名の行と金額を、順序を保ったまま近いもの同士で組にする(DP)
     ─ 検算: 品目の合計 + 外税 = 合計
     ─ 確認画面: 写真に枠、入力欄、検算の表示
```

- 値引きの行は直前の品目に足し込む(値引き後の金額が品目の金額)。
- 検算が合わないとき、画面に差額を出す(取りこぼしか多すぎか)。
- `Sources/ReceiptCore/Rules.swift` に言い回しの規則(行の種類・店名)を集めてある。調整はここ。

## 精度(ledger の実レシート7枚)

| 項目 | 結果 |
|---|---|
| 日付 | 7/7 |
| 合計 | 7/7 |
| 品目の金額(値引き後)・外税 | 7/7、全件で検算一致 |
| 店名 | 5/7(トライアル=ロゴが横向き、コスモス=「ブラモス」と読まれる) → 画面で「店名を確認」と橙で出す |
| 参考: 旧 `rcpt.py`(Vision の行を y で束ねる) | 検算一致 0/6 |
| 参考: 同じ Vision を旧 API(`--legacy`)で | 検算一致 5/7(合計の取りこぼし) |

**この7枚に合わせて直したので、別のレシートでは落ちる。** 8枚目以降が最初の本当の試験。落ちた写真を `receipt-cli ocr` で固定データにして `ParserTests.swift` に足していく。

## 未確認

- iPad の実機では動かしていない。`ReceiptCore` は iOS 17 向けにビルド、アプリの Swift は型検査まで通した(この Mac に iOS の実行環境が入っていない)。
- 書類スキャナ(撮影)は実機のみ。Safari 版の撮影は `<input capture>` で動く見込みだが、iPad では未確認。
- iOS 26 未満の iPad は旧 API に切り替わる(品目は同じ精度、合計の取りこぼしが増える)。

## 構成

```
Sources/ReceiptCore   OCR・Layout・Parser・Rules・Model(iPad アプリと CLI で共通)
Sources/receipt-cli   読み取り CLI(Web 版のサーバーも呼ぶ)
App/                  iPad アプリ(SwiftUI。project.yml から xcodegen で生成)
web/                  Safari 版(index.html + serve.py)
Tests/                実レシート7枚の回帰テスト
```
