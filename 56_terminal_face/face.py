# /// script
# requires-python = ">=3.11,<3.13"
# dependencies = ["mediapipe", "opencv-python-headless", "pillow", "numpy"]
# ///
"""カメラの表情でターミナルの顔を動かす。顔はいつも正面のまま。

  uv run face.py            # カメラで動かす(q で終わる)
  uv run face.py --debug    # 下に 顔の向き(yaw/pitch)・口・目・fps を出す
  uv run face.py --demo     # カメラなしで、口と目を勝手に動かす
  uv run face.py --look     # ドット絵の顔(氷の目と紫の唇)。形と色は looks.py

顔のデザイン: 画面いっぱいに、大きな目2つと大きな口だけ。輪郭は描かない。
目は白目+黒目+ハイライトで、まばたきすると上下につぶれ、閉じきると弧になる。
口は黙っていると笑った弧、しゃべると下へ D 字に開き、中に舌が見える。

元の顔が使う値は MediaPipe Face Landmarker の blendshape のうち5つだけ(--look の顔は express.py の値も使う):
  jawOpen(口の開き) / eyeBlinkLeft / eyeBlinkRight(まばたき) / eyeWideLeft / eyeWideRight(見開き)
首の向き(yaw/pitch)は描画に使わない。だから横を向いても画面の顔は正面のまま。
目は左右別々に動く(ウインクが出る)。画面は鏡の向きで、本人の左目が画面の左。
ただし首を 10° より横に向けると奥の目が隠れて「閉じている」と誤判定されやすいので、
そのときだけ左右を小さい方(= よく見えている方の目)にそろえる。
"""

import argparse
import math
import os
import select
import shutil
import sys
import termios
import time
import tty
import urllib.request
from dataclasses import dataclass, field, replace

from PIL import Image, ImageDraw

from express import POSES, Expr, express, raw_values
from looks import LOOKS, draw_look

MODEL_URL = (
    "https://storage.googleapis.com/mediapipe-models/face_landmarker/"
    "face_landmarker/float16/1/face_landmarker.task"
)
MODEL_PATH = os.path.expanduser("~/.cache/termtoys/face_landmarker.task")

# 目の閉じ具合: 生の eyeBlink を [BLINK_LO, BLINK_HI] で 0〜1 に引き伸ばす。
BLINK_LO, BLINK_HI = 0.25, 0.45
# ウインク判定(Winks クラス): MediaPipe は左右の目が連動しやすく、速いウインクだと
# 閉じた目でも 0.25〜0.36、反対の目も 0.17〜0.23 まで上がる(2026-12-03 の録画)。
# そこで目ごとに「開いているときの値」(基準)を覚え、基準からの上がり分で比べる:
#   片方の上がり分 >= WINK_RISE かつ 反対の上がり分の WINK_RATIO 倍以上 → ウインク
# 両目のまばたきや下を見たときは左右が同じくらい上がるので、ウインクにならない
WINK_RISE, WINK_RATIO = 0.12, 1.4
WINK_KEEP_RISE, WINK_KEEP_RATIO = 0.07, 1.2  # 一度ウインクになったら、これを下回るまで続ける
WINK_HOLD = 0.15  # 秒。パチッと一瞬でも見えるよう、閉じた目を最低これだけ保つ
BASE_MAX = 0.2    # 基準(開いているときの値)の上限
# 閉じ具合がこれを超えたら、つぶれただ円ではなく「閉じた弧」に切り替える
CLOSED_AT = 0.75
# 見開き: 生の eyeWide(左右の平均)を [WIDE_LO, WIDE_HI] で 0〜1 に引き伸ばす。
# 見開くと白目が大きく、黒目が小さくなる(びっくり顔)
WIDE_LO, WIDE_HI = 0.05, 0.35
# これより首を横に向けたら、奥の目の誤判定を避けて左右を小さい方にそろえる
# 25° では足りなかった(2026-12-03: 横を向くだけで片目が閉じた)。少し向いただけでも奥の目は
# 細く写って値が上がり、左右の比で判定すると「ウインク」に見えるため、ウインクは正面付近に限る
WINK_MAX_YAW = 10.0

WHITE = (245, 245, 250)
PUPIL = (25, 22, 40)      # 真っ黒(0,0,0)は「地色」扱いで塗られないので少しだけ色を持たせる
LIP = (255, 120, 150)
MOUTH = (110, 20, 45)
TONGUE = (255, 95, 120)


