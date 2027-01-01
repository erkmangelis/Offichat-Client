import numpy as np, math
from shapes import *

S, H, T, P, SH, EY, WH, CH, MO, T2, AC, AC2, MUG, RED, DK = range(1, 16)
W, HT, OX, OY = 64, 76, 32, 66
AA, BB = math.sin(math.radians(33)), math.cos(math.radians(33))
sn = lambda u: math.sin(2 * math.pi * u)
cs = lambda u: math.cos(2 * math.pi * u)


def ik(a, b, l, hint):
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    n = np.linalg.norm(d) + 1e-6
    if n > 2 * l * 0.995:
        b = a + d / n * 2 * l * 0.995
        d = b - a
        n = np.linalg.norm(d)
    h = np.array(hint, float)
    h -= d * (h @ d) / n / n
    h /= np.linalg.norm(h) + 1e-6
    return (a + b) / 2 + h * math.sqrt(max(l * l - n * n / 4, 0)), b


def base():
    return dict(
        hip=[0, 13, 0],
        lean=0,
        sway=0,
        tw=0,
        head=[0, 0, 0],
        ht=[0, 0, 0],
        L=[-8.6, -10.5, 1.2],
        R=[8.6, -10.5, 1.2],
        fL=[-3.6, 0, 0],
        fR=[3.6, 0, 0],
        eye="open",
        mouth="smile",
        prop=None,
        elL=[-1, 0, -0.5],
        elR=[1, 0, -0.5],
        sq=1,
    )


def pose(a, u, side=False):
    if a.startswith("seated_"):
        p = pose(a[7:], u)
        p["hip"][1] -= 4
        p["fL"] = [-3.8, 0, 8]
        p["fR"] = [3.8, 0, 8]
        p["sway"] = 0
        return p
    p = base()
    b = p["hip"]
    if a == "idle":
        k = (1 - cs(u)) / 2
        p["sq"] = 1 - 0.025 * k
        p["head"][1] = -0.7 * k
        p["L"][1] -= -0.5 * k
        p["R"][1] -= -0.5 * k
    elif a == "blink":
        p["eye"] = "shut"
    elif a == "walk":
        s = sn(u)
        c = cs(u)
        st = 6.2

        def foot(t):
            t %= 1
            return (
                (st * (1 - 4 * t), 0) if t < 0.5 else (-st * cs((t - 0.5)) * 1, 4.2 * math.sin(math.pi * (t - 0.5) * 2))
            )

        zL, yL = foot(u)
        zR, yR = foot(u + 0.5)
        p["fL"][1:] = [yL, zL]
        p["fR"][1:] = [yR, zR]
        b[1] = 12.6 + 1.1 * abs(s)
        b[0] = 0.5 * s
        p["lean"] = 4
        p["tw"] = 9 * c
        p["L"][2] = 1 - 5.6 * c
        p["R"][2] = 1 + 5.6 * c
        p["L"][1] += 1.2 * abs(c)
        p["R"][1] += 1.2 * abs(c)
        p["head"][1] = -0.5 * abs(c)
        p["ht"][2] = 1.5 * s
    elif a in ("sit", "type"):
        b[1] = 9
        p["fL"] = [-3.8, 0, 8]
        p["fR"] = [3.8, 0, 8]
        p["L"] = [-5.5, -8, 6.5]
        p["R"] = [5.5, -8, 6.5]
        if a == "type":
            p["L"] = [-4, -5.5 + 1.3 * max(0, sn(u)), 9]
            p["R"] = [4, -5.5 + 1.3 * max(0, -sn(u)), 9]
            p["ht"][0] = 3 * sn(u)
            p["lean"] = 5
        else:
            k = (1 - cs(u)) / 2
            p["sq"] = 1 - 0.025 * k
            p["head"][1] = -0.6 * k
    elif a == "wave":
        k = sn(u * 2)
        p["R"] = [14 + 2.4 * k, 8.5, 3]
        p["elR"] = [1, -0.6, 0]
        p["mouth"] = "open"
        p["ht"][2] = -5
        p["sway"] = -2
    elif a == "laugh":
        k = abs(sn(u))
        p["eye"] = "happy"
        p["mouth"] = "big"
        p["L"] = [-2.5, -7, 6.5]
        p["R"] = [2.5, -6, 6.8]
        b[1] = 13 - 1.1 * k
        p["head"] = [0, -0.9 * k, 0]
        p["ht"][1] = -10 + 7 * k
        p["sq"] = 1 - 0.05 * k
    elif a == "sip":
        k = max(0, min(1, 1.35 * (1 - cs(u)) / 2))
        p["prop"] = "mug"
        p["R"] = [6.6 - 2.8 * k, -6 + 8.5 * k, 7.5 + 1 * k]
        p["elR"] = [1, -1, 0]
        p["ht"][1] = -7 * k
        p["eye"] = "shut" if k > 0.8 else "open"
        p["mouth"] = "none" if k > 0.5 else "smile"
    elif a == "thumb":
        k = (1 - cs(u)) / 2
        p["R"] = [6.5, -0.5 + 1.5 * k, 9.5]
        p["elR"] = [1, -1, 0]
        p["eye"] = "happy"
        p["mouth"] = "open"
        p["prop"] = "thumb"
        p["head"][1] = -0.6 * k
    elif a == "hand":
        p["R"] = [14.2, 11 + 0.7 * sn(u), 1]
        p["elR"] = [1, 0, 0]
        p["mouth"] = "smile"
        p["sq"] = 1.02
    elif a == "heart":
        k = 0.5 - 0.5 * cs(u)
        p["L"] = [-1.9, 0, 8.8]
        p["R"] = [1.9, 0, 8.8]
        p["elL"] = [-1, -1, 0]
        p["elR"] = [1, -1, 0]
        p["eye"] = "happy"
        p["prop"] = "heart"
        p["k"] = k
        p["ht"][2] = 6 * sn(u)
    elif a == "think":
        p["R"] = [2.6, 1, 8.3]
        p["elR"] = [1, -1, 0]
        p["L"] = [1.5, -7, 6.5]
        p["ht"] = [10, -7, 7 + 2 * sn(u)]
        p["mouth"] = "flat"
        p["look"] = 1
    elif a == "sleep":
        b[1] = 9
        p["fL"] = [-3.8, 0, 8]
        p["fR"] = [3.8, 0, 8]
        p["L"] = [-4, -8, 7]
        p["R"] = [4, -8, 7]
        k = (1 - cs(u)) / 2
        p["ht"] = [0, 14 + 2 * k, 9]
        p["head"] = [0, -1.2 - 0.7 * k, 1.5]
        p["eye"] = "shut"
        p["mouth"] = "none"
        p["sq"] = 1 - 0.03 * k
    return p


