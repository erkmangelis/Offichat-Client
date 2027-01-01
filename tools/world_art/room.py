"""Floors, walls, windows and flat things, drawn pixel by pixel. 32 pixels are one tile."""

import numpy as np

SIDE, BELOW = 32, 8
PATCH = 256


def colour(text):
    return np.array([int(text[i : i + 2], 16) for i in (0, 2, 4)], float)


def noise(a, b, c=0):
    v = np.sin(np.floor(a) * 12.9898 + np.floor(b) * 78.233 + c * 37.7) * 43758.5453
    return v - np.floor(v)


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    return x, y


def done(rgb, alpha=None):
    a = np.full(rgb.shape[:2], 255.0) if alpha is None else alpha
    return np.dstack([rgb, a]).clip(0, 255).astype(np.uint8)


def planks(base, x, y):
    """Three boards to a tile, each with its own tone, grain and joints. Repeats after PATCH pixels."""
    row = np.floor(y / (PATCH / 24))
    v = y % (PATCH / 24)
    u = (x + np.floor(noise(row, 7) * 64)) % PATCH
    board, along = np.floor(u / 64), u % 64
    grain = np.sin(u * np.pi / 16 + noise(row, board) * 40 + 2.2 * np.sin(v * 1.1 + noise(board, row) * 9)) * np.sin(
        v * 1.9
    )
    tone = 1 + (noise(row, board, 3) - 0.5) * 0.13 + 0.035 * np.sign(grain) * (np.abs(grain) > 0.55)
    out = colour(base) * tone[..., None]
    out[v < 1] *= 0.80
    out[(v >= 1) & (v < 2)] *= 1.055
    out[along < 1] *= 0.80
    return out


def carpet(base, x, y):
    """Squares of short pile, laid in turns, so that large rooms don't look flat."""
    turned = (np.floor(x / 32) + np.floor(y / 32)) % 2
    line = np.where(turned == 0, x % 4 < 2, y % 4 < 2)
    fleck = noise(x / 2, y, 5)
    out = colour(base) * (1 + 0.028 * (line * 2.0 - 1) + 0.05 * (fleck > 0.93) - 0.05 * (fleck < 0.06))[..., None]
    out[(x % 32 < 1) | (y % 32 < 1)] *= 0.94
    return out


def kitchen(x, y):
    a, b = np.floor(x / 16), np.floor(y / 16)
    out = np.where(((a + b) % 2 == 0)[..., None], colour("e9e1d2"), colour("b9c9c6"))
    out = out * (1 + 0.03 * (noise(a, b) - 0.5) * 2)[..., None]
    joint = (x % 16 < 1) | (y % 16 < 1)
    shine = ~joint & ((x % 16 < 2) | (y % 16 < 2))
    out[joint] *= 0.88
    out[shine] *= 1.05
    return out


def pavement(x, y):
    row = np.floor(y / 32)
    u = (x + (row % 2) * 32) % PATCH
    stone = np.floor(u / 64)
    out = colour("8d93a3") * (1 + 0.10 * (noise(row, stone, 2) - 0.5))[..., None]
    fleck = noise(x / 2, y / 2, 9)
    out *= (1 + 0.06 * (fleck > 0.94) - 0.07 * (fleck < 0.07))[..., None]
    joint = (y % 32 < 2) | (u % 64 < 2)
    shine = ~joint & ((y % 32 < 3) | (u % 64 < 3))
    out[joint] *= 0.78
    out[shine] *= 1.07
    return out


def floor(paint_it):
    """A patch of 8 by 8 tiles that can lie next to itself."""
    return lambda: done(paint_it(*grid(PATCH, PATCH)))


def panelling(out, x, y, top, bottom):
    """The lower part of a wall: light boards with a rail on top and a skirting."""
    area = (y >= top) & (y < bottom)
    boards = np.broadcast_to(colour("e8e0d0"), out.shape).copy()
    boards[x % 32 < 1] *= 0.82
    boards[(x % 32 >= 1) & (x % 32 < 2)] *= 1.03
    boards[y < top + 3] = colour("f6f0e4")
    boards[(y >= top + 3) & (y < top + 4)] = colour("bdb29e")
    boards[y >= bottom - 6] = colour("cfc4b0")
    boards[(y >= bottom - 7) & (y < bottom - 6)] = colour("a89c88")
    boards[y >= bottom - 1] = colour("6b5a55")
    out[area] = boards[area]


def paint(x, shape):
    return np.broadcast_to(colour("7fa39a"), shape).copy() * (1 - 0.05 * (np.floor(x / 8) % 2 == 0))[..., None]


def tall_wall():
    """One tile of the wall at the back, three tiles high."""
    x, y = grid(32, 96)
    out = paint(x, (96, 32, 3))
    out[y < 3] = colour("4d5f66")
    out[(y >= 3) & (y < 7)] = colour("dfe6dc")
    out[(y >= 7) & (y < 9)] *= 0.82
    panelling(out, x, y, 70, 96)
    return done(out)