@dataclass
class Face:
    jaw: float = 0.0    # 0=閉じ 1=大きく開く
    blink_l: float = 0.0  # 画面の左の目。0=開き 1=閉じ
    blink_r: float = 0.0  # 画面の右の目
    raw_l: float = 0.0    # MediaPipe の生の値(表示用)。画面の左の目のもの
    raw_r: float = 0.0
    wide: float = 0.0     # 見開き。0=ふつう 1=大きく見開く
    raw_wide: float = 0.0
    yaw: float = 0.0    # 度。表示用(描画には使わない)
    pitch: float = 0.0
    found: bool = False
    ex: Expr = field(default_factory=Expr)  # 口角・眉・視線など(--look の顔だけが使う)


# ---------- 入力: カメラ ----------

class Camera:
    def __init__(self, index: int, swap_eyes: bool = False):
        self.swap_eyes = swap_eyes
        import cv2
        import mediapipe as mp
        from mediapipe.tasks.python import BaseOptions, vision

        if not os.path.exists(MODEL_PATH):
            os.makedirs(os.path.dirname(MODEL_PATH), exist_ok=True)
            print("顔のモデルを取得中(初回だけ, 約4MB)...", file=sys.stderr)
            urllib.request.urlretrieve(MODEL_URL, MODEL_PATH)

        self.cv2, self.mp = cv2, mp
        self.cap = cv2.VideoCapture(index)
        if not self.cap.isOpened():
            sys.exit("カメラを開けない。システム設定 > プライバシー > カメラ で端末(Ghostty)を許可する")
        opts = vision.FaceLandmarkerOptions(
            base_options=BaseOptions(model_asset_path=MODEL_PATH),
            running_mode=vision.RunningMode.VIDEO,
            num_faces=1,
            output_face_blendshapes=True,
            output_facial_transformation_matrixes=True,
        )
        self.lm = vision.FaceLandmarker.create_from_options(opts)
        self.t0 = time.monotonic()
        self.winks = Winks()
        self.raw_ex: dict = {}
        self.neutral: dict = {}

    def read(self) -> Face | None:
        ok, frame = self.cap.read()
        if not ok:
            return None
        rgb = self.cv2.cvtColor(frame, self.cv2.COLOR_BGR2RGB)
        img = self.mp.Image(image_format=self.mp.ImageFormat.SRGB, data=rgb)
        res = self.lm.detect_for_video(img, int((time.monotonic() - self.t0) * 1000))
        if not res.face_blendshapes:
            return Face(found=False)
        bs = {c.category_name: c.score for c in res.face_blendshapes[0]}
        m = res.facial_transformation_matrixes[0]
        # 顔の正面方向 = 回転行列の第3列。カメラ正対で (0,0,1)
        fx, fy, fz = m[0][2], m[1][2], m[2][2]
        yaw = math.degrees(math.atan2(fx, fz))
        # eyeBlinkLeft = 本人の左目。画面は鏡の向きなので、本人の左目を画面の左に出す
        raw_l, raw_r = bs.get("eyeBlinkLeft", 0.0), bs.get("eyeBlinkRight", 0.0)
        if self.swap_eyes:
            raw_l, raw_r = raw_r, raw_l
        bl, br = self.winks.update(raw_l, raw_r, yaw, time.monotonic())
        raw_wide = (bs.get("eyeWideLeft", 0.0) + bs.get("eyeWideRight", 0.0)) / 2
        self.raw_ex = raw_values(bs, self.swap_eyes)
        return Face(
            ex=express(self.raw_ex, self.neutral, yaw),
            jaw=min(bs.get("jawOpen", 0.0) / 0.45, 1.0),
            wide=_clamp01((raw_wide - WIDE_LO) / (WIDE_HI - WIDE_LO)), raw_wide=raw_wide,
            blink_l=bl, blink_r=br, raw_l=raw_l, raw_r=raw_r,
            yaw=yaw,
            pitch=math.degrees(math.atan2(-fy, math.hypot(fx, fz))),
            found=True,
        )

    def calibrate(self) -> None:
        """今の顔を真顔として覚える(c キー)。"""
        self.neutral = dict(self.raw_ex)

    def close(self):
        self.cap.release()
        self.lm.close()


