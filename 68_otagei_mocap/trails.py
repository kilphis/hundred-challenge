"""光の残像の作り方。show.py と stage.py で共有する。"""
import numpy as np

from defs import SUB


def spline(p):
    """コマごとの点 (N,2) を Catmull-Rom で SUB 倍に増やす(速い振りが角ばらない)。"""
    q = np.concatenate([p[:1], p, p[-1:], p[-1:]])
    u = (np.arange(SUB) / SUB)[None, :, None]
    p0, p1, p2, p3 = (q[i:len(p) - 1 + i, None] for i in range(4))
    c = 0.5 * (2 * p1 + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u**2
               + (3 * p1 - p0 - 3 * p2 + p3) * u**3)
    return np.concatenate([c.reshape(-1, 2), p[-1:]])


def trail(path, end, length, color, width):
    """end 番目の点から length 点ぶん遡る残像。古いほど暗く細い。"""
    a = max(0, end - length)
    seg = np.stack([path[a:end], path[a + 1:end + 1]], axis=1)
    age = (end - 1 - np.arange(a, end)) / length          # 0=今, 1=消える直前
    k = (1 - age) ** 1.6
    return seg, (np.array(color) * k[:, None]).astype(np.uint8), width * (0.25 + 0.75 * k)