def low_wall():
    """One tile of the front of a wall between rooms."""
    x, y = grid(32, 32)
    out = paint(x, (32, 32, 3))
    out[y < 5] = colour("4d5f66")
    out[(y >= 5) & (y < 7)] = colour("dfe6dc")
    out[y == 7] *= 0.82
    panelling(out, x, y, 14, 32)
    return done(out)


def window():
    """A window of 64 by 46 with its frame. The glass is left out, as the game draws the sky behind it."""
    w, h, left, top = 64, 46, 8, 6
    x, y = grid(w + 16, h + 16)
    x, y = x - left, y - top
    out, alpha = np.zeros((*x.shape, 3)), np.zeros(x.shape)
    frame = (x >= -4) & (x < w + 4) & (y >= -4) & (y < h + 4)
    out[frame], alpha[frame] = colour("f4efe4"), 255
    out[frame & ((x < -3) | (x >= w + 3) | (y < -3) | (y >= h + 3))] = colour("5a4a4c")
    out[frame & ((y == -1) | (x == -1))] = colour("c9bfae")
    sill = (x >= -7) & (x < w + 7) & (y >= h + 1) & (y < h + 6)
    out[sill], alpha[sill] = colour("fffaf0"), 255
    out[sill & (y >= h + 4)] = colour("c9bca6")
    shade = (x >= -7) & (x < w + 7) & (y >= h + 6) & (y < h + 8)
    out[shade], alpha[shade] = colour("261a3a"), 60
    glass = (x >= 0) & (x < w) & (y >= 0) & (y < h)
    bar = (np.abs(x - w / 2 + 0.5) < 1.5) | (np.abs(y - 16) < 1)
    alpha[glass & ~bar] = 0
    return done(out, alpha)


def padded(picture):
    """With the same empty border as the furniture."""
    return np.pad(picture, ((0, BELOW), (SIDE, SIDE), (0, 0)))


def inside(x, y, w, h, margin, corner):
    """Whether a point is in a rectangle with round corners."""
    r = max(corner - margin, 1)
    dx = np.maximum(np.abs(x - w / 2 + 0.5) - w / 2 + margin + r, 0)
    dy = np.maximum(np.abs(y - h / 2 + 0.5) - h / 2 + margin + r, 0)
    return (
        (dx**2 + dy**2 <= r * r)
        & (np.abs(x - w / 2 + 0.5) < w / 2 - margin)
        & (np.abs(y - h / 2 + 0.5) < h / 2 - margin)
    )


def rug():
    w, h = 192, 160
    x, y = grid(w, h)
    out, alpha = np.zeros((h, w, 3)), np.zeros((h, w))
    shadow = inside(x, y - 2, w, h, 1, 14)
    out[shadow], alpha[shadow] = colour("261a3a"), 70
    whole = inside(x, y, w, h, 2, 14)
    alpha[whole] = 255
    diamonds = np.abs((x - w / 2) % 24 - 12) + np.abs((y - h / 2 + 12) % 24 - 12)
    for margin, tone in ((2, "8f3f4f"), (5, "f0dcb8"), (8, "b5525a"), (14, "e0a070"), (16, "b5525a")):
        out[inside(x, y, w, h, margin, 14)] = colour(tone)
    middle = inside(x, y, w, h, 18, 14)
    out[middle & (diamonds < 6)] = colour("f0c27a")
    out[middle & (diamonds < 3)] = colour("8f3f4f")
    out[whole] *= (1 + 0.025 * ((x + y) % 2 * 2 - 1))[whole][:, None]
    return padded(done(out, alpha))


def doormat():
    w, h = 64, 32
    x, y = grid(w, h)
    out, alpha = np.zeros((h, w, 3)), np.zeros((h, w))
    shadow, whole = inside(x, y - 1, w, h, 2, 4), inside(x, y, w, h, 3, 4)
    out[shadow], alpha[shadow] = colour("261a3a"), 70
    alpha[whole] = 255
    for margin, tone in ((3, "5b4036"), (5, "a5714a"), (7, "8a5b40")):
        out[inside(x, y, w, h, margin, 4)] = colour(tone)
    out[whole] *= (1 + 0.07 * ((x + np.floor(y / 2)) % 2 * 2 - 1))[whole][:, None]
    return padded(done(out, alpha))


PICTURES = {
    "room/floor_wood": floor(lambda x, y: planks("cf9d6b", x, y)),
    "room/floor_carpet": floor(lambda x, y: carpet("7f93ad", x, y)),
    "room/floor_kitchen": floor(kitchen),
    "room/floor_lounge": floor(lambda x, y: carpet("a98a8f", x, y)),
    "room/floor_street": floor(pavement),
    "room/wall_tall": tall_wall,
    "room/wall_low": low_wall,
    "room/window": window,
    "furniture/rug": rug,
    "furniture/doormat": doormat,
}