class Demo:
    """カメラなしで口と目を動かす(見た目の確認用)。"""

    def __init__(self, poses: bool = False):
        self.t0 = time.monotonic()
        self.poses = poses

    def read(self) -> Face:
        t = time.monotonic() - self.t0
        talking = (t % 6) < 3.5
        jaw = max(0.0, math.sin(t * 9) * 0.5 + math.sin(t * 4.3) * 0.5) if talking else 0.0
        blink = 1.0 if (t % 3.1) < 0.15 else 0.0
        wink = 1.0 if 4.0 < (t % 9) < 4.8 else 0.0  # ときどき画面の右の目でウインク
        wide = max(0.0, math.sin((t % 9 - 6) / 2 * math.pi)) if 6 < (t % 9) < 8 else 0.0  # ときどき見開く
        time.sleep(1 / 30)
        if self.poses:  # --look のときは、表情の一覧を 2 秒ずつ順に見せる
            _, jaw, ex = POSES[int(t / 2) % len(POSES)]
            return Face(jaw=jaw, blink_l=blink, blink_r=blink, ex=ex, found=True)
        return Face(jaw=jaw, blink_l=blink, blink_r=max(blink, wink), wide=wide, found=True)

    def calibrate(self) -> None:
        pass

    def close(self):
        pass


def _clamp01(x: float) -> float:
    return min(max(x, 0.0), 1.0)


def _blink_level(raw: float) -> float:
    return _clamp01((raw - BLINK_LO) / (BLINK_HI - BLINK_LO))


class Winks:
    """生の eyeBlink(画面の左, 右)から、描く閉じ具合(左, 右)を決める。"""

    def __init__(self):
        self.base = [None, None]  # 目ごとの「開いているときの値」
        self.side = None          # ウインク中の目(0=左, 1=右)
        self.since = 0.0          # ウインクが始まった時刻

    def _track_base(self, i: int, raw: float) -> None:
        b = self.base[i]
        if b is None:
            b = raw
        elif raw < b:
            b += (raw - b) * 0.3   # 下がるときは速く追う
        elif self.side is None:
            b += (raw - b) * 0.01  # 上がるときはゆっくり(ウインク中は動かさない)
        self.base[i] = min(b, BASE_MAX)

    def update(self, raw_l: float, raw_r: float, yaw: float, now: float) -> tuple[float, float]:
        raws = (raw_l, raw_r)
        for i in (0, 1):
            self._track_base(i, raws[i])
        rise = [max(raws[i] - self.base[i], 0.0) for i in (0, 1)]

        def winking(i: int, need_rise: float, ratio: float) -> bool:
            return rise[i] >= need_rise and rise[i] >= ratio * rise[1 - i]

        if abs(yaw) > WINK_MAX_YAW:
            self.side = None  # 横向きでは奥の目が隠れて「閉じ」に見えるので、ウインクは出さない
        elif self.side is not None:
            keep = winking(self.side, WINK_KEEP_RISE, WINK_KEEP_RATIO)
            if not keep and now - self.since >= WINK_HOLD:
                self.side = None
        if self.side is None and abs(yaw) <= WINK_MAX_YAW:
            for i in (0, 1):
                if winking(i, WINK_RISE, WINK_RATIO):
                    self.side, self.since = i, now
                    break

        if self.side is not None:
            return (1.0, 0.0) if self.side == 0 else (0.0, 1.0)
        bl, br = _blink_level(raw_l), _blink_level(raw_r)
        if abs(yaw) > WINK_MAX_YAW:
            bl = br = min(bl, br)
        return bl, br


# ---------- 描画 ----------

def _mouth_shape(d: ImageDraw.ImageDraw, mx: float, my: float, rx: float, top: float, depth: float, fill) -> None:
    """D 字の口: 上は浅いふくらみ(top)、下は深い半だ円(depth)。"""
    d.ellipse((mx - rx, my - top, mx + rx, my + top), fill=fill)
    d.chord((mx - rx, my - depth, mx + rx, my + depth), 0, 180, fill=fill)


