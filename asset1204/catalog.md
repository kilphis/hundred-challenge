# asset1204 の素材一覧

`uv run tools/build_check.py` が作る。手で編集しない(何の音かは `tools/build_check.py` の `DESC`)。
使い方は `README.md`、耳で確かめるのは `check.html`。

| フォルダ | 数 |
|---|---|
| `sfx/` | 70 |
| `bgm/` | 0 |
| `fx/` | 0 |
| `textures/` | 0 |
| `ui/` | 0 |
| `fonts/` | 0 |
| `models/` | 0 |

## 画面操作(10)

| ファイル | 何の音 | 長さ(秒) | 使うときの形 |
|---|---|---|---|
| `sfx/ui_click.wav` | ボタンを押した | 0.05 |  |
| `sfx/ui_hover.wav` | ボタンにマウスが乗った | 0.05 | ボタンを順になぞる 4回(170ms おき) |
| `sfx/ui_ok.wav` | 決定(2音で上がる) | 0.31 |  |
| `sfx/ui_cancel.wav` | 取り消し・戻る(2音で下がる) | 0.31 |  |
| `sfx/ui_error.wav` | できない操作 | 0.32 |  |
| `sfx/ui_open.wav` | メニューを開く | 0.18 |  |
| `sfx/ui_close.wav` | メニューを閉じる | 0.16 |  |
| `sfx/ui_toggle.wav` | オン/オフの切り替え | 0.09 |  |
| `sfx/ui_type.wav` | 文字を1つ打った | 0.04 | タイピング 10打 |
| `sfx/ui_page.wav` | ページをめくる | 0.22 |  |

## 手に入れる・育つ(7)

| ファイル | 何の音 | 長さ(秒) | 使うときの形 |
|---|---|---|---|
| `sfx/get_coin.wav` | コインを拾った | 0.47 | 6枚続けて拾う(110ms おき) |
| `sfx/get_gem.wav` | 宝石を拾った | 0.77 |  |
| `sfx/get_item.wav` | アイテムを手に入れた | 0.48 |  |
| `sfx/get_key.wav` | 鍵を拾った | 0.64 |  |
| `sfx/get_heal.wav` | 回復した | 1.26 |  |
| `sfx/get_power.wav` | パワーアップ(8音で上がる) | 0.44 |  |
| `sfx/get_levelup.wav` | レベルアップ | 1.32 |  |

## 動き(10)

| ファイル | 何の音 | 長さ(秒) | 使うときの形 |
|---|---|---|---|
| `sfx/move_jump.wav` | ジャンプ | 0.22 |  |
| `sfx/move_jump2.wav` | 空中でもう一段ジャンプ | 0.18 |  |
| `sfx/move_land.wav` | 着地 | 0.18 |  |
| `sfx/move_dash.wav` | ダッシュ(風を切る) | 0.30 |  |
| `sfx/move_step_grass.wav` | 足音・草 | 0.12 | 歩く 6歩(320ms おき) |
| `sfx/move_step_stone.wav` | 足音・石 | 0.11 | 歩く 6歩(320ms おき) |
| `sfx/move_step_wood.wav` | 足音・木の床 | 0.12 | 歩く 6歩(320ms おき) |
| `sfx/move_step_snow.wav` | 足音・雪 | 0.16 | 歩く 6歩(320ms おき) |
| `sfx/move_splash.wav` | 水に飛び込む | 0.71 |  |
| `sfx/move_warp.wav` | ワープ | 0.93 |  |

## 戦い(16)

| ファイル | 何の音 | 長さ(秒) | 使うときの形 |
|---|---|---|---|
| `sfx/hit_light.wav` | 軽い打撃が当たった | 0.12 | 3連打(150ms おき) |
| `sfx/hit_heavy.wav` | 重い打撃が当たった | 0.35 |  |
| `sfx/hit_crit.wav` | 会心の一撃 | 0.63 |  |
| `sfx/hit_block.wav` | 盾や刃で受け止めた(金属) | 0.41 |  |
| `sfx/atk_slash.wav` | 剣を振る(空振り) | 0.20 |  |
| `sfx/atk_slash_big.wav` | 大きく薙ぎ払う | 0.40 |  |
| `sfx/atk_arrow.wav` | 矢を放つ | 0.27 |  |
| `sfx/atk_gun.wav` | 銃を撃つ | 0.49 |  |
| `sfx/atk_laser.wav` | レーザーを撃つ | 0.28 |  |
| `sfx/atk_charge.wav` | 力をためる(1.2秒かけて上がる) | 1.20 |  |
| `sfx/boom_small.wav` | 小さな爆発 | 0.58 |  |
| `sfx/boom_big.wav` | 大きな爆発 | 1.82 |  |
| `sfx/magic_fire.wav` | 炎の魔法 | 0.79 |  |
| `sfx/magic_ice.wav` | 氷の魔法 | 0.99 |  |
| `sfx/magic_thunder.wav` | 雷の魔法 | 1.86 |  |
| `sfx/dead_enemy.wav` | 敵が倒れた | 0.40 |  |

