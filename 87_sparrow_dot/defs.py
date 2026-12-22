"""調整値。手触りを変えたいときはここだけ読めばよい。単位は低解像度 (320x180) の px と秒。"""

W, H = 320, 180          # 内部解像度。窓にはこれを整数倍で拡大する
GROUND_Y = 150           # 地面の線
CEILING_Y = 14           # 飛べる高さの上限
BIRD_HALF_H = 7          # 鳥の足元までの距離(着地の判定)

# 重力と羽ばたき
GRAVITY = 140.0
FLAP_LIFT_DOWN = 560.0   # 打ち下ろしの揚力
FLAP_LIFT_UP = 260.0     # 振り上げの揚力
FLAP_FPS = 12.0          # パタパタの速さ
FLAP_MIN_TIME = 0.30     # 一瞬押しても「バタッ」と最低これだけは羽ばたく
FLAP_MAX_RISE = 85.0     # 上昇速度の上限
FLAP_ACCEL_X = 130.0     # 羽ばたき中の前進の加速
FLAP_MAX_SPEED = 70.0    # 羽ばたきだけで出せる速さ

# 翼を畳んだ滑空(ヒューン)
FOLD_TIME = 0.07         # 畳み始めの1コマ
OPEN_TIME = 0.07         # 翼を開く1コマ
GLIDE_SINK_MAX = 60.0    # 滑空中の落下速度の上限
GLIDE_GAIN_X = 90.0      # 降りながら前に加速する量
GLIDE_MAX_SPEED = 260.0
GLIDE_DRAG = 0.35        # 空気抵抗(遅いときの値。小さいほど伸びる)
GLIDE_DRAG_FAST = 0.10   # 速いときの空気抵抗(弾丸の伸び)
STEER_X = 70.0           # 滑空中に A/D で曲がる加速

# W のタップ=キック(弾丸の発射)
KICK_X = 120.0           # 1回目のキックで足す前向きの速さ
KICK_UP = 45.0           # キックで与える上向きの速さ
KICK_COOLDOWN = 0.22     # この間隔より短い連打は無視
RHYTHM_MIN = 0.30        # 前のキックからこの範囲で押すとコンボ(リズム)
RHYTHM_MAX = 0.90
COMBO_BONUS = 0.25       # コンボ1つごとにキックが強くなる割合
COMBO_MAX = 3
BOOST_TIME = 0.50        # キック直後、羽ばたきの速さ制限を外す時間
# 速いほど翼が揚力を生んで落ちにくい(弾道が flat に伸びる)
LIFT_SPEED = 140.0       # この速さで揚力が最大
LIFT_MAX = 0.88          # 重力を打ち消す最大割合
GLIDE_RISE_DAMP = 2.5    # 速いとき、上昇が止まる速さ(大きいほど早く水平になる)

# S: 急降下
DIVE_GRAVITY = 330.0
DIVE_MAX_FALL = 190.0
DIVE_GAIN_X = 150.0
DIVE_MAX_SPEED = 210.0

# 地上
GROUND_FRICTION = 6.0
TAKEOFF_KICK = -70.0

CAMERA_FOLLOW = 4.0      # カメラの追いつく速さ
CAMERA_LEAD = 0.28       # 速さに応じて前を映す割合