def draw(face: Face, W: int, H: int, t: float) -> Image.Image:
    """W x H ドットの RGB 画像に、大きな目2つと大きな口だけを描く。黒は端末の地色。"""
    img = Image.new("RGB", (W, H), (0, 0, 0))
    d = ImageDraw.Draw(img)
    k = 1.0 if face.found else 0.45  # 見失ったら全体を暗くする
    c = lambda rgb: tuple(int(v * k) for v in rgb)

    # 1単位 u: 顔全体(見開いたときで 幅 約81u × 高さ 約72u)が画面に収まる大きさ
    u = min(W / 83, H / 73)
    cx, cy = W / 2, H / 2

    # ---- 目: 白目の縦長だ円 + 黒目 + ハイライト。まばたきで上下につぶれる ----
    # 見開くと白目は大きく、黒目とハイライトは小さくなる
    w = face.wide
    erx, ery = 14 * u * (1 + 0.12 * w), 19 * u * (1 + 0.15 * w)
    ps, hs = 1 - 0.45 * w, 1 - 0.3 * w
    for ex, blink in ((cx - 24 * u, face.blink_l), (cx + 24 * u, face.blink_r)):
        ey = cy - 14 * u
        open_ = 1 - blink
        if blink > CLOSED_AT:
            # 閉じた目: 上に凸の弧(にっこり閉じ)
            lw = max(int(2.5 * u), 1)
            d.arc((ex - erx, ey - 7 * u, ex + erx, ey + 7 * u), 200, 340, fill=c(WHITE), width=lw)
            continue
        box = (int(ex - erx), int(ey - ery), int(ex + erx) + 1, int(ey + ery) + 1)
        bw, bh = box[2] - box[0], box[3] - box[1]
        eye = Image.new("RGB", (bw, bh), c(WHITE))
        ed = ImageDraw.Draw(eye)
        px, py, prx, pry = bw / 2, bh / 2 + 2 * u * (1 - w), 9 * u * ps, 12 * u * ps
        ed.ellipse((px - prx, py - pry, px + prx, py + pry), fill=c(PUPIL))
        hr, hx, hy = 3 * u * hs, px - 3.5 * u * ps, py - 5.5 * u * ps
        ed.ellipse((hx - hr, hy - hr, hx + hr, hy + hr), fill=c(WHITE))
        h = ery * open_
        mask = Image.new("L", (bw, bh), 0)
        ImageDraw.Draw(mask).ellipse((0, bh / 2 - h, bw - 1, bh / 2 + h), fill=255)
        img.paste(eye, box[:2], mask)

    # ---- 口: 閉じると笑った弧、開くと D 字。中に舌 ----
    mx, my, mrx = cx, cy + 14 * u, 21 * u
    depth = face.jaw * 16 * u
    lw = max(int(2.2 * u), 1)
    if depth < 2.5 * u:
        d.arc((mx - mrx, my - 7 * u, mx + mrx, my + 5 * u), 20, 160, fill=c(LIP), width=lw)
        return img
    top = depth * 0.25
    _mouth_shape(d, mx, my, mrx + lw, top + lw, depth + lw, c(LIP))  # 唇(外側)
    inside = Image.new("RGB", (W, H), c(MOUTH))
    tr, tt = mrx * 0.55, my + depth * 0.45  # 舌: 口の底から盛り上がる半だ円
    ImageDraw.Draw(inside).ellipse((mx - tr, tt, mx + tr, tt + 2 * depth), fill=c(TONGUE))
    mask = Image.new("L", (W, H), 0)
    _mouth_shape(ImageDraw.Draw(mask), mx, my, mrx, top, depth, 255)
    img.paste(inside, (0, 0), mask)
    return img


def to_ansi(img: Image.Image) -> str:
    """1マス=上下2ドット。上を前景色、下を背景色にした ▀ で打つ。黒は端末の地色。"""
    W, H = img.size
    px = img.load()
    out = []
    for y in range(0, H - 1, 2):
        line, cur = [], None
        for x in range(W):
            top, bot = px[x, y], px[x, y + 1]
            ton, bon = top != (0, 0, 0), bot != (0, 0, 0)
            if not ton and not bon:
                key, ch = ("reset",), " "
            elif ton and bon and top == bot:
                key, ch = ("fg", top), "█"
            elif ton and bon:
                key, ch = ("fgbg", top, bot), "▀"
            elif ton:
                key, ch = ("fg", top), "▀"
            else:
                key, ch = ("fg", bot), "▄"
            if key != cur:
                if key[0] == "reset":
                    line.append("\x1b[0m")
                elif key[0] == "fg":
                    line.append("\x1b[0m\x1b[38;2;%d;%d;%dm" % key[1])
                else:
                    line.append("\x1b[38;2;%d;%d;%dm\x1b[48;2;%d;%d;%dm" % (*key[1], *key[2]))
                cur = key
            line.append(ch)
        out.append("".join(line) + "\x1b[0m\x1b[K")
    return "\r\n".join(out)


