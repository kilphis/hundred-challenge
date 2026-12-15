## 歩きの調整値(単位はドット・秒・ラジアン)。調整はこのファイルだけ見れば済む。

const WALK_SPEED := 90.0     # 歩く速さ(ドット/秒)
const RUN_SPEED := 190.0     # Shift で走る速さ
const ACCEL := 260.0         # 速さの変わりやすさ
const SLOW := 0.2            # S キーのスローの倍率

const STEP := 46.0           # 1歩の長さ(足が地面にいる間に体が進む距離)。長いと脚が開きすぎて X や開脚に見える
const RUN_STEP := 70.0       # 走るときの1歩
const LIFT := 7.0            # 振り出す足を持ち上げる高さ(高いと膝が腰の高さまで上がる)
const RUN_LIFT := 12.0
const DROP := 8.0            # 歩くとき腰を沈める量(脚が前後に届くように。膝が伸びきらない)
const IDLE_DROP := 1.5       # 立っているときの沈み(膝がまっすぐ伸びきって跳ねないように)
const BOB := 2.0             # 腰の上下(着地の瞬間が低い)
const HIP_SWAY := 0.03       # 腰のひねり
const LEAN := 0.06           # 歩くときの前傾(走ると倍)
const ARM_SWING := 0.22      # 腕の振り(肩の角度)。正面向きの絵なので大きく振ると横に突き出して見える
const RUN_ARM := 0.5         # 走るときの腕の振りの増え方(1 + RUN_ARM × 走り度)
const ELBOW := 0.18          # 肘の曲げ(歩くとき)
const ELBOW_SWING := 0.35    # 前に振った腕の肘をさらに曲げる量
const BREATH := 0.0          # 立っているときの呼吸(胸の傾き)。0.012 だと1ドット未満の動きで輪郭がちらつくので止めた

const SCREEN_W := 800.0      # 画面の端で反対側へ回り込む
const MARGIN := 70.0
