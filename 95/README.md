# ボール当ておに バトルロワイヤル

足元のサッカーボールを蹴って当てる。ライフ3、最後の1人が勝ち。友人と部屋に集まって遊ぶ(足りない人数は CPU)。
PlayCanvas + Cloudflare Workers の Durable Objects(部屋ごとに1つ、試合の状態はサーバーが持つ)。

```sh
./run.sh            # 手元で遊ぶ http://localhost:8095/
./run.sh --lan      # 同じ Wi-Fi の人も入れる
./run.sh --develop  # 開発モード(操作の記録、Esc のメニューでメモ欄)
./deploy.sh         # Cloudflare に公開
node test.mjs       # CPU 同士の試合でルールを検査
uv run import_models.py ball=~/Downloads/x.glb   # 手で落とした glb を取り込む
```

操作: WASD 移動 / 左ボタン長押しで溜めて蹴る / 右クリック トラップ / Space よけ / Esc メニュー。
足元が赤い球だけが当たる。20秒を過ぎると赤い円が狭くなる。

| ファイル | 中身 |
|---|---|
| `public/shared/defs.js` | 調整する数値 |
| `public/shared/sim.js`・`bots.js` | ルールと CPU(サーバーと画面で共有) |
| `src/room.js`・`worker.js` | 部屋と入口 |
| `public/scene.js`・`actors.js`・`world.js` | 場面・選手と球・補間と先読み |
| `public/pose.js` | モデルの手直し(腕を下ろす・服を塗り替える・観客席の手前を消す) |
| `import_models.py` | glb の取り込み(ライセンス確認・縮小・クレジット) |
| `fetch.py`・`models.json` | ダウンロード API での取得。いまは使っていない(実行しない。クレジットが食い違う) |

## モデル

Sketchfab から手で落とした CC BY の4つ(クレジットは `public/models/credits.json` と部屋の画面)。
API token は 401 で通らなかったので、ダウンロード API は使っていない。

- 選手は「Low Poly Soccer Player」1体を全員に使う。骨が無いので、腕は読み込み時に頂点を回して下ろす。
  胸の文字と部品名(Lonaldo)から、実在の選手をもじったモデル
- スタジアムは `gltfpack` で三角形を間引いた(Cloudflare は1ファイル 25 MiB まで)
