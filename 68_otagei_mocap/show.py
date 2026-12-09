"""out/pose.npz と元の動画から、Rerun で見る out/mocap.rrd を作る。"""
import cv2
import numpy as np
import rerun as rr
import rerun.blueprint as rrb

import doll
import stage
from defs import (COLORS, MIN_SCORE, POSE, RRD, SCULPT_DEPTH, SCULPT_SEC, SMOOTH, SUB,
                  TRAIL_SEC, VIDEO)
from stick import stick_tip
from trails import spline, trail

# Halpe26 の関節番号
BONES = [(17, 18), (18, 19), (18, 5), (5, 7), (7, 9), (18, 6), (6, 8), (8, 10),
         (19, 11), (11, 13), (13, 15), (19, 12), (12, 14), (14, 16),
         (15, 24), (15, 20), (16, 25), (16, 21)]
HANDS = {"left": (7, 9), "right": (8, 10)}   # (ひじ, 手首)。左右は踊っている人から見た側
W, H = 960, 540                            # Rerun に入れる画像の大きさ


def clean(points, scores):
    """自信のない関節を前後から埋めて、軽くならす。"""
    out, t = points.astype(float).copy(), np.arange(len(points))
    for j in range(points.shape[1]):
        good = scores[:, j] >= MIN_SCORE
        if good.sum() >= 2:
            for a in range(2):
                out[:, j, a] = np.interp(t, t[good], out[good, j, a])
    pad = np.concatenate([out[:1], out, out[-1:]])
    return SMOOTH[0] * pad[:-2] + SMOOTH[1] * pad[1:-1] + SMOOTH[2] * pad[2:]


def blueprint():
    black = rrb.Background(color=[0, 0, 0])
    bounds = rrb.VisualBounds2D(x_range=[0, W], y_range=[0, H])
    
    return rrb.Blueprint(
        rrb.Vertical(
            rrb.Horizontal(
                stage.view(),
                rrb.Vertical(
                    rrb.Spatial2DView(origin="video", name="video + skeleton", visual_bounds=bounds),
                    rrb.Spatial3DView(origin="doll", name="paper doll (drag to rotate)",
                                      background=black, line_grid=rrb.LineGrid3D(visible=False),
                                      eye_controls=rrb.EyeControls3D(position=[10, 22, -68], look_target=[24, 24, 0],
                                                                     eye_up=[0, -1, 0])),
                ),
                column_shares=[3, 1],
            ),
            rrb.Horizontal(
                rrb.Spatial2DView(origin="neon", name="light trail", background=black, visual_bounds=bounds),
                rrb.Spatial3DView(origin="sculpt", name="time as depth (drag to rotate)",
                                  background=black, line_grid=rrb.LineGrid3D(visible=False),
                                  eye_controls=rrb.EyeControls3D(position=[-130, 140, -360], look_target=[560, 320, 260],
                                                                 eye_up=[0, -1, 0])),
                rrb.TimeSeriesView(origin="speed", name="wrist speed"),
                column_shares=[2, 2, 1],
            ),
            row_shares=[3, 2],
        ),
        rrb.TimePanel(state="collapsed", timeline="time", loop_mode="all"),
        collapse_panels=True,
    )


def main():
    data = np.load(POSE)
    fps, first = float(data["fps"]), int(data["first"])
    cap = cv2.VideoCapture(VIDEO)
    scale = W / cap.get(cv2.CAP_PROP_FRAME_WIDTH)
    kp = clean(data["points"], data["scores"]) * scale
    n = len(kp)
    tips = {h: np.array([stick_tip(f[e], f[w]) for f in kp]) for h, (e, w) in HANDS.items()}
    paths = {h: spline(t) for h, t in tips.items()}
    trail_len, sculpt_len = int(TRAIL_SEC * fps) * SUB, int(SCULPT_SEC * fps) * SUB

    rr.init("otagei_mocap")
    rr.save(RRD, default_blueprint=blueprint())
    joints = doll.poses(kp)
    doll_paths = stage.prepare(joints)

    rr.log("sculpt", rr.ViewCoordinates.RIGHT_HAND_Y_DOWN, static=True)
    rr.log("doll", rr.ViewCoordinates.RIGHT_HAND_Y_DOWN, static=True)
    doll.log_sheets()
    stage.log_static()
    for h, c in COLORS.items():
        rr.log(f"speed/{h}", rr.SeriesLines(colors=[c], names=[h]), static=True)

    cap.set(cv2.CAP_PROP_POS_FRAMES, first)
    for i in range(n):
        _, frame = cap.read()
        rr.set_time("time", duration=i / fps)
        small = cv2.resize(frame, (W, H))
        _, jpg = cv2.imencode(".jpg", small, [cv2.IMWRITE_JPEG_QUALITY, 80])
        rr.log("video/image", rr.EncodedImage(contents=jpg.tobytes(), media_type="image/jpeg"))

        bones = [kp[i, [a, b]] for a, b in BONES]
        rr.log("video/skeleton", rr.LineStrips2D(bones, colors=[(120, 255, 120)], radii=2.5, draw_order=10))
        rr.log("neon/skeleton", rr.LineStrips2D(bones, colors=[(130, 130, 150)], radii=3.0, draw_order=1))
        rr.log("neon/head", rr.Points2D([kp[i, 0]], colors=[(130, 130, 150)], radii=16, draw_order=1))
        z0 = np.c_[np.array(bones).reshape(-1, 2), np.zeros(len(bones) * 2)].reshape(-1, 2, 3)
        rr.log("sculpt/skeleton", rr.LineStrips3D(z0, colors=[(200, 200, 220)], radii=2.5))

        doll.log_pose(joints[i])
        stage.log_frame(i, n, fps, joints, doll_paths)

        for h, (_, w) in HANDS.items():
            c, end = COLORS[h], i * SUB
            stick = [kp[i, w], tips[h][i]]
            if end:
                seg, col, rad = trail(paths[h], end, trail_len, c, 7.0)
                rr.log(f"neon/{h}/trail", rr.LineStrips2D(seg, colors=col, radii=rad, draw_order=5))
                seg, col, rad = trail(paths[h], end, sculpt_len, c, 4.0)
                a = end - len(seg)
                z = (end - (a + np.arange(len(seg))[:, None] + np.array([0, 1]))) / SUB / fps * SCULPT_DEPTH
                rr.log(f"sculpt/{h}/trail", rr.LineStrips3D(np.dstack([seg, z]), colors=col, radii=rad))
            rr.log(f"neon/{h}/stick", rr.LineStrips2D([stick], colors=[c], radii=9, draw_order=6))
            rr.log(f"neon/{h}/core", rr.LineStrips2D([stick], colors=[(255, 255, 255)], radii=3.5, draw_order=7))
            rr.log(f"video/{h}", rr.LineStrips2D([stick], colors=[c], radii=4, draw_order=11))
            doll.log_stick("doll", h, joints[i][h]["hd"], doll_paths[h], end, c, trail_len)
            speed = np.linalg.norm(kp[i, w] - kp[max(i - 1, 0), w]) * fps
            rr.log(f"speed/{h}", rr.Scalars(speed))

    low = (data["scores"][:, [7, 8, 9, 10]] < MIN_SCORE).mean()
    print(f"{n} コマ → {RRD}(腕の関節で自信が低かった割合 {low:.1%})")


if __name__ == "__main__":
    main()
