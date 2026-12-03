## 調整する数値はここだけ。
const
  # 試合
  StonesPerTeam* = 8
  TeamName* = ["赤", "緑"]
  Human* = 1              # 1 = 後攻(有利)、0 = 先攻

  # 氷(px)
  ScreenW* = 1280
  ScreenH* = 720
  SheetTop* = 62.0        # 上下の壁。石は跳ね返る
  SheetBottom* = 522.0
  HackX* = 90.0           # 投げる場所
  HogX* = 560.0           # ここまで届かなかった石は消える
  BackX* = 1200.0         # 奥の壁。石は跳ね返る
  CenterY* = 292.0
  EpsMax* = 240           # 円をどこまで広げるか(px)
  StoneR* = 18.0

  # 石の動き
  Friction* = 110.0       # 減速(px/s²)。小さいほどよく滑る
  Curl* = 20.0            # 曲がりの強さ
  Bounce* = 0.92          # ぶつかったときの跳ね返り

  # 投げ方
  PullMax* = 320.0        # 引っぱれる長さ(px)
  ReachMax* = 1250.0      # いっぱいに引いたとき滑る距離
  Guide* = 0.55           # 予想の線を道のりのどこまで見せるか(0〜1)

  # フィルトレーション(円を広げて穴を数える)にかける秒数
  MeasureSec* = 1.6
  FinalSec* = 6.0

  # CPU
  CpuTries* = 160         # 頭の中で試し投げする回数
  CpuAngleErr* = 0.010     # 手元のぶれ(rad)
  CpuReachErr* = 20.0      # 力加減のぶれ(px)
