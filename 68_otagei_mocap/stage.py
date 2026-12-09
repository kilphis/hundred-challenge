"""半円のステージに立つアイドルと、その手前に一列に並ぶファン。紙人形を並べ、全員がアイドルを向く。

ファンは動画の動きを少しずつずらして使う。アイドルは式で作った踊り(ファンサで順に向きを変える)。
カメラは1台(`stage/cam` の Pinhole を毎コマ動かし、画面がそれを追う)。`SHOTS` の順に時間で切り替わる。
世界の座標は紙人形と同じ(y は下向き、床は y=44.5)。ステージの中心が原点、人形は -z 向きの紙で、客席は -z 側。
"""
import numpy as np
import rerun as rr
import rerun.blueprint as rrb

import doll
from defs import (FAN_CHAR, FAN_COLORS, FAN_GAP, FAN_LAG, FAN_SERVICE, FAN_TURN, FANS, IDOL_BEAT, IDOL_CHAR,
                  IDOL_Z, ROW_BEND, ROW_Z, SHOTS, STAGE_H, STAGE_R, SUB, TRAIL_SEC)
from stick import stick_tip
from trails import spline

FLOOR = 44.5
STAGE_EDGE = 6.0                                  # 半円ステージの平らな縁の z(客席と反対側)
UP, DOWN = doll.UP, doll.DOWN
BACKDROP = rrb.Background(color=[40, 34, 70])
LOOK_AT = np.array([0.0, 22.0, IDOL_Z])          # カメラが見るアイドルの中心
IDOL_AT = np.array([0.0, -STAGE_H, IDOL_Z])
FAN_AT = [np.array([(k - (FANS - 1) / 2) * FAN_GAP, 0.0, 0.0]) for k in range(FANS)]
for _p in FAN_AT:
    _p[2] = ROW_Z + ROW_BEND * _p[0] ** 2


def view():
    """Rerun の画面に置く3D表示は1つ。カメラ `stage/cam` を追う。"""
    return rrb.Spatial3DView(origin="stage", name="stage (camera cuts over time)", background=BACKDROP,
                             line_grid=rrb.LineGrid3D(visible=False),
                             eye_controls=rrb.EyeControls3D(tracking_entity="/stage/cam"))


def facing(src, dst):
    """src に立つ人形(紙の表は -z 向き)が dst を向く、y 軸まわりの角度。"""
    d = np.asarray(dst) - np.asarray(src)
    return float(np.arctan2(-d[0], -d[2]))


def fan_angle(k):
    """ファンはアイドルへ体を向けるが、端の人の紙が真横にならないよう、正面(客席の奥)へ半分だけ寄せる。"""
    return lerp_angle(np.pi, facing(FAN_AT[k], IDOL_AT), FAN_TURN)


def turn_y(phi):
    return rr.RotationAxisAngle([0, 1, 0], radians=phi)


def stage_mesh():
    """半円の台: 上の面と、客席側の曲がった壁。"""
    t = np.linspace(0, np.pi, 33)                              # 平らな縁の端 → 客席側へ膨らむ → もう一方の端
    arc = np.c_[STAGE_R * np.cos(t), np.zeros_like(t), STAGE_EDGE - STAGE_R * np.sin(t)]
    top, low = arc + [0, FLOOR - STAGE_H, 0], arc + [0, FLOOR, 0]
    centre = np.array([[0, FLOOR - STAGE_H, STAGE_EDGE]])
    n = len(t)
    fan = np.array([[0, i + 1, i + 2] for i in range(n - 1)])
    wall = np.array([[1 + i, 1 + n + i, 2 + i] for i in range(n - 1)] + [[2 + i, 1 + n + i, 2 + n + i] for i in range(n - 1)])
    verts = np.vstack([centre, top, low])
    colors = np.vstack([np.tile([110, 70, 150], (n + 1, 1)), np.tile([60, 40, 100], (n, 1))]).astype(np.uint8)
    rr.log("stage/platform", rr.Mesh3D(vertex_positions=verts, triangle_indices=np.vstack([fan, wall]),
                                       vertex_colors=colors), static=True)
    rr.log("stage/platform_edge", rr.LineStrips3D([top, np.vstack([top[-1:], top[:1]])], colors=[(255, 130, 210)],
                                                  radii=0.25), static=True)


def log_static():
    """ステージ・床・人形の置き場所・紙の形・カメラのレンズ。"""
    rr.log("stage", rr.ViewCoordinates.RIGHT_HAND_Y_DOWN, static=True)
    x0, x1, z0, z1 = -75, 75, -90, 20
    rr.log("stage/floor", rr.LineStrips3D([[[x0, FLOOR, z0], [x1, FLOOR, z0], [x1, FLOOR, z1], [x0, FLOOR, z1],
                                            [x0, FLOOR, z0]]], colors=[(60, 50, 110)], radii=0.25), static=True)
    stage_mesh()
    for k in range(FANS):
        rr.log(f"stage/fan{k}", rr.Transform3D(translation=FAN_AT[k], rotation_axis_angle=turn_y(fan_angle(k))),
               static=True)
        rr.log(f"stage/fan{k}/doll", rr.Transform3D(translation=[-24, 0, 0]), static=True)   # 人形の真ん中(x=24)を足元に
        doll.log_sheets(f"stage/fan{k}/doll", FAN_CHAR, floor=False)
    rr.log("stage/idol/doll", rr.Transform3D(translation=[-24, 0, 0]), static=True)
    doll.log_sheets("stage/idol/doll", IDOL_CHAR, floor=False)
    rr.log("stage/cam", rr.Pinhole(focal_length=900, resolution=[1280, 720], image_plane_distance=5), static=True)