def build(p, yaw=0, outfit="tee", hair=None, acc=None):
    m = Model()
    m.push(yaw=yaw)
    hx, hy, hz = p["hip"]
    Hp = np.array([hx, hy, hz])
    for sd, ft in ((-1, p["fL"]), (1, p["fR"])):
        a = Hp + [sd * 3.3, 0, 0]
        f = np.array(ft, float) + [0, 2.3, 0]
        k, f = ik(a, f, 6.1, (0, 0, 1))
        m.cap(P, a, k, 3.5, 3.1).cap(P, k, f + [0, 0.9, 0], 3.1, 2.8, k=1)
        if outfit == "dress":
            m.p[-1][4] = m.p[-2][4] = S
        m.ell(SH, f + [0, -0.2, 1.5], (2.9, 2.3, 4.2))
        m.box(WH, f + [0, -1.9, 1.5], (5, 0.9, 7.6), 0.45)
    q = p["sq"]
    m.push((hx, hy, hz), pitch=p["lean"], roll=p["sway"], yaw=p["tw"])
    sh = 13.2 * q
    m.group()
    top = T
    m.ell(top, (0, 1.4, 0), (6.6, 4.6, 5), k=0.01).cyl(top, (0, sh * 0.5, 0), 6.7, sh * 0.95, 5.9, rd=3, k=2).ell(
        top, (0, sh - 1.6, 0), (7.2, 3.4, 4.7), k=2
    )
    if outfit == "dress":
        m.cyl(top, (0, -1.4, 0), 8.9, 9, 5.8, rd=1.4, k=1.6)
    if outfit == "hoodie":
        m.ell(T, (0, 2.3, 0), (7.5, 3, 5.9), k=1)
        m.tor(T, (0, sh - 0.3, -0.9), 4.9, 2.1, pitch=12)
        m.box(T, (0, 4, 5.1), (8, 4.6, 1.6), 0.8)
        m.cap(T2, (-1.7, sh - 1.2, 4.9), (-1.9, sh - 5.2, 6.3), 0.5).cap(
            T2, (1.7, sh - 1.2, 4.9), (1.9, sh - 5.2, 6.3), 0.5
        )
    if outfit == "blazer":
        m.box(T2, (0, sh * 0.66, 4.2), (4.6, sh * 0.9, 4.4), 1.2)
        m.cap(AC2, (0, sh - 1.4, 6), (0, sh * 0.42, 6.8), 0.95, 1.3)
        m.cap(T, (-2.6, sh - 0.6, 5), (-1.4, 4, 6.5), 1.25).cap(T, (2.6, sh - 0.6, 5), (1.4, 4, 6.5), 1.25)
    if outfit == "tee":
        m.tor(T2, (0, sh - 0.2, 0.3), 3.2, 0.9, pitch=8)
    if outfit == "sweater":
        m.tor(T, (0, sh + 0.2, 0.2), 3.3, 1.3, pitch=8)
        m.cyl(T2, (0, sh * 0.63, 0), 7.15, 2.3, 7.05, rd=0.6)
        m.cyl(T, (0, 0.6, 0), 6.9, 2, 6.9, rd=0.8)
    m.cap(S, (0, sh - 1, 0), (0, sh + 3, 0), 2.8)
    for sd, h, e in ((-1, p["L"], p["elL"]), (1, p["R"], p["elR"])):
        a = np.array([sd * 6.5, sh - 2.2, 0])
        k, w = ik(a, a + np.array(h) - [sd * 6.5, -0.0, 0], 6.1, e)
        m.cap(T, a, k, 2.9, 2.5)
        bare = outfit in ("tee", "dress")
        m.cap(S if bare else T, k, w, 2.05 if bare else 2.5, 1.9 if bare else 2.3, k=0.01 if bare else 1)
        if outfit == "sweater" or outfit == "blazer":
            m.cap(T2, k + (w - k) * 0.78, k + (w - k) * 0.95, 2.55)
        m.ell(S, w + (w - k) / 6.1 * 1.3, (2.35, 2.4, 2.35))
        if sd == 1 and p["prop"] == "thumb":
            m.cap(S, w + [0, 1, 0.6], w + [0, 5.2, 0.6], 1.35, 1.2)
        if sd == 1 and p["prop"] == "mug":
            c = w + np.array([0, 1.2, 2.6])
            m.group()
            m.cyl(MUG, c, 2.9, 5.2, 3.1, rd=0.5, k=0.01).cyl(MUG, c + [0, 1.6, 0], 2.3, 5, 2.4, cut=True)
            m.cyl(DK, c + [0, 1.3, 0], 2.3, 0.8)
            m.tor(MUG, c + [3.3, 0, 0], 1.5, 0.6, pitch=90)
    if p["prop"] == "heart":
        z = 3.1 + 0.8 * p["k"]
        c = np.array([0, sh + 1.5, 11.5])
        for s in (-1, 1):
            m.cap(RED, c + [s * z * 0.55, z * 0.45, 0], c + [0, -z * 0.95, 0], z * 0.62, 0.5)
    # head
    hd = p["head"]
    ht = p["ht"]
    m.push(
        (hd[0], sh + 1.8 + hd[1], hd[2]), yaw=ht[0], pitch=ht[1] + (6 if yaw == 180 else -11), roll=ht[2] - p["sway"]
    )
    c = np.array([0, 10, 0.4])
    m.group()
    m.ell(S, c, (10.4, 9.9, 9.6), k=0.01).ell(S, c + [0, -3.4, 1], (9.2, 6.4, 8.4), k=2)
    for s in (-1, 1):
        m.ell(S, c + [s * 10.2, -1.6, -0.4], (1.9, 2.6, 1.6))
    m.ell(S, c + [0, -2.3, 10], (1.1, 0.9, 0.9))
    lx = 1 if p.get("look") else 0
    for s in (-1, 1):
        ex = s * 4.5
        z = 9.25
        if p["eye"] == "open":
            m.ell(EY, c + [ex + lx, -1, z], (1.55, 2.6, 1.3))
            m.ell(WH, c + [ex + lx - 0.55, 0.3, z + 1.15], (0.75, 0.85, 0.5))
        elif p["eye"] == "shut":
            m.cap(EY, c + [ex - 1.6, -1.5, z + 0.3], c + [ex + 1.6, -1.5, z + 0.3], 0.62)
        else:
            m.cap(EY, c + [ex - 1.7, -1.4, z + 0.2], c + [ex, 0.3, z + 0.6], 0.62).cap(
                EY, c + [ex, 0.3, z + 0.6], c + [ex + 1.7, -1.4, z + 0.2], 0.62
            )
        m.ell(CH, c + [s * 6.7, -4, 7.35], (1.7, 1.1, 1.2))
        m.cap(H, c + [ex - 1.5 + s * 0.3, 3.4, z - 0.1], c + [ex + 1.5 + s * 0.3, 3.4, z - 0.1], 0.55)
    mo = p["mouth"]
    if mo == "smile":
        m.cap(MO, c + [-1.55, -5.2, 9.1], c + [1.55, -5.2, 9.1], 0.5).cap(
            MO, c + [-2.6, -3.95, 8.9], c + [-2.4, -4.05, 8.9], 0.58
        ).cap(MO, c + [2.4, -4.05, 8.9], c + [2.6, -3.95, 8.9], 0.58)
    elif mo == "flat":
        m.cap(MO, c + [-0.8, -5, 9.1], c + [1.2, -4.8, 9.1], 0.5)
    elif mo == "open":
        m.ell(MO, c + [0, -5.2, 8.9], (1.9, 1.4, 1))
    elif mo == "big":
        m.ell(MO, c + [0, -5.1, 8.8], (2.9, 2.1, 1.1))
        m.box(WH, c + [0, -4, 9.7], (3.4, 1, 0.8), 0.3)
    if hair:
        HAIR[hair](m, c)
    if acc:
        ACC[acc](m, c)
    return m


