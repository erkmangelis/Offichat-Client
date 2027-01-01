"""Simple solid shapes, and how a render of them becomes crisp pixels. shapes.c does the slow part."""

import ctypes, math, os, subprocess, tempfile
from pathlib import Path

import numpy as np


def _load():
    """Compiles shapes.c when it is newer than what we compiled before."""
    source = Path(__file__).with_name("shapes.c")
    library = Path(tempfile.gettempdir()) / f"offichat_shapes_{os.getuid()}.so"
    if not library.exists() or library.stat().st_mtime < source.stat().st_mtime:
        subprocess.run(
            [
                "gcc",
                "-O3",
                "-march=native",
                "-ffast-math",
                "-fopenmp",
                "-shared",
                "-fPIC",
                str(source),
                "-o",
                str(library),
                "-lm",
            ],
            check=True,
        )
    return ctypes.CDLL(str(library))


L = _load()
fp = ctypes.POINTER(ctypes.c_float)
f = ctypes.c_float
I = ctypes.c_int
L.render.argtypes = [fp, I, I, I, I, f, f, f, f, I, fp]
L.inside.argtypes = [fp, I, fp, I, f, ctypes.POINTER(ctypes.c_ubyte)]


def rot(yaw=0, pitch=0, roll=0):
    a, b, c = [math.radians(t) for t in (yaw, pitch, roll)]
    Y = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
    X = np.array([[1, 0, 0], [0, math.cos(b), -math.sin(b)], [0, math.sin(b), math.cos(b)]])
    Z = np.array([[math.cos(c), -math.sin(c), 0], [math.sin(c), math.cos(c), 0], [0, 0, 1]])
    return Y @ X @ Z


class Model:
    def __init__(s):
        s.p = []
        s.g = 0
        s.M = np.eye(3)
        s.T = np.zeros(3)
        s.stack = []

    def group(s):
        s.g += 1
        return s

    def push(s, t=(0, 0, 0), yaw=0, pitch=0, roll=0):
        s.stack.append((s.M, s.T))
        s.T = s.T + s.M @ np.array(t, float)
        s.M = s.M @ rot(yaw, pitch, roll)
        return s

    def pop(s):
        s.M, s.T = s.stack.pop()
        return s

    def _a(s, t, mat, c, p, ra, rb, R, k, cut, join, b):
        if k is None and not cut and not join:
            s.g += 1
        c = s.T + s.M @ np.array(c, float)
        if t == 1:
            p = s.T + s.M @ np.array(p, float)
        R = (s.M @ R).T
        op = 2 if cut else 1 if k else 0
        s.p.append([t, op, k or 1, s.g, mat, *c, *p, ra, rb, *R.ravel(), b, 0])
        return s

    def ell(s, mat, c, r, k=None, cut=False, **a):
        return s._a(0, mat, c, r, 0, 0, rot(**a), k, cut, False, max(r))

    def cap(s, mat, a, b, ra, rb=None, k=None):
        rb = ra if rb is None else rb
        return s._a(1, mat, a, b, ra, rb, np.eye(3), k, False, False, math.dist(a, b) / 2 + max(ra, rb))

    def box(s, mat, c, size, r=0.6, k=None, cut=False, **a):
        h = [x / 2 for x in size]
        return s._a(2, mat, c, h, min(r, min(h)), 0, rot(**a), k, cut, False, math.hypot(*h))

    def cyl(s, mat, c, r, h, top=None, rd=0.4, k=None, cut=False, **a):
        t = r if top is None else top
        return s._a(3, mat, c, (r, h / 2, t), min(rd, h / 2), 0, rot(**a), k, cut, False, math.hypot(max(r, t), h / 2))

    def tor(s, mat, c, R, r, k=None, **a):
        return s._a(4, mat, c, (R, 0, 0), r, 0, rot(**a), k, False, False, R + r)

    def render(s, w, h, ox, oy, ss=3, A=1, B=0.85, ground=False):
        P = np.array(s.p, np.float32).reshape(-1, 24)
        o = np.empty((h * ss, w * ss, 8), np.float32)
        L.render(P.ctypes.data_as(fp), len(P), w, h, ss, ox, oy, A, B, int(ground), o.ctypes.data_as(fp))
        return o

    def inside(s, points, near=0.3):
        """For an array of points, whether the model is there."""
        P = np.array(s.p, np.float32).reshape(-1, 24)
        q = np.ascontiguousarray(points, np.float32).reshape(-1, 3)
        o = np.empty(len(q), np.uint8)
        L.inside(P.ctypes.data_as(fp), len(P), q.ctypes.data_as(fp), len(q), near, o.ctypes.data_as(L.inside.argtypes[5]))
        return o.reshape(points.shape[:-1]).astype(bool)


def down(o, ss):
    """Most common material in each pixel, with the average light and place of its samples."""
    H, W = o.shape[0] // ss, o.shape[1] // ss
    s = o.reshape(H, ss, W, ss, 8).transpose(0, 2, 1, 3, 4).reshape(H, W, ss * ss, 8)
    m = s[..., 0]
    best = np.full((H, W), -1.0)
    cnt = np.zeros((H, W))
    for u in np.unique(m):
        if u < 0:
            continue
        c = (m == u).sum(-1)
        t = c > cnt
        best[t] = u
        cnt[t] = c[t]
    cov = (m >= 0).mean(-1)
    best[cov < 0.5] = -1
    w = (m == best[..., None])[..., None] * 1.0
    w = np.where(w.sum(2, keepdims=True) > 0, w, 1)
    r = (s * w).sum(2) / w.sum(2)
    r[..., 0] = best
    g = m == -2
    r2 = np.where(g, s[..., 1], 0).sum(-1) / np.maximum(g.sum(-1), 1)
    return r, r2, cov


def shift(a, dy, dx, fill):
    b = np.full_like(a, fill)
    H, W = a.shape
    b[max(dy, 0) : H + min(dy, 0), max(dx, 0) : W + min(dx, 0)] = a[
        max(-dy, 0) : H + min(-dy, 0), max(-dx, 0) : W + min(-dx, 0)
    ]
    return b


def bands(r, n=5, lo=0.16, hi=0.92):
    b = np.clip(((r[..., 1] - lo) / (hi - lo) * n).astype(int), 0, n - 1)
    m = r[..., 0]
    t = np.where(m >= 0, r[..., 5], -999)
    up = shift(t, 1, 0, -999)
    b = np.where((m >= 0) & (t - up > 2.2) & (r[..., 6] > 0.25), np.minimum(b + 1, n - 1), b)  # light edge on top
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        q = shift(t, dy, dx, -999)
        b = np.where((m >= 0) & (q - t > 3.2), np.maximum(b - 1, 0), b)  # line where something is in front
    return b
