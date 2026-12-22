"""背景(空・雲・山・木・地面)。カメラの x に合わせた視差スクロール。"""
import math
import random

import pygame

from defs import GROUND_Y, H, W

SKY = [(98, 170, 232), (112, 182, 236), (128, 194, 240), (146, 206, 243),
       (166, 216, 245), (186, 226, 247), (206, 234, 248), (224, 240, 248)]
HILL_FAR = (150, 186, 204)
HILL_NEAR = (112, 160, 150)
GRASS = (104, 160, 72)
GRASS_DARK = (78, 128, 58)
DIRT = (120, 92, 64)
TRUNK = (96, 70, 48)
LEAF = [(60, 118, 62), (74, 134, 66)]


def _rng(*seed) -> random.Random:
    return random.Random(hash(seed) & 0xFFFFFFFF)


def draw_sky(s: pygame.Surface) -> None:
    band = GROUND_Y // len(SKY) + 1
    for i, c in enumerate(SKY):
        s.fill(c, (0, i * band, W, band))
    pygame.draw.circle(s, (255, 244, 200), (262, 34), 13)
    pygame.draw.circle(s, (255, 250, 225), (262, 34), 9)


def draw_clouds(s: pygame.Surface, cam: float, f: float, seed: int, y0: int, n: int) -> None:
    period = 240
    off = cam * f
    for tile in range(int(off // period) - 1, int(off // period) + 3):
        r = _rng(seed, tile)
        for _ in range(n):
            cx = tile * period + r.randrange(period) - off
            cy = y0 + r.randrange(40)
            w = r.randrange(22, 40)
            if -50 < cx < W + 50:
                for dx, dy, ww, hh in ((0, 0, w, 8), (w // 5, -4, w * 3 // 5, 8), (w // 3, 3, w * 2 // 3, 5)):
                    pygame.draw.ellipse(s, (252, 253, 255), (cx + dx, cy + dy, ww, hh))


def draw_hills(s: pygame.Surface, cam: float, f: float, color, base: int, amp: float, k1: float, k2: float) -> None:
    for sx in range(0, W, 2):
        u = sx + cam * f
        h = int(amp * (0.6 + 0.4 * math.sin(u * k1)) + amp * 0.35 * math.sin(u * k2 + 1.7))
        s.fill(color, (sx, base - h, 2, h + 1))


def draw_trees(s: pygame.Surface, cam: float, f: float) -> None:
    period = 64
    off = cam * f
    for i in range(int(off // period) - 1, int(off // period) + W // period + 3):
        r = _rng(7, i)
        if r.random() < 0.35:
            continue
        x = int(i * period + r.randrange(period) - off)
        h = r.randrange(16, 30)
        base = GROUND_Y + 2
        s.fill(TRUNK, (x - 1, base - h // 2, 3, h // 2))
        c = LEAF[r.randrange(2)]
        pygame.draw.circle(s, c, (x, base - h // 2 - 6), h // 3 + 4)
        pygame.draw.circle(s, c, (x - 5, base - h // 2 - 2), h // 4 + 2)
        pygame.draw.circle(s, c, (x + 5, base - h // 2 - 2), h // 4 + 2)


def draw_ground(s: pygame.Surface, cam: float) -> None:
    s.fill(GRASS, (0, GROUND_Y, W, 8))
    s.fill(GRASS_DARK, (0, GROUND_Y + 8, W, 3))
    s.fill(DIRT, (0, GROUND_Y + 11, W, H - GROUND_Y - 11))
    for i in range(int(cam // 11) - 1, int(cam // 11) + W // 11 + 2):
        r = _rng(3, i)
        x = int(i * 11 - cam + r.randrange(8))
        s.fill(GRASS_DARK, (x, GROUND_Y - 2, 1, 3))
        s.fill(GRASS_DARK, (x + 2, GROUND_Y - 1, 1, 2))
        if r.random() < 0.3:  # 地中の石
            s.fill((96, 72, 50), (x, GROUND_Y + 14 + r.randrange(12), 3, 2))


def draw_background(s: pygame.Surface, cam: float) -> None:
    draw_sky(s)
    draw_clouds(s, cam, 0.06, 1, 14, 3)
    draw_hills(s, cam, 0.12, HILL_FAR, GROUND_Y, 34, 0.012, 0.031)
    draw_clouds(s, cam, 0.20, 2, 40, 2)
    draw_hills(s, cam, 0.30, HILL_NEAR, GROUND_Y, 22, 0.021, 0.047)
    draw_trees(s, cam, 0.6)
    draw_ground(s, cam)
