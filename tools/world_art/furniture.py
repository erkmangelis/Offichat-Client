"""The furniture. 32 pixels are one tile, x goes right, y up and z towards us. A thing stands on the tiles from its
bottom left corner (0, 0, 0) backwards, so z is negative. Things may be taller than their tiles."""

from shapes import *
from PIL import Image

rng = np.random.default_rng(3)


def hxc(s):
    return np.array([int(s[i : i + 2], 16) for i in (0, 2, 4)], float)


def grain(x, y, z, s=1):
    return np.sin(x * 0.23 * s + 3 * np.sin(z * 0.9 + y * 0.8)) * 0.5 + np.sin(x * 0.07 + z * 2.1 + y * 1.7) * 0.5


def hsh(a, b, c=0):
    v = np.sin(np.floor(a) * 12.9898 + np.floor(b) * 78.233 + c * 37.7) * 43758.5453
    return v - np.floor(v)


M = {}
N = ["none"]


def mat(name, col, tex=None, glow=0):
    M[name] = (hxc(col), tex, glow)
    N.append(name)


def wood(c, x, y, z):
    return c * (1 + 0.055 * np.sign(grain(x, y, z)))[..., None]


def woodv(c, x, y, z):
    return c * (1 + 0.055 * np.sign(grain(y, x, z)))[..., None]


def cloth(c, x, y, z):
    return c * (1 + 0.05 * (((np.floor(x) + np.floor(z) + np.floor(y)) % 2) * 2 - 1))[..., None]


def leaf(c, x, y, z):
    return c * (1 + 0.10 * (hsh(x / 2.3, y / 2.3, 1) - 0.5) * 2)[..., None]


def screen(c, x, y, z):
    o = np.broadcast_to(c, x.shape + (3,)).copy()
    r = np.floor(y / 2.2)
    w = hsh(r, r * 3) * 10 + 4
    u = x % 30
    a = (np.floor(y) % 2 == 0) & (u > 3) & (u < 4 + w)
    o[a] = hxc("bfe6f2")
    b = a & (hsh(r, r, 2) > 0.6)
    o[b] = hxc("f2c063")
    return o


def board(c, x, y, z):
    o = np.broadcast_to(c, x.shape + (3,)).copy()
    x = x - 48
    y = y - 14
    for X, Y, k in (
        (-32, 29, "f2d15c"),
        (-32, 21, "ef8f8a"),
        (-22, 27, "8fd0a8"),
        (-21, 19, "f2d15c"),
        (14, 21, "9fc4f5"),
    ):
        a = (x > X) & (x < X + 7) & (y > Y) & (y < Y + 6)
        o[a] = hxc(k)
    l = (
        ((np.abs(y - 31 - 3 * np.sin(x / 5)) < 0.8) & (x > -9) & (x < 12))
        | ((np.abs(y - 24) < 0.7) & (x > -9) & (x < 4))
        | ((np.abs(y - 20) < 0.7) & (x > -9) & (x < 8))
    )
    o[l] = hxc("5b7fd6")
    l = (
        (x > 25)
        & (x < 36)
        & (((np.abs(y - 33 + (x - 25) * 0.0) < 0.7)) | ((x % 4 < 2) & (y > 18) & (y < 20 + hsh(x / 4, 1) * 11)))
    )
    o[l] = hxc("e0655c")
    return o


def art1(c, x, y, z):
    y = y - 18
    x = x - 48
    o = np.broadcast_to(hxc("f4d9a8"), x.shape + (3,)).copy()
    o[y < 47 + 2 * np.sin(x / 4)] = hxc("d97b5c")
    o[y < 43 + 2 * np.sin(x / 3 + 2)] = hxc("7d4a68")
    o[(x % 1000 - 0) ** 2 * 0 + ((x - np.round(x / 400) * 400) - 4) ** 2 + (y - 54) ** 2 < 10] = hxc("fff3d0")
    return o


