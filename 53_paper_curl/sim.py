"""紙片の物理計算(Taichi)。import する前に ti.init(default_fp=ti.f64) を済ませること。

モデル(全部エネルギーで書く):
- 点を格子状に並べて三角形の網にする。各辺はばね (1/2) k (l - l0)^2 で、k は伸びの硬さ E*t
  から決める。紙は面内でほとんど伸び縮みしない。
- 曲げは (D/2)∫(|x_uu|^2 + 2|x_uv|^2 + |x_vv|^2) dA を差分にしたもの(D = E t^3 / 12)。
  伸びない変形ではこれが (D/2)∫(κ1^2 + κ2^2) dA に一致する。
- 重力は m g y。手でつまむ 2 列は、幅方向を曲率 κ の円弧にして固定し、手の角度で回す。

時間発展は陰的オイラー: 1刻みごとに
    (1/2dt^2)|x - x̂|_M^2 + E(x)  を最小化(x̂ = x + dt v)
をニュートン法で解く。ヘッセ行列は Taichi の疎行列に組み、LLT 分解で解く。
伸びの硬さが曲げより (幅/厚さ)^2 ほど大きいので、陽解法では刻みが細かくなりすぎる。
"""
import numpy as np
import taichi as ti

import defs as d

NX, NY = d.NX, d.NY
NU, NV = NX + 1, NY + 1           # 長さ方向・幅方向の点の数
N = NU * NV
HU, HV = d.L / NX, d.W / NY
MASS = d.RHO_A * HU * HV
AREA = HU * HV
C_U = d.D_BEND * AREA / HU**4
C_V = d.D_BEND * AREA / HV**4
C_UV = 2.0 * d.D_BEND * AREA / (HU**2 * HV**2)
CLAMP = d.CLAMP_COLS


def _id(i, j):
    return i * NV + j


def _build_mesh():
    edges, tris = [], []
    for i in range(NU):
        for j in range(NV):
            if i + 1 < NU:
                edges.append((_id(i, j), _id(i + 1, j)))
            if j + 1 < NV:
                edges.append((_id(i, j), _id(i, j + 1)))
            if i + 1 < NU and j + 1 < NV:
                a, b, c, e = _id(i, j), _id(i + 1, j), _id(i, j + 1), _id(i + 1, j + 1)
                if (i + j) % 2 == 0:      # 対角線の向きを交互にして偏りを消す
                    edges.append((a, e))
                    tris += [a, b, e, a, e, c]
                else:
                    edges.append((b, c))
                    tris += [a, b, c, b, e, c]
    return np.array(edges, np.int32), np.array(tris, np.int32)


_E, _T = _build_mesh()
NE = len(_E)
KS_A = d.K_STRETCH * 2.0 * d.L * d.W / NE   # 辺ばね k = KS_A / l0^2(面積を辺で分けた近似)

x = ti.Vector.field(3, ti.f64, N)
x0 = ti.Vector.field(3, ti.f64, N)        # 直線探索の起点
xn = ti.Vector.field(3, ti.f64, N)        # 刻みの始まりの位置
xhat = ti.Vector.field(3, ti.f64, N)
v = ti.Vector.field(3, ti.f64, N)
gr = ti.Vector.field(3, ti.f64, N)        # エネルギーの勾配
fixed = ti.field(ti.i32, N)
edges = ti.Vector.field(2, ti.i32, NE)
rest = ti.field(ti.f64, NE)
curv = ti.Vector.field(3, ti.f64, N)      # (長さ方向の法曲率, 幅方向の法曲率, ガウス曲率 K)
vert = ti.Vector.field(3, ti.f32, N)      # 描画用
nrm = ti.Vector.field(3, ti.f32, N)
col = ti.Vector.field(3, ti.f32, N)
hand = ti.Vector.field(3, ti.f32, CLAMP * NV)
tri = ti.field(ti.i32, len(_T))
edges.from_numpy(_E)
tri.from_numpy(_T)
_B = ti.linalg.SparseMatrixBuilder(3 * N, 3 * N, max_num_triplets=120000, dtype=ti.f64)
_b = ti.ndarray(ti.f64, 3 * N)
_solver = None