def cap0(m, c, f=4.2, g=True):
    """Hair over the skull, cut away at the face."""
    m.group()
    m.ell(H, c + [0, 1.3, -0.9], (11.5, 10.9, 10.9), k=0.01)
    m.box(H, c + [0, -5.5, 9.5], (19.6, f * 2 + 14, 15), 4, cut=True)
    m.box(H, c + [0, -13, 0], (30, 12, 30), 1, cut=True)


def short(m, c):
    cap0(m, c, 3.3)
    for x, y, z, r in ((-6, 7.9, 6.6, 3.2), (-1.5, 9, 7.4, 3.2), (3.4, 8.9, 7, 3.2), (7.2, 7, 5.4, 2.6)):
        m.ell(H, c + [x, y, z], (r, r * 0.8, r * 0.75), k=1.6)
    m.cap(H, c + [2, 11.5, 0], c + [5.5, 13.6, -2], 1.8, 0.5, k=1.5)


def bob(m, c):
    cap0(m, c, 2.2)
    for s in (-1, 1):
        m.cap(H, c + [s * 9.8, 3, 1.5], c + [s * 9.6, -7.5, 3], 3.1, 2.9, k=2)
    m.ell(H, c + [0, -2, -6.5], (10.8, 9.5, 6), k=2)
    m.cap(H, c + [-8, 6.6, 6.4], c + [8, 6.6, 6.4], 2.5, k=1.2)


