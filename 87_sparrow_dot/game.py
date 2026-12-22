# /// script
# requires-python = ">=3.11"
# dependencies = ["pygame-ce"]
# ///
"""ドット絵のスズメを WASD で飛ばす。

実行: ./run.sh
  W タップ=キック(一気に加速して弾道飛行、リズムよく押すとコンボで強くなる) / 押しっぱなし=羽ばたき / 離す=滑空
  S = 急降下  A/D = 左右を向いて進む  Esc = 終了  F = 全画面
窓なしの確認: uv run game.py --check
画面外の撮影: uv run game.py --shot shots/a.png --keys w,d --frames 50(タップは --taps 0,25,50)
"""
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
HEADLESS = "--check" in sys.argv or "--shot" in sys.argv
if HEADLESS:
    os.environ["SDL_VIDEODRIVER"] = "dummy"  # 確認で窓を開かない
    os.environ["SDL_AUDIODRIVER"] = "dummy"

import math

import pygame

from defs import *
from world import draw_background

FLAP, FOLD, GLIDE, OPEN, GROUND = "flap", "fold", "glide", "open", "ground"


class Bird:
    def __init__(self) -> None:
        names = [f"flap_{i}" for i in range(4)] + [f"bound_{i}" for i in range(6)]
        self.img = {}
        for n in names:
            im = pygame.image.load(HERE / "sprites" / f"{n}.png").convert_alpha()
            self.img[n] = (im, pygame.transform.flip(im, True, False))
        self.x, self.y = 0.0, GROUND_Y - BIRD_HALF_H - 30
        self.vx = self.vy = 0.0
        self.face = 1
        self.mode = GLIDE
        self.t = 0.0          # 今のモードに入ってからの時間
        self.anim = 0.0       # 羽ばたきの位相(コマ数)
        self.diving = False
        self.prev_w = False
        self.clock = 0.0      # 経過時間(キックの間隔を測る)
        self.last_kick = -9.0
        self.combo = 0
        self.boost = 0.0      # キック直後の残り時間

    def set_mode(self, m: str) -> None:
        if m != self.mode:
            self.mode, self.t = m, 0.0

    def update(self, dt: float, w: bool, a: bool, s: bool, d: bool) -> None:
        dirx = int(d) - int(a)
        if dirx:
            self.face = dirx
        self.t += dt
        self.clock += dt
        self.boost = max(0.0, self.boost - dt)
        w_edge = w and not self.prev_w
        self.prev_w = w
        self.diving = s and self.mode != GROUND
        on_ground = self.y >= GROUND_Y - BIRD_HALF_H

        # --- モードの遷移 ---------------------------------------------
        if self.mode == GROUND:
            if w:
                self.vy = TAKEOFF_KICK
                self.y -= 2
                self.set_mode(OPEN)
        elif self.mode == FLAP:
            if not w and self.t >= FLAP_MIN_TIME:
                self.set_mode(FOLD)
        elif self.mode == FOLD:
            if w:
                self.set_mode(OPEN)
            elif self.t >= FOLD_TIME:
                self.set_mode(GLIDE)
        elif self.mode == OPEN:
            if self.t >= OPEN_TIME:
                self.set_mode(FLAP)
                self.anim = 1.0   # 打ち下ろしから始める
        elif self.mode == GLIDE:
            if w and not s:
                self.set_mode(OPEN)
        if s and self.mode in (FLAP, OPEN):
            self.set_mode(FOLD)

        # --- キック: W を押した瞬間に弾を撃つ ------------------------------
        if w_edge and not self.diving:
            self._kick(dirx)

        # --- 物理 -----------------------------------------------------
        if self.mode == GROUND:
            self.vx *= math.exp(-GROUND_FRICTION * dt)
            self.vy = 0.0
        elif self.diving:
            self.vy = min(self.vy + DIVE_GRAVITY * dt, DIVE_MAX_FALL)
            self.vx += self.face * DIVE_GAIN_X * dt
            self.vx = max(-DIVE_MAX_SPEED, min(DIVE_MAX_SPEED, self.vx))
            self.vx *= math.exp(-0.1 * dt)
        elif self.mode in (FLAP, OPEN):
            self.anim = (self.anim + FLAP_FPS * dt) % 4 if self.mode == FLAP else self.anim
            down = int(self.anim) in (1, 2)
            self.vy += (GRAVITY - (FLAP_LIFT_DOWN if down else FLAP_LIFT_UP)) * dt
            self.vy = max(self.vy, -(KICK_UP if self.boost > 0 else FLAP_MAX_RISE))  # キック中は水平に近く飛ぶ
            if dirx:
                self.vx += dirx * FLAP_ACCEL_X * dt
            self._limit_speed_x(FLAP_MAX_SPEED, 1.2, dt, dirx)
        else:  # FOLD / GLIDE: 翼を畳んで落ちながら速くなる
            f = min(1.0, abs(self.vx) / LIFT_SPEED)     # 速さの割合 = 揚力
            self.vy = min(self.vy + GRAVITY * (1 - LIFT_MAX * f) * dt, GLIDE_SINK_MAX)
            if self.vy < 0:
                self.vy *= math.exp(-GLIDE_RISE_DAMP * f * dt)
            if self.vy > 0 and self.mode == GLIDE:
                self.vx += self.face * GLIDE_GAIN_X * (1 - 0.8 * f) * (self.vy / GLIDE_SINK_MAX) * dt  # 速いほど降下の加速は効きにくい
            if dirx:
                self.vx += dirx * STEER_X * dt
            self.vx = max(-GLIDE_MAX_SPEED, min(GLIDE_MAX_SPEED, self.vx))
            self.vx *= math.exp(-(GLIDE_DRAG + (GLIDE_DRAG_FAST - GLIDE_DRAG) * f) * dt)

        self.x += self.vx * dt
        self.y += self.vy * dt
        if self.y < CEILING_Y:
            self.y, self.vy = CEILING_Y, max(self.vy, 0.0)
        if self.y >= GROUND_Y - BIRD_HALF_H:
            self.y = GROUND_Y - BIRD_HALF_H
            if self.vy > 0 and not on_ground:
                self.vy = 0.0
            if self.mode != GROUND and not w:
                self.set_mode(GROUND)
            elif self.mode == FLAP:
                self.vy = min(self.vy, 0.0)

    def _kick(self, dirx: int) -> None:
        """W のタップ。前向きの速さを一気に足す。前のキックから RHYTHM の範囲で押すと強くなる。"""
        gap = self.clock - self.last_kick
        if gap < KICK_COOLDOWN:
            return
        self.combo = min(self.combo + 1, COMBO_MAX) if gap <= RHYTHM_MAX and gap >= RHYTHM_MIN else 0
        self.last_kick = self.clock
        d = dirx or self.face
        self.vx += d * KICK_X * (1 + COMBO_BONUS * self.combo)
        self.vx = max(-GLIDE_MAX_SPEED, min(GLIDE_MAX_SPEED, self.vx))
        self.vy = min(self.vy, -KICK_UP)
        self.boost = BOOST_TIME

    def _limit_speed_x(self, vmax: float, decay: float, dt: float, dirx: int) -> None:
        """羽ばたき中は速さが vmax を超えていれば自然に落とす(キック直後を除く)。"""
        if self.boost > 0:
            return
        sp = abs(self.vx)
        if sp > vmax:
            self.vx *= math.exp(-decay * dt) if sp > vmax * 1.02 else 1.0
        elif not dirx:
            self.vx *= math.exp(-1.0 * dt)

    def sprite(self) -> pygame.Surface:
        if self.mode == FLAP:
            n = f"flap_{int(self.anim) % 4}"
        elif self.mode == OPEN:
            n = "bound_5"
        elif self.mode == FOLD or self.mode == GROUND:
            n = "bound_2"
        else:
            n = "bound_4" if (self.vy > 25 or self.diving) else "bound_3"
        return self.img[n][0 if self.face > 0 else 1]