for a in [
    ("oak", "c08a5a", wood),
    ("oakl", "d9a877", wood),
    ("walnut", "7d5138", wood),
    ("walnutv", "8a5b40", woodv),
    ("white", "ece7df"),
    ("cream", "f0e4cf"),
    ("grey", "8b91a3"),
    ("steel", "b9c0cc"),
    ("dark", "3b3f52"),
    ("black", "2b2d3c"),
    ("screen", "2f5d86", screen, 1),
    ("paper", "f7f3ea"),
    ("navy", "44548a", cloth),
    ("navyd", "39476f", cloth),
    ("teal", "3f9a94", cloth),
    ("teall", "55b3ab", cloth),
    ("mustard", "e3ae48", cloth),
    ("rust", "c9624a", cloth),
    ("pink", "d78aa0", cloth),
    ("leaf", "5fa85a", leaf),
    ("leaf2", "3f8a5c", leaf),
    ("leaf3", "86bf5e", leaf),
    ("terra", "c8704e"),
    ("soil", "5b4036"),
    ("pot", "e9e2d4"),
    ("potd", "506082"),
    ("red", "d9544d"),
    ("green", "5fb37a"),
    ("blue", "5b8def"),
    ("yellow", "f2c063"),
    ("board", "fbfaf6", board),
    ("lamp", "ffe3a0", None, 1),
    ("glass", "bfe3ef"),
    ("water", "8fd0ef"),
    ("led", "7df0a0", None, 1),
    ("fur", "f0a860"),
    ("furw", "fff1e0"),
    ("eye", "2a2233"),
    ("nose", "e0788a"),
    ("vinyl", "23232f"),
    ("arc", "6a4fb0"),
    ("arcs", "ff7ac0", None, 1),
    ("art", "f4d9a8", art1),
    ("fire", "ffb040", None, 1),
    ("fire2", "ff7038", None, 1),
    ("brick", "b5614d"),
]:
    mat(*a)
# What stands on the desks of people.
mat("lava", "ff7a5c", None, 1)
mat("lavag", "b9a2ff", None, 1)
mat("skyb", "8ec6e6")
mat("duck", "f6cf4a")
mat("beak", "ee8a3c")
mat("gold", "e8b84a")
mat("charcoal", "4a4e63")
mat("charc", "43475a", cloth)
mat("rose", "e58aa0")
mat("milk", "e9cfae")
ID = {n: i for i, n in enumerate(N)}


class F(Model):
    def _a(s, t, m, *a):
        return super()._a(t, ID[m], *a)


K = 0.85


def paint(r):
    m = r[..., 0]
    H, W = m.shape
    out = np.zeros((H, W, 4))
    b = bands(r, 5, 0.14, 0.98)
    X, Y, Z = [r[..., i] for i in (2, 3, 4)]
    for u in np.unique(m):
        if u < 0:
            continue
        c, t, gl = M[N[int(u)]]
        q = m == u
        x, y, z = X[q], Y[q], Z[q]
        o = t(c, x, y, z) if t else np.broadcast_to(c, x.shape + (3,))
        if True:
            B = b[q] if not gl else np.maximum(b[q], 3)
            T = np.array(
                [
                    (0.50, 58, 38, 96, 0.25),
                    (0.70, 70, 50, 110, 0.14),
                    (0.87, 90, 70, 120, 0.05),
                    (1, 0, 0, 0, 0),
                    (1.07, 255, 240, 200, 0.16),
                ]
            )[B]
            o = o * T[:, :1] * (1 - T[:, 4:]) + T[:, 1:4] * T[:, 4:]
        out[q, :3] = np.clip(o, 0, 255)
        out[q, 3] = 255
    return out, m


def bake(f, w, h, ox, oy):
    """A picture of w by h pixels. The corner of the thing's tiles is at ox, oy."""
    r, sh, _ = down(f.render(w, h, ox, oy, 3, 1, K, True), 3)
    out, m = paint(r)
    a = np.clip(sh, 0, 0.55)
    for dy, dx in ((-1, 0), (1, 0), (0, 1), (0, -1)):
        q = shift(m, dy, dx, -1)
        e = (m < 0) & (out[..., 3] < 255) & (q >= 0)
        n = np.roll(out, (dy, dx), (0, 1))[e, :3]
        out[e, :3] = n * 0.3 * 0.8 + np.array([40, 26, 62]) * 0.45
        out[e, 3] = 255
    e = out[..., 3] == 0
    A = np.select([a > 0.34, a > 0.2, a > 0.09], [88, 58, 28], 0)
    out[e, :3] = (38, 24, 58)
    out[e, 3] = A[e]
    return out.clip(0, 255).astype(np.uint8)


def rbox(f, m, x0, x1, y0, y1, z0, z1, r=0.6, **a):
    return f.box(m, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), r, **a)


def leaves(f, c, n, R, ms, seed=1, w=3, up=0.5):
    r = np.random.default_rng(seed)
    for i in range(n):
        a = i * 2.4 + r.random() * 0.5
        e = up + r.random() * 0.75
        q = R * (0.75 + 0.35 * r.random())
        d = np.array([math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e) * 0.8])
        m = ms[i % len(ms)]
        p = np.array(c) + d * q * 0.62
        f.cap("leaf2", c, p, 0.5, 0.4)
        f.ell(m, p + d * q * 0.2, (q * 0.42, 1, w), yaw=-math.degrees(a), roll=math.degrees(e) * 0.75)