## 世界の物(7)

| ファイル | 何の音 | 長さ(秒) | 使うときの形 |
|---|---|---|---|
| `sfx/obj_door.wav` | 扉がきしんで閉まる | 0.89 |  |
| `sfx/obj_chest.wav` | 宝箱を開ける | 1.22 |  |
| `sfx/obj_switch.wav` | スイッチを入れる | 0.19 |  |
| `sfx/obj_drop.wav` | 水滴が落ちる | 0.61 |  |
| `sfx/obj_glass.wav` | ガラスが割れる | 0.58 |  |
| `sfx/obj_wood.wav` | 木を叩く | 0.15 |  |
| `sfx/obj_stone.wav` | 重い石を引きずる | 0.70 |  |

## 進行・勝ち負け(8)

| ファイル | 何の音 | 長さ(秒) | 使うときの形 |
|---|---|---|---|
| `sfx/game_count.wav` | カウントダウンの1音 | 0.16 | 3・2・1・スタート(1000ms おき) |
| `sfx/game_start.wav` | スタートの合図 | 0.88 |  |
| `sfx/game_correct.wav` | 正解 | 0.95 |  |
| `sfx/game_wrong.wav` | 不正解 | 0.69 |  |
| `sfx/game_win.wav` | 勝ち(ファンファーレ) | 2.21 |  |
| `sfx/game_lose.wav` | 負け | 1.74 |  |
| `sfx/game_timeup.wav` | 時間切れ | 1.11 |  |
| `sfx/game_drumroll.wav` | ドラムロールから発表 | 2.37 |  |

## 会話の文字送り(4)

| ファイル | 何の音 | 長さ(秒) | 使うときの形 |
|---|---|---|---|
| `sfx/voice_low.wav` | 文字送り・低い声 | 0.07 | 文字送り 12文字(80ms おき) |
| `sfx/voice_mid.wav` | 文字送り・ふつうの声 | 0.06 | 文字送り 12文字(80ms おき) |
| `sfx/voice_high.wav` | 文字送り・高い声 | 0.06 | 文字送り 12文字(80ms おき) |
| `sfx/voice_robot.wav` | 文字送り・ロボット | 0.07 | 文字送り 12文字(80ms おき) |

## 連続成功(8)

| ファイル | 何の音 | 長さ(秒) | 使うときの形 |
|---|---|---|---|
| `sfx/combo_1.wav` | 連続成功 1 回目(1音ずつ上がる) | 0.35 | 1〜8回目を続けて(260ms おき) |
| `sfx/combo_2.wav` | 連続成功 2 回目(1音ずつ上がる) | 0.35 | 1〜8回目を続けて(260ms おき) |
| `sfx/combo_3.wav` | 連続成功 3 回目(1音ずつ上がる) | 0.35 | 1〜8回目を続けて(260ms おき) |
| `sfx/combo_4.wav` | 連続成功 4 回目(1音ずつ上がる) | 0.35 | 1〜8回目を続けて(260ms おき) |
| `sfx/combo_5.wav` | 連続成功 5 回目(1音ずつ上がる) | 0.35 | 1〜8回目を続けて(260ms おき) |
| `sfx/combo_6.wav` | 連続成功 6 回目(1音ずつ上がる) | 0.35 | 1〜8回目を続けて(260ms おき) |
| `sfx/combo_7.wav` | 連続成功 7 回目(1音ずつ上がる) | 0.35 | 1〜8回目を続けて(260ms おき) |
| `sfx/combo_8.wav` | 連続成功 8 回目(1音ずつ上がる) | 0.35 | 1〜8回目を続けて(260ms おき) |
