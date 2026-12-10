# _sns — 100日チャレンジの自動SNS投稿

投稿先: X / Bluesky / YouTube Shorts / Zenn。投稿の前に必ず人が承認する(ユーザー決定 2026-11-27)。

## 流れ
1. `sns.py draft <日>`  … okimochi.md・README・prompt.md から文面を作り(claude -p, sonnet)、`_sns/drafts/<日>/post.json` に保存。okimochi が空なら作らない。
2. `sns.py shoot <日>`  … claude -p が `_sns/shoot/<日>.sh` を書いて実行 → `drafts/<日>/demo.mp4`(オフスクリーン優先。実ウィンドウは出さない)。ffmpeg で 9:16・60秒以内に整える。
3. 通知(osascript)で「下書きできた」。ユーザーが `drafts/<日>/post.json` を見て直す。
4. `sns.py approve <日> [x bluesky youtube zenn]` … 承認した先だけ `approved` に。
5. `sns.py post <日>` … approved の先に投稿し、結果(URL)を post.json の `posted` に記録。二重投稿はしない。
`sns.py list` で状態一覧。`--dry` で投稿せず中身だけ表示。

## 先ごとの方式と必要なもの
| 先 | 方式 | 動画 | 必要な鍵(~/.config/hundred_sns/env) |
|---|---|---|---|
| X | tweepy(v2 投稿 + 動画アップロード) | 2分20秒まで | X_API_KEY, X_API_SECRET, X_ACCESS_TOKEN, X_ACCESS_SECRET |
| Bluesky | atproto | 60秒・50MB | BSKY_HANDLE, BSKY_APP_PASSWORD |
| YouTube Shorts | Data API v3 | 60秒以内・縦 | `~/.config/hundred_sns/youtube_client.json`(初回だけブラウザ認可) |
| Zenn | GitHub連携リポジトリに `articles/` を書いて push | なし(動画は YouTube のリンク) | ZENN_REPO(ローカルパス) |

## 決まり
- 鍵は vault に置かない(`~/.config/hundred_sns/`)。drafts/ は .gitignore。
- okimochi の原文は書き換えない。文面は「ユーザーの言葉を残して短くする」。盛らない・煽らない。
- 文面を作るときはアイデアを足さない(百チャレのルール)。