def longh(m, c):
    cap0(m, c, 3)
    m.ell(H, c + [0, -5, -7], (10.5, 15, 4.8), k=2)
    for s in (-1, 1):
        m.cap(H, c + [s * 9.9, 2, 0], c + [s * 9, -14, 2.6], 2.9, 2.2, k=2)
    m.cap(H, c + [-1, 8.2, 8.2], c + [8.6, 2.8, 6], 2.6, 2, k=1.2).cap(
        H, c + [-1, 8.2, 8.2], c + [-8.6, 3.4, 6], 2.4, 2, k=1.2
    )


def bun(m, c):
    cap0(m, c, 3)
    m.cap(H, c + [0, 9, 8], c + [-8.6, 3.8, 6], 2.5, 1.8, k=1.2).cap(
        H, c + [0, 9, 8], c + [8.6, 3.8, 6], 2.5, 1.8, k=1.2
    )
    m.ell(H, c + [0, 14.2, -2.5], (5.6, 5.1, 5.6))
    m.tor(T2, c + [0, 11, -2], 3.4, 0.9)


def curly(m, c):
    cap0(m, c, 2.6)
    r = np.random.default_rng(4)
    for i in range(34):
        a = i * 2.399
        y = 1 - (i + 0.5) / 34 * 1.25
        q = math.sqrt(max(0, 1 - y * y))
        d = np.array([q * math.cos(a), y, q * math.sin(a)])
        if d[2] > 0.35 and d[1] < 0.42:
            continue
        m.ell(H, c + d * [10.9, 10.4, 10.4] + [0, 1.8, -0.6], (3.7, 3.7, 3.7), k=0.5)


