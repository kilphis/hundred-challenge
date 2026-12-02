# /// script
# requires-python = ">=3.10,<3.13"
# dependencies = ["taichi==1.7.4", "numpy"]
# ///
"""day53: 端をつまんだ紙片。幅方向に丸めると、長さ方向に垂れなくなる。

起動:   uv run paper.py
撮影:   uv run paper.py --shot shots/flat.png --kappa 0 --sec 4
操作:   C 丸める/戻す  R 平らにして水平から  Space 一時停止  0-3 色  右ドラッグ+WASDQE 視点
"""
import argparse
import math
import time

import taichi as ti

ti.init(arch=ti.cpu, default_fp=ti.f64, log_level=ti.WARN)

import defs as d  # noqa: E402
import sim        # noqa: E402

COLOR_NAMES = ["paper", "along-length curvature (L/E)", "across-width curvature (N/G)",
               "Gaussian curvature K"]


def approach(cur, target, rate, dt):
    step = rate * dt
    return target if abs(target - cur) <= step else cur + math.copysign(step, target - cur)


def make_ref_line():
    """手の高さの水平線(紙の奥)。垂れ具合の目安。"""
    ln = ti.Vector.field(3, ti.f32, 2)
    z = -d.W * 0.5 - 0.01
    ln[0], ln[1] = (0.0, 0.0, z), (d.L, 0.0, z)
    return ln


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shot", help="画面を出さずにこの PNG に保存して終わる")
    ap.add_argument("--sec", type=float, default=4.0, help="撮影までに進める秒数")
    ap.add_argument("--kappa", type=float, default=0.0, help="幅方向の曲率 [1/m]")
    ap.add_argument("--pitch", type=float, default=0.0, help="手の角度 [deg]")
    ap.add_argument("--color", type=int, default=0, help="0 紙 1 長さ方向 2 幅方向 3 K")
    args = ap.parse_args()

    frame_dt = 1.0 / d.FPS
    dt = frame_dt / d.SUBSTEPS

    kap_t = kap = args.kappa
    pitch_t = pitch = args.pitch
    kap_memo = args.kappa or 30.0
    mode, paused = args.color, False
    sim.reset(kap, math.radians(pitch))

    window = ti.ui.Window("day53 paper strip", d.WINDOW, vsync=True, show_window=not args.shot)
    canvas = window.get_canvas()
    scene = window.get_scene()
    camera = ti.ui.Camera()
    camera.position(*d.CAMERA_POS)
    camera.lookat(*d.CAMERA_LOOK)
    camera.up(0, 1, 0)
    camera.fov(45)
    ref = make_ref_line()
    step_ms, newton_its = 0.0, 0

    def advance():
        nonlocal kap, pitch, step_ms, newton_its
        t = time.perf_counter()
        newton_its = 0
        for _ in range(d.SUBSTEPS):
            kap = approach(kap, kap_t, d.KAPPA_RATE, dt)
            pitch = approach(pitch, pitch_t, d.PITCH_RATE, dt)
            newton_its += sim.step(dt, kap, math.radians(pitch))
        step_ms = (time.perf_counter() - t) * 1000

    def draw():
        sim.analyze(mode, d.COLOR_SCALE)
        scene.set_camera(camera)
        scene.ambient_light((0.45, 0.45, 0.45))
        scene.point_light(pos=(0.05, 0.4, 0.4), color=(0.9, 0.9, 0.9))
        scene.mesh(sim.vert, indices=sim.tri, normals=sim.nrm, per_vertex_color=sim.col,
                   two_sided=True)
        scene.particles(sim.hand, radius=0.0025, color=(0.85, 0.6, 0.5))
        scene.lines(ref, width=2, color=(0.6, 0.6, 0.6))
        canvas.set_background_color((0.90, 0.90, 0.89))
        canvas.scene(scene)

    if args.shot:
        for _ in range(int(args.sec * d.FPS)):
            advance()
        draw()
        window.save_image(args.shot)
        s = sim.stats()
        print(f"saved {args.shot}  kappa={kap:.1f}  tip_drop={s['tip_drop']*100:.2f}cm  "
              f"strain_max={s['strain']*100:.4f}%  along_max={s['along_max']:.2f}/m  "
              f"across_mid={s['across_mid']:.2f}/m  across_tip={s['across_tip']:.2f}/m  "
              f"K_max={s['K_max']:.2f}/m^2  newton={newton_its}  {step_ms:.1f}ms/frame")
        return

    while window.running:
        for e in window.get_events(ti.ui.PRESS):
            if e.key == "c":
                if kap_t > 0:
                    kap_memo, kap_t = kap_t, 0.0
                else:
                    kap_t = kap_memo
            elif e.key == "r":
                sim.reset(kap, math.radians(pitch))
            elif e.key == ti.ui.SPACE:
                paused = not paused
            elif e.key in ("0", "1", "2", "3"):
                mode = int(e.key)
            elif e.key == ti.ui.ESCAPE:
                window.running = False
        camera.track_user_inputs(window, movement_speed=0.004, hold_key=ti.ui.RMB)
        if not paused:
            advance()
        draw()

        s = sim.stats()
        gui = window.get_gui()
        with gui.sub_window("hand", 0.01, 0.01, 0.34, 0.46) as g:
            kap_t = g.slider_float("curl kappa [1/m]", kap_t, 0.0, d.KAPPA_MAX)
            pitch_t = g.slider_float("hand pitch [deg]", pitch_t, -60.0, 60.0)
            mode = g.slider_int("color 0-3", mode, 0, 3)
            if g.button("reset: flat & horizontal (R)"):
                sim.reset(kap, math.radians(pitch))
            paused = g.checkbox("pause (Space)", paused)
            g.text(f"color: {COLOR_NAMES[mode]}")
            g.text(f"curl radius: {'flat' if kap < 1e-3 else f'{100 / kap:.1f} cm'}")
            g.text(f"tip drop: {s['tip_drop'] * 100:.2f} cm")
            g.text(f"max stretch: {s['strain'] * 100:.4f} %")
            g.text(f"max |along curv|: {s['along_max']:.2f} 1/m")
            g.text(f"across curv at tip: {s['across_tip']:.2f} 1/m")
            g.text(f"max |K|: {s['K_max']:.2f} 1/m^2  (kappa^2 = {kap * kap:.0f})")
            g.text(f"{d.SUBSTEPS} steps, {newton_its} Newton its, {step_ms:.1f} ms/frame")
        window.show()


if __name__ == "__main__":
    main()
