# 100日チャレンジ

作品を100本作る。`N_<アプリ名>/` に各作品(作業中は `N/`)。1日に何本か作る日も、休む日もあるので、**番号はフォルダの通し番号で、日数ではない**。作らずに飛んだ番号は「お休み」と書き、数えない。手を付けて完成しなかった日は内容の頭に「失敗:」と書き、数える。数えるのは右端の「作品No.」で、100本目はそこが 100 の行。

| 番号 | 内容 | 実行 | 作品No. |
|---|---|---|---|
| 1 | 縦スクロール弾幕シューティング(ターミナル) | `uv run 01_shooting/shooting.py` | 1 |
| 2 | ガチャ(ターミナル ANSI エフェクト) | `uv run 02_gacha/gacha.py` | 2 |
| 3 | 本屋のピックアップコーナー(Three.js) | [`03_bookstore/bookstore.html`](https://kilphis.github.io/hundred-challenge/03_bookstore/bookstore.html)  | 3 |
| 4 | 箱庭ゲーム(pygame-ce) | `uv run 04_hakoniwa/hakoniwa.py` | 4 |
| 5 | 自作イラストのゲーム | [`05_kaiwa_game/game.html`](https://kilphis.github.io/hundred-challenge/05_kaiwa_game/game.html) | 5 |
| 6 | 画像 → グリッド | [`06_image_grid/index.html`](https://kilphis.github.io/hundred-challenge/06_image_grid/index.html) | 6 |
| 7 | 跳ね返るボールの最小ゲームループ(C#) | `dotnet run 07_ballgame/ballgame.cs` | 7 |
| 8 | asset-stack | `08_asset_stack/README.md` 参照 | 8 |
| 9 | 自動運転ドライブ | [`09_drive/drive.html`](https://kilphis.github.io/hundred-challenge/09_drive/drive.html) | 9 |
| 10 | 的当て / 的当て 3D | [`10_archery/archery.html`](https://kilphis.github.io/hundred-challenge/10_archery/archery.html), [`10_archery/archery3d.html`](https://kilphis.github.io/hundred-challenge/10_archery/archery3d.html) | 10 |
| 11 | 馬車とゴースト | [`11_cart_archer/cart_archer.html`](https://kilphis.github.io/hundred-challenge/11_cart_archer/cart_archer.html) | 11 |
| 12 | 成果物ギャラリー | [`12_gallery/gallery.html`](https://kilphis.github.io/hundred-challenge/12_gallery/gallery.html) | 12 |
| 13 | Rust | `cd 13_typing_battle && cargo run` | 13 |
| 14 | farm(Rust) | `cd 14_farm && cargo run` | 14 |
| 15 | 騎馬戦(Rust + macroquad, WASM) | `cd 15_kibasen && ./build_web.sh` → [`15_kibasen/web/`](https://kilphis.github.io/hundred-challenge/15_kibasen/web/) を配信 | 15 |
| 16 | ロボット手術シミュレーション(C# + Raylib-cs) | `cd 16_robot_surgery && dotnet run` | 16 |
| 17 | ネズミになってリビングと壁裏を走るゲーム(Three.js) | [`17_mouse_run/index.html`](https://kilphis.github.io/hundred-challenge/17_mouse_run/index.html) | 17 |
| 18 | 雲の巨人(PixiJS) | [`18_cloud_giant/index.html`](https://kilphis.github.io/hundred-challenge/18_cloud_giant/index.html) | 18 |
| 19 | 侍の3Dモデル(Three.js) | [`19_samurai/motion_check.html`](https://kilphis.github.io/hundred-challenge/19_samurai/motion_check.html) | 19 |
| 20 | 侍との立ち合い(Three.js)| [`20_samurai_duel/index.html`](https://kilphis.github.io/hundred-challenge/20_samurai_duel/index.html) | 20 |
| 21 | ネズミの壁のぼり(Three.js)| [`21_mouse_climb/index.html`](https://kilphis.github.io/hundred-challenge/21_mouse_climb/index.html) | 21 |
| 22 | TDA 分析チュートリアル(Three.js)| [`22_tda_tutorial/index.html`](https://kilphis.github.io/hundred-challenge/22_tda_tutorial/index.html) | 22 |
| 23 | 画像解析タスク看板 | [`23_task_board/index.html`](https://kilphis.github.io/hundred-challenge/23_task_board/index.html) | 23 |
| 24 | お休み(作らなかった) | — | — |
| 25 | 多将戦(Rust + macroquad)| `25_tashousen/`(`cargo run --release`)| 24 |
| 26 | Boids で並列処理を学ぶ(Rust + macroquad + rayon)| `26_boids/`(`cargo run --release`)| 25 |
| 27 | VTuber アバター(PixiJS)| [`27_vtuber/index.html`](https://kilphis.github.io/hundred-challenge/27_vtuber/index.html) | 26 |
| 28 | 青い球 | [`28_blue_ball/index.html`](https://kilphis.github.io/hundred-challenge/28_blue_ball/index.html) | 27 |
| 29 | 加工所と4マーケット(Rust + Bevy)| `29_markets/`(`cargo run`)| 28 |
| 30 | 分岐予測器を外から測る(C + clang, Apple M4)| `30_branch_predictor/`(`./run.sh`)| 29 |
| 31 | ゾンビ街のコンビニ | [`31_zombie_konbini/index.html`](https://kilphis.github.io/hundred-challenge/31_zombie_konbini/index.html) | 30 |
| 32 | Boids GPU 版(Rust + wgpu)| `32_boids_gpu/`(`cargo run --release`)| 31 |
| 33 | 円に集まる100体(ピクミン風、2D)| [`33_pikmin_circle/index.html`](https://kilphis.github.io/hundred-challenge/33_pikmin_circle/index.html) | 32 |
| 34 | ダンジョン探索(Python、端末)| `34_dungeon/`(`uv run 34_dungeon/dungeon.py`)| 33 |
| 35 | コンビニ店員 × ゾンビ街(3D版)| [`35_konbini_3d/index.html`](https://kilphis.github.io/hundred-challenge/35_konbini_3d/index.html) | 34 |
| 36 | Ruby と Lisp の比較(コイン集めゲーム)| `36_ruby_lisp/`(`ruby 36_ruby_lisp/main.rb`)| 35 |
| 37 | 砂のボス戦(Rust + Bevy)| `37_sand_boss/`(`cargo run --release`)| 36 |
| 38 | 筏で川下り(Rust + Bevy、一人称)| `38_raft_river/`(`cargo run --release`)| 37 |
| 39 | メイクテン 2人対戦(Swift)| `39_make_ten/`(`swift run`)| 38 |
| 40 | 金のフレーズ単語帳(各単語のイメージ効果、HTML)| [`40_image_cards/index.html`](https://kilphis.github.io/hundred-challenge/40_image_cards/index.html) | 39 |
| 41 | 歩く灯籠(多脚の彫刻を IK で歩かせ、脚の付け根の曲げを見る。Three.js)| [`41_walking_lantern/index.html`](https://kilphis.github.io/hundred-challenge/41_walking_lantern/index.html) | 40 |
| 42 | 津波避難シミュレータ(Julia + Agents.jl + GLMakie)| `42_tsunami_evacuation/`(`julia --project=. run.jl`)| 41 |
| 43 | Programmer Dvorak のチートシート(SwiftUI)| `43_dvorak_sheet/`(`cd 43_dvorak_sheet && swift run`)| 42 |
| 44 | ドット絵のダンスと草原ラン(48x48、スカートの女性2キャラ。キャラ作成パネル、Zig → WASM のゲーム)| [`44_pixel_dance/index.html`](https://kilphis.github.io/hundred-challenge/44_pixel_dance/index.html), [`44_pixel_dance/game.html`](https://kilphis.github.io/hundred-challenge/44_pixel_dance/game.html) | 43 |
| 45 | PPAP のネタ動画(ピコ太郎の動画に Apple を足す)| `45_ppap_apple/` | 44 |
| 46 | 小悪魔シューティング(エフェクト重視の3D、Babylon.js)| [`46_devil_shooter/index.html`](https://kilphis.github.io/hundred-challenge/46_devil_shooter/index.html) | 45 |
| 47 | ユニット召喚の陣取りバトル(Odin + raylib)| `47_unit_battle/`(`cd 47_unit_battle && odin run .`)| 46 |
| 48 | 筆書きアプリ(保存と取り消しだけ、Lua + LÖVE)| `48_brush_love/`(`./run.sh`)| 47 |
| 49 | アイスホッケー風の駒飛ばし対戦(iPad の Web、Go)| `49_ice_puck/`(`./build_web.sh`)| 48 |
| 50 | ポートフォリオサイト(B 自己紹介 → C 年表 → A 一覧。Astro) | `cd 50_portfolio/site && npm run dev`(ビルドは `npm run build`、データは `src/data/days.ts`) | 49 |
| 51 | 失敗: 計算はどこでやる?(サーバ計算 vs 端末計算を通信量で比べる。Deno)| 未完成(物理の処理が空のままで玉が動かず、比較まで届かなかった) | 50 |
| 52 | ディジタル信号処理の問題を手書きで答えるゲーム(Elm)| [`52_dsp_draw/index.html`](https://kilphis.github.io/hundred-challenge/52_dsp_draw/index.html) | 51 |
| 53 | 端をつまんだ紙片が、幅方向に丸めると垂れなくなる現象のシミュレーション(Taichi)| `uv run 53_paper_curl/paper.py` | 52 |
| 54 | バランスシート探偵(BSを5段階のクイズで読み、怪しい科目を見抜く。Svelte 5 + Vite)| `cd 54_balance_sheet && npm run dev` | 53 |
| 55 | 鼻歌を曲にする(pYIN で音程 → コード・ベース・ドラムを付けて WAV/MIDI に。Python + librosa)| `cd 55_hum_to_song && uv run hum.py rec --play` | 54 |
| 56 | カメラの表情で動くターミナルの顔(目2つと口だけ。Python + MediaPipe)| `cd 56_terminal_face && uv run face.py` | 55 |
| 57 | 状況に合わせて曲のパートが出入りする、宝石運びゲームの適応的音楽(Godot)| `cd 57_adaptive_music && godot --path .` | 56 |
| 58 | スワイプの手触りで遊ぶミニゲーム10個と、スライドの15言語版(SwiftUI)| `cd 58_swipe_games && ./run.sh` | 57 |
| 59 | フィルトレーション・カーリング(石のまわりの円の穴の数で点が決まる。Nim + raylib)| `cd 59_curling && nim r curling.nim` | 58 |
| 60 | 1つの鼻歌から曲調とテンポを変えた4曲を作って選ぶ(day55 の続き。Python)| `cd 60_hum_variants && ./listen55.sh` | 59 |
| 61 | ゲーセン経営シミュレーション(斜め見下ろしのドット絵。Go + Ebitengine)| `cd 61_game_center && go run .` | 60 |
| 62 | 今日のコイン(1日1回のガチャと全員のランキング。Elixir + Phoenix LiveView)| `cd 62_daily_coin && ./run.sh` | 61 |
| 63 | Csound 楽器図鑑(MIDI を3パートに分けて鳴らし、楽器の音色を聞き比べる。Csound + WASM)| `cd 63_csound_zukan/gui && ./serve.sh` | 62 |
| 64 | 五度圏で作曲(調で使えるコードと次の候補を円の上で見て鳴らす。Flutter、Mac アプリ)| `cd 64_fifths_circle && ./run.sh` | 63 |
| 65 | 巡回セールスマンの街(4つのアルゴリズムが巡回路を考える様子を眺める。D3.js + TypeScript)| `cd 65_tsp_town && ./run.sh` | 64 |
| 66 | T を当てる(入力と出力の例から規則 T を推理する LTI システムの問題集。素の JS)| [`66_guess_t/index.html`](https://kilphis.github.io/hundred-challenge/66_guess_t/index.html) | 65 |
| 67 | 拍で働く船(Drunken Sailor の低い足踏みの拍に乗せて船の仕事をする帆船の箱庭。Lua + LÖVE 11.5)| `cd 67_beat_ship && ./run.sh` | 66 |
| 68 | オタ芸モーションキャプチャ(YouTube の動画から骨格を取り、光の棒の軌跡を眺める。Python + RTMPose + Rerun)| `cd 68_otagei_mocap && ./run.sh` | 67 |
| 69 | 酔いどれ水夫の状態機械(歌の1行=1状態の遷移図を動かして確かめる。Python + marimo)| `cd 69_sailor_machine && uv run marimo run song.py` | 68 |
| 70 | Sinsy で歌わせる(英語の男声低音を、つまみを動かしながら聴き比べる。Python)| `cd 70_sinsy && uv run serve.py` | 69 |
| 71 | かくす(写真の個人情報を端末の中で隠す静的ページ。素の JS)| [`71_kakusu/index.html`](https://kilphis.github.io/hundred-challenge/71_kakusu/index.html) | 70 |
| 72 | うたふ(英語の歌の「つなぐ・伸ばす・落とす」記号を歌詞に付ける。ruby.wasm)| `cd 72_utafu && ./run.sh` | 71 |
| 73 | X ゲート(x.com の入口に、ジト目の娘のいるゲートページを挟む。目的と時間を答えると入れる。Chrome・Firefox の拡張。Gleam → JS)| `cd 73_x_gate && ./build.sh` → `dist/chrome` を拡張として読み込む | 72 |
| 74 | しらゆきを歩かせる(ドット絵の少女を骨と IK で歩かせる。Godot 4.7)| `cd 74_shirayuki && ./run.sh` | 73 |
| 75 | Kaggle に挑む(手首センサの波形から動作を判別する CMI。共立の医学・スポーツデータの本を読みながら。R + qmd)| `cd 75_kaggle_cmi && ./submit.sh`(提出。データは `data/` に取得してから) | 74 |
| 76 | 打鍵ゴルフ(Latex Suite 風のスニペットの辞書で、お題の式を最少打鍵で打つ。OCaml + js_of_ocaml)| `cd 76_keystroke_golf && ./run.sh --open` | 75 |
| 77 | snipflow(Latex Suite 風スニペットで式を打つタイピング。ページ埋め・誘爆よけ・リズム。Rust + GPUI)| `cd 77_snipflow && ./run.sh a`(`b`・`c` も) | 76 |
| 78 | レシート冷蔵庫(レシートの写真から品目と金額を読み取り、写真と見比べて確認する。Swift + SwiftUI + Vision)| `cd 78_receipt_fridge && ./run.sh` | 77 |
| 79 | バタフライ演算クイズ(FFT のバタフライ図と行列の積を対応させる。素の JS)| [`79_butterfly/index.html`](https://kilphis.github.io/hundred-challenge/79_butterfly/index.html) | 78 |
| 80 | 切り貼り予告状(新聞の切り抜き風の書き置きを作り、後から開いた人が読む。Cloudflare Workers + D1)| [`80_chosenjo/chosenjo/index.html`](https://kilphis.github.io/hundred-challenge/80_chosenjo/chosenjo/index.html) | 79 |
| 81 | 余白問答(どの HTML にも疑問を書き込み、手元の Claude に聞く専用ブラウザ。Tauri v2)| `cd 81_yohaku_mondo && ./run.sh` | 80 |
| 82 | 影の長さクイズ(光の向きを変えて影の長さを測り、隠れた図形を当てる。Rust → WASM)| `cd 82_shadow_quiz && ./run.sh` | 81 |
| 83 | ハムクラフト(鼻歌を録音して音程を検出し、5トラックの曲にして WAV・MIDI で書き出す。Svelte 5 + TypeScript)| [`83_hamcraft/web/index.html`](https://kilphis.github.io/hundred-challenge/83_hamcraft/web/index.html) | 82 |
| 84 | お休み(Android アプリを検討しただけで、作らなかった) | — | — |
| 85 | 焼肉マッチング(仲間を部屋に集め、同じ網を囲んで焼いて食べる。Go + WebSocket)| `cd 85_yakiniku_matching && ./run.sh` | 83 |
| 86 | スズメの飛行(自分がスズメになって東京駅の上を飛ぶ。羽ばたきのリズムで飛び方が変わる。TypeScript + three.js + PLATEAU)| `cd 86_sparrow_flight/3d && ./run.sh` | 84 |
| 87 | ドット絵のスズメ(WASD で飛ばす。Python + pygame-ce)| `cd 87_sparrow_dot && ./run.sh` | 85 |
| 88 | 将棋ホスト(自分がホストになって友人と将棋を指す。Rust + axum + WebSocket)| `cd 88_shogi_host && ./run.sh` | 86 |
| 89 | 二人羽織の作文(AI と交互に物語を書く。案は3つ出て、自分の文を挟まないと次が出ない。Python + Textual + Ollama)| `cd 89_futari_haori && ./run.sh` | 87 |
| 90 | トーナメント表(自分がホストになって友人とトーナメントを開く。じゃんけん・メイクテン・単語クイズ。Gleam + WebSocket)| `cd 90_tournament && ./run.sh` | 88 |
| 91 | 本棚(借りている本を SQL で問う。SQLite を WASM でブラウザ内で動かす)| [`91_bookshelf_sql/index.html`](https://kilphis.github.io/hundred-challenge/91_bookshelf_sql/index.html) | 89 |
| 92 | 喫茶店(バリスタになって客の注文を作って出す。Odin + raylib)| `cd 92_kissaten/game && ./run.sh` | 90 |
| 93 | 火守(焚き火をモンスターから守るアクション。Dart + Flame)| `cd 93_himori/game && ./run.sh` | 91 |
| 94 | 影当てクイズ(3D モデルの影を見て、何かを4択で当てる)| [`94_shadow_guess/index.html`](https://kilphis.github.io/hundred-challenge/94_shadow_guess/index.html) | 92 |
| 95 | ボール当ておに バトルロワイヤル(ボールを蹴って当てる。ライフ3、最後の1人が勝ち。PlayCanvas + Cloudflare Workers)| `cd 95_ball_oni && ./run.sh` | 93 |

ブラウザで動く日は表のリンクから遊べる(GitHub Pages)。

フォント `14_farm/assets/font.ttf`・`15_kibasen/web/font.ttf` は PlemolJP(SIL Open Font License 1.1)。
