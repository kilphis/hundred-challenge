# ボール当ておに バトルロワイヤル

足元のサッカーボールを蹴って当てる。ライフ3、最後の1人が勝ち。友人と部屋に集まって遊ぶ(足りない人数は CPU)。
PlayCanvas + Cloudflare Workers の Durable Objects(部屋ごとに1つ、試合の状態はサーバーが持つ)。

```sh
./run.sh            # 手元で遊ぶ http://localhost:8095/
./run.sh --lan      # 同じ Wi-Fi の人も入れる
./run.sh --develop  # 開発モード(操作の記録、Esc のメニューでメモ欄)
./deploy.sh         # Cloudflare に公開
node test.mjs       # CPU 同士の試合でルールを検査
uv run fetch.py     # Sketchfab のモデルを取得(.env の SKETCHFAB_TOKEN が要る)
```

操作: WASD 移動 / 左ボタン長押しで溜めて蹴る / 右クリック トラップ / Space よけ / Esc メニュー。
足元が赤い球だけが当たる。20秒を過ぎると赤い円が狭くなる。

| ファイル | 中身 |
|---|---|
| `public/shared/defs.js` | 調整する数値 |
| `public/shared/sim.js`・`bots.js` | ルールと CPU(サーバーと画面で共有) |
| `src/room.js`・`worker.js` | 部屋と入口 |
| `public/scene.js`・`actors.js`・`world.js` | 場面・選手と球・補間と先読み |
| `models.json` | 使う Sketchfab モデルの uid(クレジットは取得時に `public/models/credits.json` に出る) |

**モデルは未取得**(2026-12-24、トークンが 401)。いまは仮の形で表示している。
取得後に要る調整: 選手の腕(T字の立ち姿)を下ろす、観客席モデルの大きさと高さ、ゴールの向き。
