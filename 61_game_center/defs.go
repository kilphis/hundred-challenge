package main

// 調整で変わる数値・品目・文言はここに集める。仕組みのコードはここを参照するだけ。

// ---- 時間 ----
const (
	OpenMinute   = 10 * 60 // 10:00 開店
	CloseMinute  = 24 * 60 // 24:00 閉店
	TPS          = 60
	MinPerTick1x = 1.0 / 30.0 // 1倍速で1ティックに進むゲーム内の分(1分 = 0.5 秒、1日 = 7分)
	WalkTiles    = 2.2        // 客が1分に歩くマス数
	LastEntry    = 23 * 60    // これ以降は新しい客が来ない
)

// ---- お金 ----
const (
	StartMoney    = 600_000
	RentPerTile   = 120    // 1マス1日の家賃
	SellRatio     = 0.5    // 売ると買値の何割が戻るか
	ExpandBase    = 60_000 // 床を1列広げる基本の値段(広いほど高い)
	ExpandPerTile = 900    // 床が1マス増えるごとの上乗せ
	MaxFloor      = 24
	VendingPrice  = 130
	VendingMargin = 60 // 自販機1本の儲け
	ChangeRadius  = 7  // 両替機がこれより遠いと不満
	DecorRadius   = 3  // 観葉植物が効く範囲
	BenchStamina  = 35 // ベンチで回復する体力
)

// ---- 評判 ----
const (
	RepStart  = 2.5
	RepWeight = 0.04  // 帰る客1人が評判を動かす重み
	SpawnBase = 0.018 // 評判★2.5・ピーク時の、台1台・1分あたりの来客
	SpawnSat  = 40.0  // 台が増えても来客が頭打ちになる台数
)

type Genre int

const (
	GFighter Genre = iota
	GShooter
	GPuzzle
	GRhythm
	GPinball
	GCrane
	GRacing
	GDance
	GMedal
	GHockey
	GPhoto
	GBigCrane
	GChange
	GVending
	GBench
	GPlant
	GenreCount
)

type Kind int

const (
	KindGame    Kind = iota // 遊ぶ台
	KindCrane               // 景品が出る台
	KindService             // 両替機・自販機
	KindBench
	KindDecor
)

type MachineDef struct {
	ID       string
	Name     string
	Kind     Kind
	W, H     int     // 足場(反転前)
	ImgH     int     // 画像1コマの高さ
	Cost     int     // 買値(新作はこれに上乗せ)
	Upkeep   int     // 1日の電気代・保守
	Price    int     // 料金の初期値
	RefPrice int     // 客が「ふつう」と思う値段
	PlayMin  float64 // 1プレイの分
	HalfLife float64 // 人気が半分になる日数(飽き)
	Fun      float64 // 楽しさの基本
	Color    uint32  // 画像が無いときの箱の色
	Unlock   float64 // 必要な評判(★)
}

var Machines = [GenreCount]MachineDef{
	GFighter:  {"fighter", "対戦格闘", KindGame, 1, 1, 56, 90_000, 900, 100, 100, 4.0, 9, 1.0, 0xd83a3aff, 0},
	GShooter:  {"shooter", "シューティング", KindGame, 1, 1, 56, 80_000, 800, 100, 100, 5.0, 11, 0.95, 0x3a6ad8ff, 0},
	GPuzzle:   {"puzzle", "落ち物パズル", KindGame, 1, 1, 40, 55_000, 500, 100, 100, 6.0, 16, 0.85, 0x3ab85aff, 0},
	GRhythm:   {"rhythm", "太鼓リズム", KindGame, 1, 1, 52, 130_000, 1200, 100, 100, 3.5, 10, 1.1, 0xf08a28ff, 2.8},
	GPinball:  {"pinball", "ピンボール", KindGame, 1, 1, 48, 70_000, 700, 100, 100, 4.5, 18, 0.85, 0xe8c838ff, 0},
	GCrane:    {"crane", "クレーン", KindCrane, 1, 1, 60, 110_000, 900, 100, 100, 1.5, 30, 0.8, 0xf080c0ff, 0},
	GRacing:   {"racing", "レース", KindGame, 2, 1, 56, 210_000, 1800, 200, 200, 5.0, 12, 1.15, 0xa02828ff, 3.0},
	GDance:    {"dance", "ダンス", KindGame, 2, 1, 60, 260_000, 2200, 200, 200, 4.0, 10, 1.2, 0xc858e8ff, 3.4},
	GMedal:    {"medal", "メダル落とし", KindGame, 2, 1, 56, 280_000, 2600, 100, 100, 9.0, 40, 0.95, 0xd8b030ff, 2.6},
	GHockey:   {"hockey", "エアホッケー", KindGame, 2, 1, 36, 120_000, 900, 200, 200, 4.0, 25, 1.05, 0x58c8e8ff, 2.2},
	GPhoto:    {"photo", "プリントシール機", KindGame, 2, 1, 64, 300_000, 2400, 400, 400, 5.0, 20, 1.2, 0xf8b8d8ff, 3.2},
	GBigCrane: {"bigcrane", "大型クレーン", KindCrane, 2, 1, 64, 240_000, 1800, 200, 200, 1.8, 35, 0.95, 0x8848c8ff, 3.6},
	GChange:   {"change", "両替機", KindService, 1, 1, 48, 25_000, 200, 0, 0, 0.6, 0, 0, 0xa0a0b0ff, 0},
	GVending:  {"vending", "自販機", KindService, 1, 1, 52, 30_000, 300, 0, 0, 0.8, 0, 0, 0xe0e0f0ff, 0},
	GBench:    {"bench", "ベンチ", KindBench, 1, 1, 28, 8_000, 0, 0, 0, 6, 0, 0, 0x8a6040ff, 0},
	GPlant:    {"plant", "観葉植物", KindDecor, 1, 1, 40, 5_000, 0, 0, 0, 0, 0, 0, 0x40a050ff, 0},
}