def shot_at(t):
    """時刻 t(秒)の画面と、その画面が始まってからの経過秒。"""
    t %= sum(sh["sec"] for sh in SHOTS)
    for sh in SHOTS:
        if t < sh["sec"]:
            return sh, t
        t -= sh["sec"]


def camera_pose(t):
    """時刻 t のカメラの位置と向き(アイドルの中心を見る)。"""
    sh, dt = shot_at(t)
    a = np.radians(sh["start"] + sh["spin"] * dt)
    pos = LOOK_AT + np.array([sh["radius"] * np.sin(a), sh["height"], sh["radius"] * np.cos(a)])
    f = LOOK_AT - pos
    f /= np.linalg.norm(f)
    right = np.cross([0, 1, 0], f)
    right /= np.linalg.norm(right)
    return pos, np.stack([right, np.cross(f, right), f], axis=1)     # 列が カメラの 右・下・前


def lerp_angle(a, b, w):
    return a + ((b - a + np.pi) % (2 * np.pi) - np.pi) * w


def direction(a):
    return np.array([np.cos(a), np.sin(a)])


def idol_pose(t):
    """アイドルの踊り: 跳ねて、左右の腕を交互に上げて手を振る。t は秒。"""
    beat = 2 * np.pi * IDOL_BEAT * t
    root = np.array([24 + 1.2 * np.sin(beat / 2), 34 - 1.0 * max(0.0, np.sin(beat))])
    spine = UP + 0.07 * np.sin(beat / 2)
    neck = root + direction(spine) * 13
    j = {"waist": root + direction(spine) * 6, "neck": neck, "spine": spine,
         "tilt": spine + 0.15 * np.sin(beat / 2 + 1)}
    raised = 0.5 + 0.5 * np.tanh(2.5 * np.sin(2 * np.pi * t / 2.0))   # 左が上がっている度合い(2秒で交代)
    for side, o in (("left", 1), ("right", -1)):
        up = raised if o == 1 else 1 - raised
        wave = 0.7 * np.sin(beat * 2 + (0 if o == 1 else 1.5))
        s = {"sh": neck + np.array([5.0 * o, 0]), "hip": root + np.array([2.5 * o, 0])}
        s["el"] = s["sh"] + 6.2 * direction(lerp_angle(np.arctan2(0.94, 0.35 * o), np.arctan2(-0.83, 0.55 * o), up))
        s["hd"] = s["el"] + 5 * direction(lerp_angle(np.arctan2(0.7, 0.4 * o), np.arctan2(-1, 0) + wave * o, up))
        s["kn"] = s["hip"] + 6 * direction(DOWN - o * (0.12 + 0.08 * np.sin(beat)))
        s["ft"] = s["kn"] + 5 * direction(DOWN + o * 0.04)
        j[side] = s
    return j


def idol_angle(i, n):
    """FAN_SERVICE の順にファンへ向く(7割)→次のファンへ向き直る(3割)。全体で1巡。"""
    s = i / n * len(FAN_SERVICE)
    k, u = int(s), s - int(s)
    e = np.clip((u - 0.7) / 0.3, 0, 1)
    e = e * e * (3 - 2 * e)
    here = facing(IDOL_AT, FAN_AT[FAN_SERVICE[k % len(FAN_SERVICE)]])
    there = facing(IDOL_AT, FAN_AT[FAN_SERVICE[(k + 1) % len(FAN_SERVICE)]])
    return lerp_angle(here, there, e)


def prepare(joints):
    """ファンの光の軌跡(手首から棒の先まで)を、全コマぶん先に作る。"""
    return {h: spline(np.array([stick_tip(j[h]["el"], j[h]["hd"]) for j in joints])) for h in ("left", "right")}


def log_frame(i, n, fps, joints, paths):
    """i コマ目のステージ全体。"""
    rr.log("stage/idol", rr.Transform3D(translation=IDOL_AT, rotation_axis_angle=turn_y(idol_angle(i, n))))
    pos, rot = camera_pose(i / fps)
    rr.log("stage/cam", rr.Transform3D(translation=pos, mat3x3=rot))
    doll.log_pose(idol_pose(i / fps), "stage/idol/doll")
    trail_len = int(TRAIL_SEC * fps) * SUB
    for k in range(FANS):
        f = min(i + k * FAN_LAG, n - 1)
        prefix = f"stage/fan{k}/doll"
        doll.log_pose(joints[f], prefix)
        for h, color in FAN_COLORS[k % len(FAN_COLORS)].items():
            doll.log_stick(prefix, h, joints[f][h]["hd"], paths[h], f * SUB, color, trail_len)