# each: (w,h,ox,oy, tiles it blocks (w,h), model)
def monitor(f, x, z, y=23, w=23):
    rbox(f, "dark", x - 5, x + 5, y - 0.6, y + 0.6, z - 3, z + 3)
    rbox(f, "dark", x - 1.3, x + 1.3, y, y + 6, z - 1.5, z + 0.5)
    rbox(f, "black", x - w / 2, x + w / 2, y + 4, y + 19, z - 1, z + 1, 1)
    rbox(f, "screen", x - w / 2 + 1.3, x + w / 2 - 1.3, y + 5.6, y + 17.8, z + 0.4, z + 1.5, 0.2)


def desk(seed=0, stuff=0):
    f = F()
    rbox(f, "oakl", 1, 63, 19.5, 22.5, -29, -3, 1)
    for x in (4, 60):
        rbox(f, "white", x - 1.6, x + 1.6, 0, 20, -27, -24)
        rbox(f, "white", x - 1.6, x + 1.6, 0, 20, -8, -5)
    rbox(f, "white", 41, 58, 4, 19.5, -26, -5, 0.8)
    for y in (6, 10.6, 15.2):
        rbox(f, "cream", 42, 57, y, y + 3.6, -5.4, -4.5, 0.3)
        rbox(f, "grey", 47.5, 51.5, y + 1.5, y + 2.3, -4.7, -3.9, 0.2)
    monitor(f, 28, -22)
    rbox(f, "white", 18, 37, 22.5, 23.6, -11, -5.5, 0.4)
    for i in range(3):
        rbox(f, "steel", 19, 36, 23.5, 24, -10.3 + 1.7 * i, -9.2 + 1.7 * i, 0.1)
    f.ell("white", (41.5, 23.3, -8), (1.5, 1.1, 2))
    if stuff == 0:
        f.cyl("potd", (54, 25.5, -20), 3.6, 6, 4, rd=0.6)
        leaves(f, (54, 28, -20), 11, 8, ["leaf", "leaf3"], 2, 1.9)
        f.cyl("rust", (8, 25, -11), 2.6, 5, rd=0.5).cyl("soil", (8, 27.2, -11), 1.9, 1.2)
    if stuff == 1:
        rbox(f, "paper", 46, 57, 22.5, 23.3, -14, -6, 0.2, yaw=8)
        rbox(f, "paper", 47, 57, 23, 23.8, -15, -7, 0.2, yaw=-6)
        f.cyl("yellow", (53, 25.5, -22), 2.6, 6, rd=0.5)
        for a, c in ((-1, "red"), (0.6, "blue"), (1.4, "green")):
            f.cap(c, (53 + a, 27, -22), (53 + a * 2.2, 33, -22), 0.55)
        rbox(f, "mustard", 5, 12, 22.5, 31, -25, -23.8, 0.3)
    if stuff == 2:
        f.cyl("dark", (54, 23, -22), 3.4, 1.4).cap("dark", (54, 23, -22), (50, 35, -22), 0.7).cap(
            "dark", (50, 35, -22), (55, 40, -18), 0.7
        ).cyl("red", (56, 39, -16), 3.9, 4.5, 2, rd=0.4, pitch=-10).ell("lamp", (56, 37, -15.5), (2.6, 1.5, 2.6))
        rbox(f, "rust", 5, 14, 22.5, 24.3, -15, -7, 0.3)
        rbox(f, "teal", 5.6, 13.4, 24.3, 26, -14.6, -7.6, 0.3)
    return 64, 64, 0, 62, f


def chair(d, color="navy"):
    f = F()
    f.push((16, 0, -15), yaw=dict(down=0, up=180, left=-90, right=90)[d])
    for a in range(5):
        t = a * 72 + 18
        x, z = 8 * math.cos(math.radians(t)), 8 * math.sin(math.radians(t))
        f.cap("dark", (0, 3.2, 0), (x, 2.2, z), 1.2, 0.9)
        f.ell("black", (x, 1.3, z), (1.6, 1.4, 1.6))
    f.cyl("steel", (0, 6, 0), 1.4, 7)
    f.box(color, (0, 11, 0), (17, 4.4, 16), 2.2)
    f.box(color, (0, 22, -8.4), (16, 16, 3.8), 1.9, pitch=-6)
    f.box("dark", (0, 16, -9.5), (3, 10, 1.4), 0.5)
    for s in (-1, 1):
        f.cap("dark", (s * 9, 16.5, -5), (s * 9, 16.5, 4), 1.1).cap("dark", (s * 9, 16.5, -2), (s * 8, 11, -2), 0.8)
    return 32, 48, 0, 46, f