def pony(m, c):
    cap0(m, c, 3)
    m.cap(H, c + [3, 8.6, 8.2], c + [-8.8, 4, 5.6], 2.7, 1.9, k=1.2).cap(
        H, c + [3, 8.6, 8.2], c + [8.8, 3.6, 5.6], 2, 1.6, k=1.2
    )
    m.cap(H, c + [0, 6, -10], c + [0, 3, -15], 3.2, 4.2).cap(H, c + [0, 3, -15], c + [1, -9, -14], 4, 1.4, k=2)
    m.tor(T2, c + [0, 6, -10.8], 2.8, 1, pitch=70)


def buzz(m, c):
    m.group()
    m.ell(H, c + [0, 0.7, -0.6], (10.9, 10.25, 10.2), k=0.01)
    m.box(H, c + [0, -5, 9.5], (18.6, 17, 14), 4, cut=True)
    m.box(H, c + [0, -13, 0], (30, 15, 30), 1, cut=True)
    m.group()
    m.ell(H, c + [0, -5.4, 2.2], (9.5, 6, 7.9), k=0.01)
    m.box(H, c + [0, 1.6, 0], (30, 11, 30), 2, cut=True)
    m.ell(H, c + [0, -4.6, 9.5], (3.2, 2.2, 4), cut=True)


def quiff(m, c):
    cap0(m, c, 2.9)
    for x, y, z, r in ((-5, 9.5, 6, 3.8), (0, 11, 7, 4.3), (5, 10.3, 6, 3.8)):
        m.ell(H, c + [x, y, z], (r, r * 0.9, r), k=2)


def scarf(m, c):
    m.group()
    m.ell(AC, c + [0, 0.8, -0.7], (11.9, 11.4, 11.2), k=0.01)
    m.ell(AC, c + [0, -9, -1], (8.6, 5.2, 7.2), k=3)
    m.ell(AC, c + [0, -0.6, 9.5], (8.1, 8.6, 8), cut=True)
    m.cap(AC, c + [3, -10, 6], c + [6, -14, 7], 2.6, 1.4, k=2)


HAIR = dict(short=short, bob=bob, long=longh, bun=bun, curly=curly, pony=pony, beard=buzz, quiff=quiff, scarf=scarf)


def glasses(m, c):
    for s in (-1, 1):
        m.tor(AC2, c + [s * 4.3, -0.7, 10.9], 3.1, 0.55, pitch=90)
        m.cap(AC2, c + [s * 7.2, 0, 10.3], c + [s * 10.6, 0.2, 1], 0.5)
    m.cap(AC2, c + [-1.2, -0.3, 11.2], c + [1.2, -0.3, 11.2], 0.5)