def draw_shadow(s: pygame.Surface, sx: int, bird: Bird) -> None:
    alt = max(0.0, GROUND_Y - BIRD_HALF_H - bird.y)
    w = max(6, int(26 - alt * 0.12))
    sh = pygame.Surface((w, 4), pygame.SRCALPHA)
    pygame.draw.ellipse(sh, (40, 60, 30, 110), (0, 0, w, 4))
    s.blit(sh, (sx - w // 2, GROUND_Y + 7))


def draw_streaks(s: pygame.Surface, sx: int, sy: int, bird: Bird, tick: int) -> None:
    sp = math.hypot(bird.vx, bird.vy)
    if sp < 100:
        return
    n = int((sp - 100) / 25) + 2
    for i in range(n):
        yy = sy - 9 + (i * 7 + tick * 3) % 20
        ln = 8 + (i * 5) % 10
        x0 = sx - bird.face * (22 + (i * 11 + tick * 5) % 18)
        pygame.draw.line(s, (255, 255, 255), (x0, yy), (x0 - bird.face * ln, yy))


def hud(s: pygame.Surface, font: pygame.font.Font, bird: Bird) -> None:
    label = {FLAP: "FLAP", OPEN: "FLAP", FOLD: "GLIDE", GLIDE: "GLIDE", GROUND: "PERCH"}[bird.mode]
    if bird.diving:
        label = "DIVE"
    alt = max(0, int(GROUND_Y - BIRD_HALF_H - bird.y))
    for i, t in enumerate(("W:kick(tap)  S:dive  A/D:turn", f"{label}{(' x' + str(bird.combo)) if bird.combo and bird.clock - bird.last_kick < RHYTHM_MAX else ''}  spd {int(math.hypot(bird.vx, bird.vy)):3d}  alt {alt:3d}")):
        s.blit(font.render(t, False, (255, 255, 255)), (5, 4 + i * 9))


def frame(low: pygame.Surface, bird: Bird, cam: float, font, tick: int) -> None:
    draw_background(low, cam)
    sx = int(round(bird.x - cam))
    sy = int(round(bird.y))
    draw_shadow(low, sx, bird)
    draw_streaks(low, sx, sy, bird, tick)
    spr = bird.sprite()
    low.blit(spr, (sx - spr.get_width() // 2, sy - spr.get_height() // 2))
    hud(low, font, bird)


def run_headless(args: list[str]) -> None:
    keys = set(args[args.index("--keys") + 1].split(",")) if "--keys" in args else set()
    frames = int(args[args.index("--frames") + 1]) if "--frames" in args else 30
    taps = [int(x) for x in args[args.index("--taps") + 1].split(",")] if "--taps" in args else []
    pygame.init()
    pygame.display.set_mode((W, H))
    low = pygame.Surface((W, H))
    font = pygame.font.Font(None, 16)
    bird, cam = Bird(), 0.0
    dt = 1 / 60
    for tick in range(frames):
        wdown = "w" in keys or any(t <= tick < t + 6 for t in taps)
        if "--trace" in args and tick % 10 == 0:
            print(f"{tick:3d} x={bird.x:5.0f} y={bird.y:4.0f} vx={bird.vx:4.0f} vy={bird.vy:4.0f} {bird.mode} c{bird.combo}")
        bird.update(dt, wdown, "a" in keys, "s" in keys, "d" in keys)
        cam += (bird.x - W / 2 + bird.vx * CAMERA_LEAD - cam) * min(1.0, CAMERA_FOLLOW * dt)
        frame(low, bird, cam, font, tick)
    print(f"mode={bird.mode} x={bird.x:.0f} y={bird.y:.0f} vx={bird.vx:.0f} vy={bird.vy:.0f}")
    if "--shot" in args:
        out = Path(args[args.index("--shot") + 1])
        out.parent.mkdir(parents=True, exist_ok=True)
        pygame.image.save(pygame.transform.scale(low, (W * 3, H * 3)), out)


def main() -> None:
    if HEADLESS:
        return run_headless(sys.argv)
    pygame.init()
    pygame.display.set_caption("Sparrow — WASD")
    screen = pygame.display.set_mode((W * 4, H * 4), pygame.RESIZABLE | pygame.SCALED)
    low = pygame.Surface((W, H))
    font = pygame.font.Font(None, 16)
    clock = pygame.time.Clock()
    bird, cam, tick = Bird(), 0.0, 0
    while True:
        dt = min(clock.tick(60) / 1000, 1 / 20)
        for e in pygame.event.get():
            if e.type == pygame.QUIT or (e.type == pygame.KEYDOWN and e.key == pygame.K_ESCAPE):
                return
            if e.type == pygame.KEYDOWN and e.key == pygame.K_f:
                pygame.display.toggle_fullscreen()
        k = pygame.key.get_pressed()
        bird.update(dt, k[pygame.K_w], k[pygame.K_a], k[pygame.K_s], k[pygame.K_d])
        cam += (bird.x - W / 2 + bird.vx * CAMERA_LEAD - cam) * min(1.0, CAMERA_FOLLOW * dt)
        frame(low, bird, cam, font, tick)
        tick += 1
        screen.blit(pygame.transform.scale(low, screen.get_size()), (0, 0))
        pygame.display.flip()


if __name__ == "__main__":
    main()