def plant(k=0):
    f = F()
    if k == 0:
        f.cyl("pot", (16, 5.5, -15), 5.6, 11, 7.2, rd=0.8)
        f.cyl("soil", (16, 10.6, -15), 6, 1.4)
        leaves(f, (16, 11, -15), 22, 21, ["leaf", "leaf2", "leaf3"], 5, 3.9, 0.55)
    elif k == 1:
        for s in (-1, 1):
            f.cap("walnut", (16 + s * 6, 0, -10), (16 + s * 5, 8, -12), 0.9)
            f.cap("walnut", (16 + s * 6, 0, -20), (16 + s * 5, 8, -18), 0.9)
        f.cyl("terra", (16, 11, -15), 6.3, 10, 7.6, rd=0.8)
        f.cyl("soil", (16, 15.6, -15), 6.4, 1.4)
        r = np.random.default_rng(8)
        for i in range(9):
            a = i * 2.4
            h = 14 + r.random() * 14
            p = (16 + math.cos(a) * (5 + 5 * r.random()), 16 + h, -15 + math.sin(a) * 6)
            f.cap("leaf2", (16, 15, -15), p, 0.6)
            f.ell(["leaf", "leaf2", "leaf3"][i % 3], p, (5.2, 1.3, 4.4), roll=math.cos(a) * -35, pitch=25)
    return 32, 64, 0, 62, f


def sofa():
    f = F()
    rbox(f, "teal", 3, 93, 4, 13, -27, -3, 2.5)
    rbox(f, "teal", 3, 93, 8, 27, -29, -20, 4)
    for s in (0, 1, 2):
        rbox(f, "teall", 10 + s * 25.4, 34.6 + s * 25.4, 11, 17.5, -22, -2, 2.8)
        rbox(f, "teall", 10 + s * 25.4, 34.6 + s * 25.4, 16, 28, -24, -18, 3)
    for x in (2, 86):
        rbox(f, "teal", x, x + 8.5, 4, 20, -28, -1, 3.5)
    for x in (7, 89):
        rbox(f, "walnut", x - 1.3, x + 1.3, 0, 5, -5, -3)
        rbox(f, "walnut", x - 1.3, x + 1.3, 0, 5, -27, -25)
    f.box("mustard", (17, 22, -14.5), (12, 11, 4), 2, roll=14, pitch=-16)
    f.box("rust", (79, 22, -14.5), (11, 10.5, 4), 2, roll=-11, pitch=-16)
    return 96, 52, 0, 50, f


def arm(d):
    f = F()
    f.push((16, 0, -15), yaw=dict(down=0, left=-90, right=90)[d])
    f.box("mustard", (0, 8, 0), (24, 8, 24), 3).box("mustard", (0, 17, -10), (24, 22, 6), 3).box(
        "mustard", (0, 14, 2), (15, 5, 17), 2.2
    )
    for s in (-1, 1):
        f.box("mustard", (s * 10.5, 13, 1), (5, 9, 20), 2.3)
        f.cap("walnut", (s * 9, 0, 9), (s * 8, 5, 8), 1).cap("walnut", (s * 9, 0, -9), (s * 8, 5, -8), 1)
    return 32, 46, 0, 44, f


def ctable():
    f = F()
    f.cyl("oak", (32, 13, -15), 0, 0) if 0 else None
    rbox(f, "oak", 4, 60, 11, 14, -26, -4, 1.5)
    for x in (8, 56):
        rbox(f, "walnut", x - 1.4, x + 1.4, 0, 11, -23, -20.5)
        rbox(f, "walnut", x - 1.4, x + 1.4, 0, 11, -9, -6.5)
    rbox(f, "paper", 12, 24, 14, 15, -19, -10, 0.2, yaw=10)
    rbox(f, "rust", 13, 22, 15, 16, -18, -11, 0.2, yaw=-9)
    f.cyl("white", (44, 16.5, -14), 2.7, 5, rd=0.5).cyl("soil", (44, 18.6, -14), 2, 1).tor(
        "white", (47, 16.5, -14), 1.5, 0.5, pitch=90
    )
    return 64, 40, 0, 38, f


def shelf():
    f = F()
    rbox(f, "walnut", 2, 62, 0, 64, -22, -2, 1)
    r = np.random.default_rng(12)
    f.g += 0
    for y in (4, 24, 44):
        rbox(f, "walnut", 5, 59, y, y + 17, -18, 4, 0.3, cut=True)
    for j, y in enumerate((4, 24, 44)):
        x = 6.0
        while x < 56:
            w = 2.2 + r.random() * 2.2
            h = 9 + r.random() * 6
            if r.random() < 0.14:
                x += 5
                continue
            if x + w > 57:
                break
            rbox(
                f,
                ["rust", "teal", "mustard", "navy", "cream", "pink", "green", "red"][r.integers(8)],
                x,
                x + w,
                y,
                y + h,
                -16,
                -5,
                0.3,
            )
            x += w + 0.25
    f.cyl("pot", (50, 66.5, -12), 3.5, 5, 4.2)
    leaves(f, (50, 69, -12), 12, 10, ["leaf", "leaf3"], 4, 2.2)
    f.ell("yellow", (14, 67.5, -12), (3.4, 3.4, 3.4))
    rbox(f, "dark", 11, 17, 64, 65, -14, -10)
    return 64, 92, 0, 90, f


