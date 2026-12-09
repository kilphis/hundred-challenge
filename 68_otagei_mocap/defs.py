"""調整する値はここに集める。"""
URL = "https://www.youtube.com/watch?v=IVw4-YYt0D4"  # GinyuforcE「ロマンス」講座
VIDEO = "video/src.mp4"
START, END = 36.0, 57.0      # 切り出す区間(秒)。変えたら ./run.sh --redo

POSE = "out/pose.npz"
RRD = "out/mocap.rrd"

MIN_SCORE = 0.3              # これより自信がない関節は前後のコマから埋める
SMOOTH = (0.2, 0.6, 0.2)     # 前・今・次の混ぜ具合。強くすると速い振りが小さくなる

STICK = 1.3                  # 棒の長さ(ひじ→手首を1とする)
TRAIL_SEC = 0.5              # 光の残像が消えるまで
SCULPT_SEC = 3.0             # 3D で奥へ流す長さ
SCULPT_DEPTH = 260.0         # 3D の1秒ぶんの奥行き
SUB = 5                      # コマの間を何分割してなめらかにつなぐか
COLORS = {"left": (40, 220, 255), "right": (255, 60, 190)}  # 踊る人の左手・右手

# --- 紙人形 ---
DOLL_CHAR = "B"              # "A" ロングヘア / "B" ボブ+サイドポニー
DOLL_LEN = {"spine": 13, "waist": 6, "neck": 11, "shoulder": 5, "hip": 2.5,
            "upper": 6.2, "fore": 5, "thigh": 6, "shin": 5}  # 手足を変えたら make_parts.js も
NECK_MAX = 25                # 首が上体から傾ける角度の上限(度)
# 紙の重なり順(大きいほど手前)。差を広げると、回したときに紙どうしが離れて見える
LAYERS = {"hairback": -0.9, "thigh": -0.6, "shin": -0.5, "torso": 0.0, "skirt": 0.1,
          "head": 0.6, "upper": 0.9, "fore": 1.2, "stick": 1.5}

# --- 半円のステージのアイドルと、その手前に並ぶファン(stage.py) ---
FANS = 5
FAN_GAP = 27                 # ファンの横の間隔(ドット単位。人形の幅は約25)
ROW_Z = -46                  # ファンの列の位置(ステージの中心から客席側へ)
ROW_BEND = 0.006             # 列の両端をステージ側へ曲げる度合い(0 でまっすぐ)
STAGE_R, STAGE_H = 30, 3     # 半円ステージの半径と高さ
IDOL_Z = -1                  # アイドルが立つ位置(ステージの平らな縁が z=6)
FAN_CHAR, IDOL_CHAR = "B", "A"
FAN_TURN = 0.5               # ファンがアイドルへ向く度合い(0=まっすぐ前、1=アイドルを真正面に見る)
FAN_LAG = 4                  # ファン1人ごとの動きのずれ(コマ)。0 で完全にそろう
FAN_COLORS = [{"left": (40, 220, 255), "right": (255, 60, 190)},
              {"left": (120, 255, 60), "right": (255, 150, 30)},
              {"left": (255, 230, 40), "right": (170, 90, 255)},
              {"left": (255, 70, 70), "right": (70, 255, 200)},
              {"left": (80, 120, 255), "right": (255, 255, 120)}]
IDOL_BEAT = 2.0              # アイドルが跳ねる速さ(回/秒)
FAN_SERVICE = [0, 1, 2, 3, 4, 3, 2, 1]   # アイドルが目を向けるファンの順(全体で1周)
# カメラは1台。SHOTS を順に切り替える(全部終わったら先頭へ戻る)。
# sec=その画面の長さ(秒)、radius/height=アイドルの中心からの距離と高さ(height 負が上)、
# start=最初の向き(度、180 が客席の後ろ)、spin=回る速さ(度/秒、0 で定点、負は逆回り)
SHOTS = [{"sec": 4, "radius": 125, "height": -72, "start": 180, "spin": 0},     # 客席の後ろから定点
         {"sec": 5, "radius": 85, "height": -50, "start": 180, "spin": 40},     # 高く遠く、ゆっくり回る
         {"sec": 3, "radius": 40, "height": 8, "start": 150, "spin": -50},      # 低く近く、逆回り
         {"sec": 4, "radius": 70, "height": -20, "start": 0, "spin": 0}]        # ステージ側から定点