// ---- 景品(クレーン) ----
type PrizeDef struct {
	Name    string
	Cost    int     // 原価
	Attract float64 // 欲しさ
	Big     bool    // 大型クレーン向き
}

var Prizes = []PrizeDef{
	{"小さいクマ", 250, 0.8, false},
	{"ネコのぬいぐるみ", 400, 1.0, false},
	{"お菓子の箱", 180, 0.65, false},
	{"フィギュア", 900, 1.3, false},
	{"大きいぬいぐるみ", 1600, 1.5, true},
	{"高級腕時計(?)", 4500, 2.2, true},
}

const (
	CraneRateMin  = 0.02
	CraneRateMax  = 0.40
	CraneRateInit = 0.10
)

// ---- 客 ----
type CustDef struct {
	ID       string
	Name     string
	Budget   [2]int      // 財布の幅
	Sens     float64     // 値段への敏感さ(大きいほど高い台を避け、高いと不満)
	Novelty  float64     // 新作好き
	Patience float64     // 並んで待てる分
	Stamina  float64     // 遊び続けられる分
	Hours    [24]float64 // 時間帯ごとの来やすさ(0〜1)
	Pref     [GenreCount]float64
	Weekend  float64 // 土日の倍率
}

func hours(peaks ...[3]float64) (h [24]float64) {
	// peaks: {中心の時, 幅, 高さ} の山を重ねる
	for i := 0; i < 24; i++ {
		v := 0.0
		for _, p := range peaks {
			d := (float64(i) - p[0]) / p[1]
			v += p[2] / (1 + d*d)
		}
		if v > 1 {
			v = 1
		}
		h[i] = v
	}
	return
}

func prefs(m map[Genre]float64) (p [GenreCount]float64) {
	for i := range p {
		p[i] = 0.25
	}
	for g, v := range m {
		p[g] = v
	}
	return
}

const (
	CStudent = iota
	CSchoolgirl
	COffice
	CKid
	CGamer
	CElder
	CustCount
)