def counter(what):
    f = F()
    rbox(f, "white", 0, 64, 0, 23 if what != "sink" else 19, -29, -4, 0.6)
    rbox(f, "oak", -1, 65, 23 if what != "sink" else 19, 26, -30, -2.5, 0.8)
    if what == "sink":
        rbox(f, "steel", 8, 36, 20.5, 28, -24, -8, 1.5, cut=True)
    rbox(f, "dark", 1, 63, 0, 2.5, -27, -3.7, 0.1)
    for x in (1.5, 17, 33, 48.5):
        rbox(f, "cream", x, x + 14, 4, 21.5, -4.6, -3.6, 0.5)
        rbox(f, "steel", x + 5, x + 9, 18, 19, -3.9, -2.7, 0.3)
    if what == "sink":
        rbox(f, "steel", 8.5, 35.5, 19, 21, -23.5, -8.5, 0.5)
        f.cap("steel", (21, 26, -26), (21, 35, -26), 1.1).cap("steel", (21, 35, -26), (21, 35, -19), 1.1).cap(
            "steel", (21, 35, -19), (21, 32, -18.5), 1
        )
        for i, c in enumerate(("rust", "teal", "cream")):
            f.cyl(c, (43 + i * 7, 28.5, -20), 2.7, 5, rd=0.5).tor(c, (46 + i * 7, 28.5, -20), 1.3, 0.5, pitch=90)
    else:
        rbox(f, "red", 8, 32, 26, 47, -26, -9, 2.5)
        rbox(f, "dark", 11, 29, 29, 38, -12, -4, 0.8)
        rbox(f, "steel", 10, 30, 26, 28, -14, -4, 0.5)
        f.cyl("steel", (20, 39, -9), 2.4, 3).cap("steel", (17.5, 37.5, -9), (17.5, 36, -9), 0.6).cap(
            "steel", (22.5, 37.5, -9), (22.5, 36, -9), 0.6
        )
        f.ell("led", (13, 43, -8.6), (1.1, 1.1, 0.8))
        f.ell("yellow", (17, 43, -8.6), (1.1, 1.1, 0.8))
        rbox(f, "steel", 22, 29, 41.5, 44.5, -9.2, -8.2, 0.3)
        for i in range(3):
            f.cyl("white", (12 + i * 7, 49, -18), 2.6, 4.4, rd=0.5)
        f.cyl("glass", (48, 31, -18), 4.6, 10, rd=0.8).cyl("soil", (48, 29, -18), 4.8, 6).cyl(
            "oak", (48, 37, -18), 4.8, 2
        )
        f.cyl("cream", (58, 29, -14), 3.3, 6)
    return 64, 70, 0, 68, f


def fridge():
    f = F()
    rbox(f, "teall", 2, 30, 1.5, 60, -27, -4, 3)
    rbox(f, "teall", 3, 29, 38, 58.5, -5, -3, 1.2)
    rbox(f, "teall", 3, 29, 3, 36.5, -5, -3, 1.2)
    rbox(f, "steel", 5.5, 7.3, 42, 53, -3, -1.3, 0.6)
    rbox(f, "steel", 5.5, 7.3, 22, 34, -3, -1.3, 0.6)
    rbox(f, "paper", 16, 22, 46, 53, -3.4, -2.6, 0.2)
    rbox(f, "yellow", 21, 26, 42, 47, -3.4, -2.5, 0.2)
    rbox(f, "red", 13, 16, 27, 30, -3.4, -2.5, 0.2)
    return 32, 80, 0, 78, f


def cooler():
    f = F()
    rbox(f, "white", 7, 25, 0, 31, -23, -7, 2)
    rbox(f, "grey", 10, 22, 15, 25, -9, -6, 0.6)
    f.ell("blue", (13.5, 23, -5.8), (1.2, 1.2, 0.9))
    f.ell("red", (18.5, 23, -5.8), (1.2, 1.2, 0.9))
    f.cyl("steel", (16, 33, -15), 4.3, 4)
    f.cyl("water", (16, 43, -15), 7.2, 15, rd=2.6)
    f.cyl("glass", (16, 51, -15), 6.2, 2.4, rd=0.9)
    return 32, 62, 0, 60, f


def wboard():
    f = F()
    rbox(f, "steel", 4, 92, 20, 62, -26, -23, 1)
    rbox(f, "steel", 8, 88, 19, 20.5, -24, -19, 0.5)
    f.push((48, 14, 0))
    rbox(f, "board", -41, 41, 8.5, 45, -24, -22.4, 0.3)
    f.pop()
    for i, c in enumerate(("red", "blue", "green")):
        f.cap(c, (20 + i * 9, 21.3, -20.5), (26 + i * 9, 21.3, -20.5), 0.9)
    for x in (12, 84):
        f.cap("steel", (x, 0, -14), (x, 20, -25), 1.2)
    return 96, 70, 0, 68, f