@ti.func
def idx(i, j):
    return i * NV + j


@ti.func
def hand_pos(i, j, kap, th):
    """つまんだ列 i の j 番目の点。幅方向を曲率 kap の円弧にし、手の角度 th で回す。"""
    k = ti.max(kap, 1e-9)
    s = (j - NY * 0.5) * HV
    zz = ti.sin(k * s) / k
    yy = d.CURL_SIGN * (1.0 - ti.cos(k * s)) / k
    xx = i * HU
    return ti.Vector([xx * ti.cos(th) - yy * ti.sin(th), xx * ti.sin(th) + yy * ti.cos(th), zz])


@ti.kernel
def reset(kap: ti.f64, th: ti.f64):
    """紙を平らなまま手の角度の向きにまっすぐ伸ばし、静止させる。"""
    for i, j in ti.ndrange(NU, NV):
        k = idx(i, j)
        x[k] = ti.Vector([i * HU * ti.cos(th), i * HU * ti.sin(th), (j - NY * 0.5) * HV])
        v[k] = ti.Vector([0.0, 0.0, 0.0])
        fixed[k] = 1 if i < CLAMP else 0
        if i < CLAMP:
            x[k] = hand_pos(i, j, kap, th)
    for e in range(NE):                 # 自然長は平らな格子で測る
        a, b = edges[e][0], edges[e][1]
        rest[e] = ti.Vector([(a // NV - b // NV) * HU, 0.0, (a % NV - b % NV) * HV]).norm()


@ti.func
def add_block(A: ti.template(), a, b, val: ti.template()):
    """ヘッセ行列の (a,b) ブロック(3x3)に val を足す。固定点の行と列は飛ばす。"""
    if fixed[a] == 0 and fixed[b] == 0:
        for r, c in ti.static(ti.ndrange(3, 3)):
            A[3 * a + r, 3 * b + c] += val[r, c]


@ti.func
def bend_term(A: ti.template(), ids: ti.template(), w: ti.template(), coef):
    """エネルギー (coef/2)|Σ w_k x_k|^2 の勾配とヘッセ行列(定数)を足す。"""
    dd = ti.Vector([0.0, 0.0, 0.0])
    for p in ti.static(range(len(w))):
        dd += w[p] * x[ids[p]]
    for p in ti.static(range(len(w))):
        gr[ids[p]] += coef * w[p] * dd
        for q in ti.static(range(len(w))):
            add_block(A, ids[p], ids[q], coef * w[p] * w[q] * ti.Matrix.identity(ti.f64, 3))


@ti.kernel
def assemble(A: ti.types.sparse_matrix_builder(), b: ti.types.ndarray(), inv_dt2: ti.f64):
    for k in range(N):                  # 慣性と重力
        gr[k] = MASS * inv_dt2 * (x[k] - xhat[k]) + ti.Vector([0.0, MASS * d.GRAV, 0.0])
        if fixed[k] == 0:
            for c in ti.static(range(3)):
                A[3 * k + c, 3 * k + c] += MASS * inv_dt2
        else:
            for c in ti.static(range(3)):
                A[3 * k + c, 3 * k + c] += 1.0
    for i, j in ti.ndrange((1, NX), NV):
        bend_term(A, ti.Vector([idx(i - 1, j), idx(i, j), idx(i + 1, j)]),
                  ti.Vector([1.0, -2.0, 1.0]), C_U)
    for i, j in ti.ndrange(NU, (1, NY)):
        bend_term(A, ti.Vector([idx(i, j - 1), idx(i, j), idx(i, j + 1)]),
                  ti.Vector([1.0, -2.0, 1.0]), C_V)
    for i, j in ti.ndrange(NX, NY):
        bend_term(A, ti.Vector([idx(i, j), idx(i + 1, j), idx(i, j + 1), idx(i + 1, j + 1)]),
                  ti.Vector([1.0, -1.0, -1.0, 1.0]), C_UV)
    for e in range(NE):                 # 辺ばね。圧縮側の負の固有値は 0 に切る
        a, bb = edges[e][0], edges[e][1]
        dv = x[a] - x[bb]
        ln = dv.norm()
        n = dv / ln
        k = KS_A / rest[e] ** 2
        g = k * (ln - rest[e]) * n
        gr[a] += g
        gr[bb] -= g
        nn = n.outer_product(n)
        H = k * (nn + ti.max(0.0, 1.0 - rest[e] / ln) * (ti.Matrix.identity(ti.f64, 3) - nn))
        add_block(A, a, a, H)
        add_block(A, bb, bb, H)
        add_block(A, a, bb, -H)
        add_block(A, bb, a, -H)
    for k in range(N):
        for c in ti.static(range(3)):
            b[3 * k + c] = gr[k][c] if fixed[k] == 0 else 0.0


@ti.kernel
def energy(inv_dt2: ti.f64) -> ti.f64:
    en = 0.0
    for k in range(N):
        if fixed[k] == 0:
            en += 0.5 * MASS * inv_dt2 * (x[k] - xhat[k]).norm_sqr() + MASS * d.GRAV * x[k][1]
    for i, j in ti.ndrange((1, NX), NV):
        en += 0.5 * C_U * (x[idx(i - 1, j)] - 2 * x[idx(i, j)] + x[idx(i + 1, j)]).norm_sqr()
    for i, j in ti.ndrange(NU, (1, NY)):
        en += 0.5 * C_V * (x[idx(i, j - 1)] - 2 * x[idx(i, j)] + x[idx(i, j + 1)]).norm_sqr()
    for i, j in ti.ndrange(NX, NY):
        en += 0.5 * C_UV * (x[idx(i + 1, j + 1)] - x[idx(i + 1, j)]
                            - x[idx(i, j + 1)] + x[idx(i, j)]).norm_sqr()
    for e in range(NE):
        ln = (x[edges[e][0]] - x[edges[e][1]]).norm()
        en += 0.5 * KS_A / rest[e] ** 2 * (ln - rest[e]) ** 2
    return en


@ti.kernel
def begin(dt: ti.f64, kap: ti.f64, th: ti.f64):
    for i, j in ti.ndrange(NU, NV):
        k = idx(i, j)
        xn[k] = x[k]
        xhat[k] = x[k] + dt * v[k]
        if i < CLAMP:
            x[k] = hand_pos(i, j, kap, th)


@ti.kernel
def save():
    for k in range(N):
        x0[k] = x[k]


@ti.kernel
def apply(dx: ti.types.ndarray(), alpha: ti.f64) -> ti.f64:
    m = 0.0
    for k in range(N):
        if fixed[k] == 0:
            s = ti.Vector([dx[3 * k], dx[3 * k + 1], dx[3 * k + 2]])
            x[k] = x0[k] - alpha * s
            ti.atomic_max(m, s.norm())
    return m


@ti.kernel
def finish(dt: ti.f64):
    for k in range(N):
        v[k] = (x[k] - xn[k]) / dt * (1.0 - d.DAMPING * dt) if fixed[k] == 0 else ti.Vector([0.0, 0.0, 0.0])


def step(dt, kap, th):
    """1刻み進める。戻り値はニュートン法の反復回数。"""
    global _solver
    inv = 1.0 / dt**2
    begin(dt, kap, th)
    for it in range(d.NEWTON):
        assemble(_B, _b, inv)
        A = _B.build()
        if _solver is None:
            _solver = ti.linalg.SparseSolver(solver_type="LLT", dtype=ti.f64)
            _solver.analyze_pattern(A)
        _solver.factorize(A)
        dx = _solver.solve(_b)
        save()
        e0, alpha = energy(inv), 1.0
        for _ in range(8):              # エネルギーが下がるまで歩幅を半分に
            move = apply(dx, alpha)
            if energy(inv) <= e0:
                break
            alpha *= 0.5
        if move < d.NEWTON_TOL:         # ニュートン方向そのものが小さければ収束
            break
    finish(dt)
    return it + 1


@ti.func
def diverge(t):
    """負=青、0=白、正=赤。"""
    a = ti.min(ti.abs(t), 1.0)
    white = ti.Vector([0.96, 0.95, 0.92])
    end = ti.Vector([0.85, 0.22, 0.15]) if t > 0 else ti.Vector([0.15, 0.38, 0.85])
    return white * (1.0 - a) + end * a


@ti.kernel
def analyze(mode: ti.i32, scale: ti.f64):
    """各点の第一・第二基本形式を差分で求め、法曲率と K を出す。描画用の値も作る。"""
    for i, j in ti.ndrange(NU, NV):
        ic = ti.min(ti.max(i, 1), NX - 1)
        jc = ti.min(ti.max(j, 1), NY - 1)
        xu = (x[idx(ic + 1, jc)] - x[idx(ic - 1, jc)]) / (2 * HU)
        xv = (x[idx(ic, jc + 1)] - x[idx(ic, jc - 1)]) / (2 * HV)
        n = xv.cross(xu).normalized()
        xuu = (x[idx(ic + 1, jc)] - 2 * x[idx(ic, jc)] + x[idx(ic - 1, jc)]) / HU**2
        xvv = (x[idx(ic, jc + 1)] - 2 * x[idx(ic, jc)] + x[idx(ic, jc - 1)]) / HV**2
        xuv = (x[idx(ic + 1, jc + 1)] - x[idx(ic + 1, jc - 1)]
               - x[idx(ic - 1, jc + 1)] + x[idx(ic - 1, jc - 1)]) / (4 * HU * HV)
        E1, F1, G1 = xu.dot(xu), xu.dot(xv), xv.dot(xv)
        L2, M2, N2 = xuu.dot(n), xuv.dot(n), xvv.dot(n)
        K = (L2 * N2 - M2 * M2) / (E1 * G1 - F1 * F1)
        k = idx(i, j)
        curv[k] = ti.Vector([L2 / E1, N2 / G1, K])
        vert[k] = ti.cast(x[k], ti.f32)
        nrm[k] = ti.cast(n, ti.f32)
        t = 0.0
        if mode == 1:
            t = L2 / E1 / scale
        elif mode == 2:
            t = N2 / G1 / scale
        elif mode == 3:
            t = K / (scale * scale)
        col[k] = ti.cast(diverge(t), ti.f32)
        if i < CLAMP:
            hand[i * NV + j] = vert[k]


def stats():
    """表示用の数値: 先端の垂れ [m]、最大の伸び [比]、法曲率と K の代表値。"""
    xs = x.to_numpy()
    cv = curv.to_numpy().reshape(NU, NV, 3)
    g = xs.reshape(NU, NV, 3)
    ln = np.linalg.norm(xs[_E[:, 0]] - xs[_E[:, 1]], axis=1)
    free = cv[CLAMP + 1:-1, 1:-1]       # 端を除いた内側
    return {
        "tip_drop": g[CLAMP - 1, :, 1].mean() - g[-1, :, 1].mean(),
        "strain": np.abs(ln / rest.to_numpy() - 1.0).max(),
        "along_max": np.abs(free[..., 0]).max(),
        "across_tip": free[-1, :, 1].mean(),
        "across_mid": free[free.shape[0] // 2, :, 1].mean(),
        "K_max": np.abs(free[..., 2]).max(),
    }
