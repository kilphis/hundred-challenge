package main

// 調整で変わる値と素材の表はここに集める。

SCREEN_W :: 240
SCREEN_H :: 144
SCALE :: 4
DT :: 1.0 / 60.0

DAY_SECONDS :: 90.0
SPAWN_FIRST :: 2.0
SPAWN_START :: 6.0 // 客が来る間隔(秒)。最後は SPAWN_END まで縮む
SPAWN_END :: 3.5
PATIENCE :: 30.0 // 注文してから怒って帰るまで(秒)
EAT_TIME :: 1.4
WALK_SPEED :: 62.0 // バリスタ(px/秒)
CUST_SPEED :: 48.0

// 点の判定(セルの外へ出さない)
PLAY_MIN_X :: 8.0
PLAY_MAX_X :: 232.0
PLAY_MIN_Y :: 44.0
PLAY_MAX_Y :: 140.0

// 仕上がり
BREW_PERFECT :: 0.07 // ゲージの中心からこの幅以内で完璧
BREW_GOOD :: 0.17
COINS_BASE :: 10
COINS_PERFECT :: 10
COINS_FAST :: 5 // 我慢が半分以上残っていた
COINS_COMBO :: 2 // 連続提供 1 回あたり(最大 5 回ぶん)

Item :: enum u8 {
	None,
	Coffee,
	Latte,
	Cake,
	Pudding,
}

ITEM_ICON := [Item]string {
	.None    = "",
	.Coffee  = "assets/food/coffee.png",
	.Latte   = "assets/food/latte.png",
	.Cake    = "assets/food/cake.png",
	.Pudding = "assets/food/pudding.png",
}

// 盛り付け(トッピング)。1・2・3 キーで載せる
Topping :: enum u8 {
	None,
	Strawberry,
	Cookie,
	Cream,
}

TOP_ICON := [Topping]string {
	.None       = "",
	.Strawberry = "assets/food/strawberry.png",
	.Cookie     = "assets/food/cookie.png",
	.Cream      = "assets/food/cream.png",
}

TOP_CHANCE_START :: 0.25 // 客の注文にトッピングが付く確率(1 日の始め → 終わり)
TOP_CHANCE_END :: 0.65
TOP_TWO :: 0.3 // トッピングが付くとき 2 つになる確率
PATIENCE_TOP :: 8.0 // トッピング 1 つにつき我慢が増える秒数
COINS_TOP :: 5

// 盛り付け台(左下の床。四角い机 2 つ)
PLATE_X :: 16.0
PLATE_Y :: 92.0

Station_Kind :: enum {
	Machine,
	Case,
}

Station :: struct {
	x:     f32, // 絵の左端(カウンター上)
	kind:  Station_Kind,
	item:  Item,
	speed: f32, // 淹れるゲージの速さ(往復/秒)。Machine のみ
}

STATIONS := [?]Station {
	{x = 4, kind = .Machine, item = .Coffee, speed = 0.9},
	{x = 28, kind = .Machine, item = .Latte, speed = 1.4},
	{x = 52, kind = .Case, item = .Cake},
	{x = 76, kind = .Case, item = .Pudding},
}
STATION_STAND_Y :: 70.0 // 機械の前に立つ高さ

// 丸テーブルの左上(32x32 の絵)
TABLES := [?][2]f32{{112, 72}, {160, 72}, {136, 100}}

DOOR_X :: 214.0
DOOR_Y :: 46.0

// エフェクトのコマ数など(assets/fx/*.json と同じ値)
Fx_Id :: enum {
	Steam,
	Splash,
	Glint,
	Sparkle,
	Star_Burst,
	Heal,
	Poof,
}

Fx_Info :: struct {
	file: string,
	w, h: f32,
	frames: int,
	fps:  f32,
}

FX_INFO := [Fx_Id]Fx_Info {
	.Steam      = {"assets/fx/steam_rise.png", 16, 32, 8, 10},
	.Splash     = {"assets/fx/splash.png", 32, 32, 6, 12},
	.Glint      = {"assets/fx/glint.png", 24, 24, 5, 14},
	.Sparkle    = {"assets/fx/sparkle_a.png", 16, 16, 4, 12},
	.Star_Burst = {"assets/fx/star_burst.png", 32, 32, 6, 12},
	.Heal       = {"assets/fx/heal.png", 32, 40, 8, 12},
	.Poof       = {"assets/fx/poof.png", 40, 40, 7, 12},
}

Snd :: enum {
	Ok,
	Click,
	Error,
	Coin,
	Heal,
	Correct,
	Wrong,
	Start,
	Time_Up,
	Win,
	Combo1,
	Combo3,
	Step,
}

SND_FILE := [Snd]cstring {
	.Ok      = "assets/sfx/ui_ok.wav",
	.Click   = "assets/sfx/ui_click.wav",
	.Error   = "assets/sfx/ui_error.wav",
	.Coin    = "assets/sfx/get_coin.wav",
	.Heal    = "assets/sfx/get_heal.wav",
	.Correct = "assets/sfx/game_correct.wav",
	.Wrong   = "assets/sfx/game_wrong.wav",
	.Start   = "assets/sfx/game_start.wav",
	.Time_Up = "assets/sfx/game_timeup.wav",
	.Win     = "assets/sfx/game_win.wav",
	.Combo1  = "assets/sfx/combo_1.wav",
	.Combo3  = "assets/sfx/combo_3.wav",
	.Step    = "assets/sfx/move_step_wood.wav",
}

CUSTOMER_SHEETS := [?]string{"assets/chars/cust0.png", "assets/chars/cust1.png", "assets/chars/cust2.png"}