def mtable():
    f = F()
    rbox(f, "walnut", 2, 126, 18, 21.5, -54, -10, 4)
    for x in (24, 104):
        rbox(f, "dark", x - 2, x + 2, 1, 18, -34, -30)
        rbox(f, "dark", x - 3, x + 3, 0, 2, -46, -18, 0.8)
    for x, z, y in ((28, -22, 180), (70, -22, 180), (54, -43, 0), (98, -43, 0)):
        f.push((x, 21.5, z), yaw=y)
        rbox(f, "steel", -7, 7, 0, 1, -4.5, 4.5, 0.4)
        rbox(f, "steel", -7, 7, 0, 10, 4.3 if 0 else 4.6, 5.6, 0.4, pitch=0)
        rbox(f, "screen", -6, 6, 1.5, 9, 3.9, 4.7, 0.1)
        f.pop()
    f.cyl("cream", (64, 23, -32), 5, 3, 6.5)
    leaves(f, (64, 24, -32), 9, 8, ["leaf", "leaf3"], 9, 2)
    rbox(f, "paper", 84, 94, 21.5, 22, -28, -18, 0.1, yaw=6)
    f.cyl("rust", (46, 24, -26), 2.5, 5).cyl("white", (112, 24, -30), 2.5, 5)
    return 128, 80, 0, 78, f


def arcade():
    f = F()
    rbox(f, "arc", 3, 29, 0, 24, -28, -4, 1)
    rbox(f, "arc", 3, 29, 24, 62, -28, -13, 1)
    rbox(f, "arc", 3, 29, 54, 64, -28, -6, 1.5)
    rbox(f, "arcs", 5, 27, 56, 62, -6.6, -5.4, 0.3)
    rbox(f, "black", 5.5, 26.5, 32, 53, -14, -11.8, 0.5)
    rbox(f, "screen", 7.5, 24.5, 34, 51, -12.3, -11, 0.3)
    f.box("dark", (16, 25.5, -8.5), (25, 3, 11), 1, pitch=12)
    f.cap("steel", (10, 26, -8), (10, 30, -8), 0.7)
    f.ell("red", (10, 31, -8), (1.8, 1.8, 1.8))
    for i, c in enumerate(("yellow", "green", "blue")):
        f.ell(c, (17 + i * 3.6, 27.3, -8), (1.3, 1, 1.3))
    rbox(f, "black", 11, 21, 6, 16, -4.6, -3.4, 0.4)
    return 32, 84, 0, 82, f


def flamp():
    f = F()
    f.cyl("dark", (16, 1, -14), 6.5, 2, rd=0.7).cap("dark", (16, 1, -14), (16, 50, -14), 0.95).cyl(
        "lamp", (16, 54, -14), 9.5, 13, 6.2, rd=1.2
    )
    return 32, 78, 0, 76, f


def round_table():
    f = F()
    f.cyl("dark", (32, 1.2, -15), 10, 2.4).cyl("steel", (32, 10, -15), 2, 18)
    f.group()
    f.cyl("white", (18, 19.6, -15), 14, 3.2, k=0.01).cyl("white", (46, 19.6, -15), 14, 3.2, k=0.01)
    rbox(f, "white", 18, 46, 18, 21.2, -29, -1, 1, k=0.01)
    f.cyl("rust", (21, 23.6, -17), 2.7, 5, rd=0.5).cyl("soil", (21, 25.8, -17), 2, 1).tor(
        "rust", (24, 23.6, -17), 1.5, 0.5, pitch=90
    )
    f.cyl("teal", (45, 23.6, -11), 2.7, 5, rd=0.5).cyl("soil", (45, 25.8, -11), 2, 1)
    f.cyl("cream", (34, 21.8, -19), 5, 1, rd=0.4)
    for x, z in ((32, -19), (35.5, -20), (34.5, -17.4)):
        f.ell("oak", (x, 23, z), (2, 1.2, 2))
    return 64, f


def legs(f, w, y=17, m="walnut"):
    for x in (6, w - 6):
        for z in (-25, -6):
            rbox(f, m, x - 1.7, x + 1.7, 0, y, z - 1.7, z + 1.7)


def tic_tac_toe_table():
    f = F()
    rbox(f, "oak", 2, 62, 16, 20, -29, -2, 1.5)
    legs(f, 64)
    rbox(f, "paper", 19, 45, 20, 20.9, -28.5, -2.5, 0.3)
    for i in (1, 2):
        rbox(f, "dark", 19 + i * 8.7 - 0.5, 19.9 + i * 8.7, 20.5, 21.3, -28, -3, 0.1)
        rbox(f, "dark", 19.5, 44.5, 20.5, 21.3, -28.5 + i * 8.7 - 0.5, -28 + i * 8.7 + 0.4, 0.1)
    for c, r in ((0, 0), (1, 1)):
        f.tor("blue", (23.4 + c * 8.7, 21.6, -24.2 + r * 8.7), 2.4, 0.9)
    for c, r in ((2, 0), (0, 2)):
        x, z = 23.4 + c * 8.7, -24.2 + r * 8.7
        f.cap("red", (x - 2.2, 21.6, z - 2.2), (x + 2.2, 21.6, z + 2.2), 0.9).cap(
            "red", (x + 2.2, 21.6, z - 2.2), (x - 2.2, 21.6, z + 2.2), 0.9
        )
    return 64, f