# ---------- ループ ----------

def main() -> None:
    ap = argparse.ArgumentParser(description="カメラの表情でターミナルの顔を動かす(顔は常に正面)")
    ap.add_argument("--demo", action="store_true", help="カメラなしで動かす")
    ap.add_argument("--debug", action="store_true", help="顔の向き・口・目・fps を下に出す")
    ap.add_argument("--camera", type=int, default=0, help="カメラ番号(既定 0)")
    ap.add_argument("--swap-eyes", action="store_true", help="ウインクが逆の目に出るとき、左右を入れ替える")
    ap.add_argument("--look", nargs="?", const="A", choices=list(LOOKS),
                    help="ドット絵の顔にする(記号を省くと A)。付けなければ元の顔")
    args = ap.parse_args()

    src = Demo(poses=bool(args.look)) if args.demo else Camera(args.camera, args.swap_eyes)
    # MediaPipe が stderr に出すログで描画が崩れないよう、描画中は捨てる
    err_fd = os.dup(2)
    devnull = os.open(os.devnull, os.O_WRONLY)
    os.dup2(devnull, 2)
    shown = Face()
    fd = sys.stdin.fileno()
    old = termios.tcgetattr(fd)
    sys.stdout.write("\x1b[?1049h\x1b[?25l\x1b[2J")
    last_size, frames, fps, fps_t = None, 0, 0.0, time.monotonic()
    try:
        tty.setcbreak(fd)
        while True:
            key = sys.stdin.read(1) if select.select([sys.stdin], [], [], 0)[0] else ""
            if key and key in ("q", "\x1b"):
                break
            if key == "c":
                src.calibrate()
            f = src.read()
            if f is None:
                continue
            if f.found:
                # 口は速く、目はそのまま(まばたきは一瞬なので平滑化しない)
                shown.jaw += (f.jaw - shown.jaw) * 0.6
                shown.blink_l, shown.blink_r = f.blink_l, f.blink_r
                shown.raw_l, shown.raw_r = f.raw_l, f.raw_r
                shown.wide += (f.wide - shown.wide) * 0.4  # 見開きは少しなめらかに
                shown.raw_wide = f.raw_wide
                if max(f.blink_l, f.blink_r) > 0.5:  # まばたき中は視線が下にぶれるので、前の視線を保つ
                    f.ex = replace(f.ex, gaze_x=shown.ex.gaze_x, gaze_y=shown.ex.gaze_y)
                shown.ex.follow(f.ex)
                shown.yaw, shown.pitch, shown.found = f.yaw, f.pitch, True
            else:
                shown.found = False  # 見失ったら最後の表情のまま、全体を暗くする

            cols, rows = shutil.get_terminal_size((80, 24))
            if (cols, rows) != last_size:
                sys.stdout.write("\x1b[2J")
                last_size = (cols, rows)
            info_rows = (2 if args.look else 1) if args.debug else 0
            W, H = cols, (rows - info_rows) * 2
            img = draw_look(shown, W, H, LOOKS[args.look]) if args.look else draw(shown, W, H, time.monotonic())
            buf = "\x1b[H" + to_ansi(img)
            frames += 1
            now = time.monotonic()
            if now - fps_t >= 1:
                fps, frames, fps_t = frames / (now - fps_t), 0, now
            if args.debug:
                state = "検出中" if shown.found else "見失い"
                buf += (f"\r\n\x1b[0m\x1b[2K {state}  yaw {shown.yaw:+5.0f}°  pitch {shown.pitch:+5.0f}°"
                        f"  口 {shown.jaw:.2f}  目閉 左{shown.raw_l:.2f} 右{shown.raw_r:.2f}  見開き {shown.raw_wide:.2f}"
                        f"  {fps:4.1f}fps  (q で終了)")
                if args.look:
                    buf += f"\r\n\x1b[2K {shown.ex.text()}"
            sys.stdout.write(buf)
            sys.stdout.flush()
    except KeyboardInterrupt:
        pass
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, old)
        sys.stdout.write("\x1b[0m\x1b[?25h\x1b[?1049l")
        sys.stdout.flush()
        src.close()
        os.dup2(err_fd, 2)


if __name__ == "__main__":
    main()