def phones(m, c):
    for s in (-1, 1):
        m.cyl(AC, c + [s * 12, -1, 0], 4.6, 3.6, rd=1.3, roll=90)
        m.cyl(AC2, c + [s * 13.9, -1, 0], 3, 0.9, rd=0.4, roll=90)
    m.tor(AC2, c + [0, -0.5, 0], 12.9, 1.2, pitch=90)
    m.cap(AC2, c + [-11.5, -3, 3], c + [-4, -7, 10.2], 0.6)
    m.ell(AC2, c + [-4, -7, 10.2], (1.2, 1, 1))


def beanie(m, c):
    m.group()
    m.ell(AC, c + [0, 3.6, -0.6], (12.2, 11.6, 11.8), k=0.01)
    m.box(AC, c + [0, -7.4, 0], (40, 24, 40), 1, cut=True)
    m.cyl(AC, c + [0, 4.9, -0.4], 12.6, 4.4, 12.2, rd=1.9)
    m.ell(AC2, c + [0, 15.6, -0.6], (3, 2.8, 3))


def cap_(m, c):
    m.group()
    m.ell(AC, c + [0, 3.4, -0.6], (12.1, 10.6, 11.6), k=0.01)
    m.box(AC, c + [0, -7.4, 0], (40, 24, 40), 1, cut=True)
    m.cyl(AC, c + [0, 4.9, 9], 8.2, 1.6, 8, rd=0.7, pitch=8)
    m.ell(AC2, c + [0, 13.9, -0.6], (1.5, 1, 1.5))
    m.box(AC2, c + [0, 8.3, 10], (5, 3.6, 1.6), 0.6, pitch=-20)


ACC = dict(glasses=glasses, headphones=phones, beanie=beanie, cap=cap_)
ANIM = dict(idle=6, blink=1, walk=8, sit=4, type=4, wave=6, laugh=6, sip=10, thumb=4, hand=2, heart=6, think=4, sleep=6)
# The same while seated.
ACTS = ["wave", "laugh", "sip", "thumb", "hand", "heart", "think"]
ANIM.update({"seated_" + a: ANIM[a] for a in ACTS})
TURN = ["idle", "blink", "walk", "sit", "type"]
YAW = dict(d=0, s=64, u=180)
FR = [(a, d, i) for a, n in ANIM.items() for d in ("dsu" if a in TURN else "d") for i in range(n)]


def frame(a, d, i, **k):
    return build(pose(a, i / ANIM[a]), YAW[d], **k)


HEADY = 27


def pixel(r, base=None):
    m = r[..., 0].copy()
    b = bands(r)
    c = np.where(m >= 0, m * 8 + b, 0).astype(int)
    c = np.where((m == S) & (r[..., 3] > HEADY), np.maximum(c, S * 8 + 2), c)
    for x in (EY, MO):
        c = np.where(m == x, x * 8 + 2, c)
    c = np.where(m == WH, WH * 8 + 4, c)
    for dy, dx in ((-1, 0), (1, 0), (0, 1), (0, -1)):
        q = shift(m, dy, dx, -1)
        c = np.where((m < 0) & (c == 0) & (q >= 0), q * 8 + 7, c)
    return c.astype(np.uint8)


def shoot(mod, k=1, ss=3):
    return down(mod.render(W * k, HT * k, OX * k, OY * k, ss, AA, BB), ss)


def layer(fr, w, v):
    r = shoot(frame(*fr, outfit="tee", **{w: v}))[0]
    r0 = shoot(frame(*fr, outfit="tee"))[0]
    c = pixel(r)
    keep = (r[..., 0] >= 0) & ((r[..., 5] - r0[..., 5] > 0.35) | (r0[..., 0] < 0) | ((r[..., 0] != r0[..., 0])))
    if w == "hair":
        keep &= np.isin(r[..., 0], [H, T2, AC])
    else:
        keep &= np.isin(r[..., 0], [AC, AC2])
    o = np.where(keep, c, 0)
    edge = np.zeros_like(keep)
    for dy, dx in ((-1, 0), (1, 0), (0, 1), (0, -1)):
        q = shift(np.where(keep, r[..., 0], -1), dy, dx, -1)
        o = np.where((r[..., 0] < 0) & (q >= 0) & (o == 0), q * 8 + 7, o)
    return o.astype(np.uint8)


OUTFITS = ["tee", "hoodie", "sweater", "blazer", "dress"]
COLUMNS = 12