def connect_four_table():
    f = F()
    rbox(f, "oak", 2, 62, 16, 20, -29, -2, 1.5)
    legs(f, 64)
    rbox(f, "navyd", 9, 55, 20, 22.5, -20, -9, 0.6)
    rbox(f, "blue", 11, 53, 22, 54, -17, -12.5, 1.2)
    for c in range(6):
        for r in range(4):
            k = (c * 5 + r * 3) % 4
            m = "dark" if r > 1 + (c * 3) % 3 else "yellow" if k % 2 else "red"
            f.ell(m, (16.2 + c * 6.3, 26.6 + r * 7.3, -12.4), (2.5, 2.9, 0.9))
    return 64, f


def pong_table():
    f = F()
    rbox(f, "green", 1, 63, 17, 20, -30, -1, 0.8)
    legs(f, 64, 17, "dark")
    rbox(f, "paper", 2.2, 61.8, 19.6, 20.4, -16, -15, 0.1)
    for x in (2, 62):
        rbox(f, "paper", x - 0.6, x + 0.6, 19.6, 20.4, -29.5, -1.5, 0.1)
    for z in (-29.2, -1.8):
        rbox(f, "paper", 2, 62, 19.6, 20.4, z - 0.6, z + 0.6, 0.1)
    rbox(f, "white", 31.3, 32.7, 20, 26, -31, 0, 0.3)
    for x, c, z in ((11, "red", -10), (53, "blue", -20)):
        f.cyl(c, (x, 21.3, z), 4, 1.3, rd=0.4).cap(
            "walnut", (x + 3, 21.3, z + 2), (x + 6.5 if x < 32 else x + 6, 21.3, z + 5), 1
        )
    f.ell("paper", (40, 22.4, -13), (1.5, 1.5, 1.5))
    return 64, f


def drawing_board():
    f = F()
    for x in (14, 82):
        f.cap("walnut", (x, 0, -14), (x, 58, -20), 1.7).cap("walnut", (x, 0, -28), (x, 58, -21), 1.5)
    rbox(f, "walnut", 4, 92, 17, 59, -18, -15, 1)
    rbox(f, "paper", 7, 89, 20, 56, -15.4, -14.3, 0.2)
    rbox(f, "walnut", 4, 92, 14.5, 17.5, -16, -10, 0.6)
    f.cyl("yellow", (24, 40, -14.2), 7, 0.9, pitch=90)
    for a in range(8):
        t = a * 0.785
        f.cap(
            "yellow",
            (24 + 9 * math.cos(t), 40 + 9 * math.sin(t), -14),
            (24 + 11.5 * math.cos(t), 40 + 11.5 * math.sin(t), -14),
            0.9,
        )
    rbox(f, "rust", 54, 70, 26, 37, -14.6, -13.6, 0.2)
    f.cap("navyd", (52, 37, -13.8), (62, 46, -13.8), 1.3).cap("navyd", (62, 46, -13.8), (72, 37, -13.8), 1.3)
    rbox(f, "navyd", 60, 64.5, 26, 32, -14, -13.2, 0.1)
    f.cap("green", (10, 24.5, -13.9), (44, 25.5, -13.9), 1.2).cap("green", (44, 25.5, -13.9), (86, 24, -13.9), 1.2)
    for i, c in enumerate(("red", "blue", "green", "yellow")):
        f.cap(c, (24 + i * 12, 18.6, -12), (31 + i * 12, 18.6, -12), 1)
    return 96, f


def tag_flag():
    f = F()
    f.cyl("dark", (16, 1.6, -15), 9, 3.2, 7.5, rd=0.8).cyl("steel", (16, 30, -15), 1.2, 58).ell(
        "yellow", (16, 60, -15), (2.3, 2.3, 2.3)
    )
    f.group()
    for i in range(7):
        f.box(
            "red", (18.5 + i * 2.6, 49.5 - 0.5 * i, -15 + 1.6 * math.sin(i * 0.9)), (3.6, 14 - 0.5 * i, 1.6), 0.7, k=0.8
        )
    return 32, f