var Custs = [CustCount]CustDef{
	CStudent:    {"student", "学生", [2]int{600, 1500}, 1.4, 1.0, 12, 60, hours([3]float64{17, 2, 1}, [3]float64{13, 2, 0.3}), prefs(map[Genre]float64{GFighter: 1.2, GShooter: 0.8, GRhythm: 1.0, GCrane: 0.7, GRacing: 0.9, GHockey: 0.6, GDance: 0.6}), 1.6},
	CSchoolgirl: {"schoolgirl", "学生", [2]int{700, 1500}, 1.3, 0.9, 14, 55, hours([3]float64{17, 2, 1}, [3]float64{14, 2, 0.3}), prefs(map[Genre]float64{GPhoto: 1.4, GCrane: 1.1, GRhythm: 1.0, GDance: 1.0, GHockey: 0.7, GBigCrane: 1.0, GPuzzle: 0.5}), 1.6},
	COffice:     {"office", "会社員", [2]int{1500, 5000}, 0.6, 0.6, 8, 45, hours([3]float64{20, 2, 1}, [3]float64{12.5, 0.8, 0.5}), prefs(map[Genre]float64{GShooter: 1.0, GRacing: 1.1, GMedal: 0.8, GPuzzle: 0.9, GFighter: 0.6, GPinball: 0.7, GBigCrane: 0.5}), 0.7},
	CKid:        {"kid", "子ども連れ", [2]int{800, 2000}, 1.0, 0.7, 10, 50, hours([3]float64{14, 3, 1}), prefs(map[Genre]float64{GCrane: 1.2, GHockey: 1.1, GMedal: 1.0, GRacing: 0.7, GPinball: 0.6, GBigCrane: 1.0, GDance: 0.5}), 2.2},
	CGamer:      {"gamer", "ゲーマー", [2]int{1500, 4500}, 0.7, 1.6, 20, 90, hours([3]float64{21, 3, 1}, [3]float64{15, 3, 0.5}), prefs(map[Genre]float64{GFighter: 1.3, GShooter: 1.2, GRhythm: 1.1, GDance: 0.9, GPuzzle: 0.8, GPinball: 0.6}), 1.2},
	CElder:      {"elder", "お年寄り", [2]int{1200, 3500}, 0.9, 0.3, 18, 80, hours([3]float64{11, 2, 1}, [3]float64{15, 2, 0.6}), prefs(map[Genre]float64{GMedal: 1.5, GPinball: 0.9, GPuzzle: 0.9, GCrane: 0.4}), 1.0},
}

// ---- 立地(1号店・2号店…) ----
type Location struct {
	Name    string
	Mix     [CustCount]float64 // 客の種類の混ざり方
	Traffic float64            // 人通り
	Cost    int                // 出店の値段
	W, H    int                // 最初の床
}

var Locations = []Location{
	{"商店街店", [CustCount]float64{1, 0.8, 0.8, 1, 1, 1}, 1.0, 0, 9, 8},
	{"駅前店", [CustCount]float64{0.7, 0.7, 2.0, 0.4, 1.3, 0.4}, 1.25, 1_500_000, 8, 8},
	{"学生街店", [CustCount]float64{2.0, 2.0, 0.3, 0.3, 1.2, 0.2}, 1.1, 2_500_000, 8, 9},
	{"郊外モール店", [CustCount]float64{0.6, 0.6, 0.4, 2.5, 0.6, 1.6}, 1.4, 4_000_000, 10, 10},
}

// ---- 新作 ----
const (
	ReleaseEvery = 3    // 何日ごとに新作が出るか(±1)
	NewPremium   = 0.35 // 新作の買値の上乗せ(割合)
)

// 新作の名前の部品(架空)
var TitleA = []string{"ブレイズ", "ネオン", "スチール", "ギャラクシー", "サンダー", "ミラージュ", "クリムゾン", "ハイパー", "ルナ", "ソニック", "メガ", "アストロ", "ドラゴン", "ピクセル", "ターボ", "シャドウ"}
var TitleB = map[Genre][]string{
	GFighter:  {"ナックル", "ファイターズ", "バウト", "ストライク", "拳魂"},
	GShooter:  {"ストライカー", "フォース", "ウイング", "レイ", "ブラスター"},
	GPuzzle:   {"ブロックス", "パネル", "ドロップ", "ぷにぷに", "ジュエル"},
	GRhythm:   {"ビート", "太鼓祭", "グルーヴ", "リズム", "ドンドン"},
	GPinball:  {"ピンボール", "バンパー", "フリッパー"},
	GCrane:    {"キャッチャー", "クレーン", "つかみ屋"},
	GRacing:   {"ラリー", "ドリフト", "GP", "ハイウェイ"},
	GDance:    {"ステップ", "ダンサー", "フロア"},
	GMedal:    {"フォーチュン", "ジャックポット", "メダルランド"},
	GHockey:   {"ホッケー", "スマッシュ", "パック"},
	GPhoto:    {"ショット", "フレーム", "キラリ"},
	GBigCrane: {"ジャンボ", "ギガキャッチャー", "ビッグハンド"},
}
var TitleC = []string{"", "", "II", "III", "EX", "2", "DX", "ZERO", "X"}

// ---- 客のひとこと(日報に出す) ----
var Voices = map[string]string{
	"expensive": "高すぎ…",
	"wait":      "待たされた",
	"nowin":     "クレーンが全然取れない",
	"win":       "景品とれた!",
	"change":    "両替機が遠い",
	"new":       "新作が楽しかった",
	"bored":     "やりたい台がない",
	"fun":       "楽しかった",
	"tired":     "疲れた、座りたい",
	"broke":     "お金を使い切った",
}
