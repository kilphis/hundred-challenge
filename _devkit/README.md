# _devkit — ブラウザアプリの開発モード(共通の道具)

day62 で作った。設計は `../proposals.md` の P29。

| ファイル | 役目 |
|---|---|
| `dev.js` | ページに読み込む。操作をフレーム番号付きで全部記録(ページをまたいでも続く。フォーム送信はその瞬間の中身も `fields` に残す = ブラウザの自動入力も分かる・再生で入れ直す)、`Math.random` を種つきに、右にメモ欄、`?replay=<id>` で再生 |
| `capture.py` | 記録を headless で再生し、メモの瞬間を撮る(`--notes`)/動画にする(`--video`)。`uv run _devkit/capture.py <URL> <記録.json> ...` |
| `serve.py` | 静的なブラウザアプリの配信(day63 で作成)。`uv run --no-project _devkit/serve.py <フォルダ> --port 8063 --app 63 [--develop] [--open]`。COOP/COEP ヘッダー付き(WASM・SharedArrayBuffer 用)。`--develop` のときは HTML の `</head>` の前に dev.js を差し込み、`/devkit/save`・`/devkit/log/<id>` に答える(記録は `<フォルダ>/feedback/`) |
| `rec/` | `rec <日>` でその日のアプリを起動し、出てきたウィンドウだけを音つきで録画(day68 の日に作成。ScreenCaptureKit の `screc.swift`)。`rec 67` → `<日>/shots/rec_日付_時刻.mov`。詳細は `hlp rec`(`30_Areas/rec_百チャレのアプリを録画.md`)。`serve.py --open` は rec から呼ばれると Chrome の専用窓で開く |

## アプリ側でやること

1. `--develop` のときだけ `<script src=".../dev.js" data-app="62" data-save="..." data-log="..."></script>` を入れる
   - `data-ready="phx"`: LiveView の接続を 0 フレーム目にする(無ければ load)
   - `data-memo="pause"`: ゲーム用。メモ欄を隠しておき、ポーズで `window.__devkit.showMemo(true)`
2. 保存の受け口を用意する: `POST data-save` に JSON(`id` を名前に `<day>/feedback/<id>.json` へ)、`GET data-log + id` でそれを返す
   - day62 は Phoenix のコントローラ(`62_daily_coin/coins/lib/coins_web/controllers/devkit_controller.ex`)
   - 静的なアプリは `serve.py` がまとめて受け持つ(アプリ側は何も書かなくてよい。day63 の `63_csound_zukan/gui/serve.sh` が手本)

## まだのこと

- `requestAnimationFrame` の時刻の差し替え(時刻で動くゲームは近い場面になるだけ)
- 1フレームずつ進めて撮る録画(いまは実時間で再生しながら撮る)
- サーバー側の乱数(day62 のガチャ)は再現しない