def coffee_machine():
    f = F()
    rbox(f, "white", 0, 32, 0, 23, -29, -4, 0.6)
    rbox(f, "oak", -0.5, 32.5, 23, 26, -30, -2.5, 0.8)
    rbox(f, "dark", 1, 31, 0, 2.5, -27, -3.7, 0.1)
    rbox(f, "cream", 2, 30, 4, 21.5, -4.6, -3.6, 0.5)
    rbox(f, "steel", 13, 19, 18, 19, -3.9, -2.7, 0.3)
    rbox(f, "red", 4, 28, 26, 47, -26, -9, 2.5)
    rbox(f, "dark", 7, 25, 29, 38, -12, -4, 0.8)
    rbox(f, "steel", 6, 26, 26, 28, -14, -4, 0.5)
    f.cyl("steel", (16, 39, -9), 2.4, 3).cap("steel", (13.5, 37.5, -9), (13.5, 36, -9), 0.6).cap(
        "steel", (18.5, 37.5, -9), (18.5, 36, -9), 0.6
    )
    f.cyl("white", (16, 30.3, -8), 2.3, 4.2, rd=0.4)
    f.ell("led", (9, 43, -8.6), (1.1, 1.1, 0.8))
    f.ell("yellow", (13, 43, -8.6), (1.1, 1.1, 0.8))
    rbox(f, "steel", 18, 25, 41.5, 44.5, -9.2, -8.2, 0.3)
    for i in range(3):
        f.cyl("white", (8 + i * 7, 49, -18), 2.6, 4.4, rd=0.5)
    return 32, f


def counter_plain():
    f = F()
    rbox(f, "white", 0, 64, 0, 23, -29, -4, 0.6)
    rbox(f, "oak", -1, 65, 23, 26, -30, -2.5, 0.8)
    rbox(f, "dark", 1, 63, 0, 2.5, -27, -3.7, 0.1)
    for x in (1.5, 17, 33, 48.5):
        rbox(f, "cream", x, x + 14, 4, 21.5, -4.6, -3.6, 0.5)
        rbox(f, "steel", x + 5, x + 9, 18, 19, -3.9, -2.7, 0.3)
    rbox(f, "steel", 7, 24, 26, 37, -23, -12, 2.4)
    for z in (-20, -15):
        rbox(f, "dark", 9, 22, 36, 37.6, z - 0.9, z + 0.9, 0.1)
        rbox(f, "oakl", 11, 20, 36, 40, z - 0.8, z + 0.8, 0.5)
    f.cyl("cream", (38, 28, -17), 6.5, 4, 5, rd=1.4)
    for x, z, c in ((35, -18, "red"), (40, -19, "green"), (38, -14.5, "yellow"), (41.5, -15.5, "red")):
        f.ell(c, (x, 31.5, z), (2.8, 2.7, 2.8))
    f.cyl("glass", (52, 31.5, -20), 3.4, 11, rd=0.7).cyl("oak", (52, 29, -20), 3, 5).cyl(
        "walnut", (52, 38, -20), 3.6, 2
    )
    f.cyl("glass", (59, 30.5, -15), 3, 9, rd=0.7).cyl("green", (59, 29, -15), 2.7, 5).cyl(
        "walnut", (59, 36, -15), 3.2, 2
    )
    return 64, f


def stage():
    f = F()
    rbox(f, "walnut", 0, 128, 0, 5, -63, -1, 0.8)
    for i in range(6):
        rbox(f, "oak", 1 + i * 21.1, 21.6 + i * 21.1, 4, 5.8, -62.5, -1.6, 0.3)
    for i in range(8):
        f.ell("lamp", (8 + i * 16, 3, -0.8), (1.5, 1.5, 0.9))
    return 128, f


def old(r):
    """Width and model of the pieces that also name the size of their picture."""
    return r[0], r[4]


FURNITURE = {
    "desk": old(desk(0, 0)),
    "desk-2": old(desk(0, 1)),
    "desk-3": old(desk(0, 2)),
    "plant": old(plant(0)),
    "plant-2": old(plant(1)),
    "sofa": old(sofa()),
    "coffeeTable": old(ctable()),
    "bookshelf": old(shelf()),
    "counter": old(counter("sink")),
    "counter-2": counter_plain(),
    "coffeeMachine": coffee_machine(),
    "fridge": old(fridge()),
    "waterCooler": old(cooler()),
    "whiteboard": old(wboard()),
    "meetingTable": old(mtable()),
    "arcade": old(arcade()),
    "lamp": old(flamp()),
    "roundTable": round_table(),
    "ticTacToeTable": tic_tac_toe_table(),
    "connectFourTable": connect_four_table(),
    "pongTable": pong_table(),
    "drawingBoard": drawing_board(),
    "tagFlag": tag_flag(),
    "stage": stage(),
}
for facing in ("up", "down", "left", "right"):
    FURNITURE["chair_" + facing] = old(chair(facing))
for facing in ("left", "right"):
    FURNITURE["armchair_" + facing] = old(arm(facing))
