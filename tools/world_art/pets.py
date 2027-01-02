"""The pets that live in offices, with their basket and bowl. Solid shapes like the furniture, one sheet of pictures for
each kind and coat. The coats are numbered as on the server, see Pets.cs there."""

import math

import furniture
from furniture import F, hxc, mat

PARTS = ("coat", "belly", "mark", "tip", "iris")
for part in PARTS:
    mat(part, "ffffff")
    furniture.ID[part] = len(furniture.N) - 1

DARK_EYES, BRIGHT_EYES = "2a2233", "ffd166"
## The colours of PARTS for each coat.
COATS = dict(
    cat=(
        ("f0a860", "fff1e0", "d9824a", "fff1e0", DARK_EYES),
        ("7b8296", "eef0f4", "5f6579", "7b8296", DARK_EYES),
        ("3f3d50", "f4efe6", "2f2d3e", "f4efe6", BRIGHT_EYES),
    ),
    dog=(
        ("c98a54", "fff1e0", "8a5638", "fff1e0", DARK_EYES),
        ("f3ead9", "ffffff", "b98a62", "f3ead9", DARK_EYES),
        ("4a4452", "e9c9a0", "332f3c", "4a4452", BRIGHT_EYES),
    ),
    fox=(
        ("e8823f", "fff4e6", "4a3540", "fff4e6", DARK_EYES),
        ("dfe6ee", "ffffff", "8b97ab", "ffffff", DARK_EYES),
        ("8d94a6", "e9ecf2", "4a4e63", "e9ecf2", DARK_EYES),
    ),
)
## How long the legs and the body are, and the size and height of the head.
BUILD = dict(
    cat=dict(leg=6, length=8, head=(7.6, 6.3, 6), head_at=16),
    dog=dict(leg=7.5, length=9, head=(7, 6.4, 6), head_at=19),
    fox=dict(leg=6.5, length=8.5, head=(7.4, 6, 5.8), head_at=17),
)

TURN = 60


def head(f, kind, center, eyes, tilt=0, up=30, turn=0):
    """It looks up a little, because we look down on it. From the side it turns to us, or we wouldn't see its face."""
    size = BUILD[kind]["head"]
    f.push(center, yaw=turn, pitch=-up, roll=tilt)
    f.ell("coat", (0, 0, 0), size)
    if kind == "cat":
        for s in (-1, 1):
            f.cap("coat", (s * 4.2, 3.6, -0.3), (s * 5.8, 9.4, -0.6), 2.7, 0.7)
            f.cap("nose", (s * 4.4, 5, 1.5), (s * 5.3, 8, 1), 1.1, 0.4)
        f.ell("belly", (0, -2.3, 4.8), (3.2, 2.1, 2)).ell("nose", (0, -0.9, 6.8), (1, 0.8, 0.5))
        for i in (-2, 0, 2):
            f.cap("mark", (i, 4.4, 2.2), (i * 0.9, 5.1, -0.6), 0.5)
    if kind == "dog":
        for s in (-1, 1):
            f.cap("mark", (s * 5.8, 3.6, -0.5), (s * 8, -3, 0.6), 2, 2.3)
        f.ell("belly", (0, -2, 5.4), (3.2, 2.5, 3)).ell("eye", (0, -0.6, 8.3), (1.5, 1.1, 0.7))
    if kind == "fox":
        for s in (-1, 1):
            f.cap("coat", (s * 4.2, 3.4, -0.3), (s * 6, 10.8, -0.8), 2.9, 0.7)
            f.cap("mark", (s * 5.5, 8.6, -0.5), (s * 6, 11.2, -0.8), 1.3, 0.5)
            f.ell("belly", (s * 4, -2.3, 3.4), (2.9, 2.3, 2.5))
        f.cap("coat", (0, -1, 3.6), (0, -1.8, 7.4), 2.4, 1.1).ell("eye", (0, -1.5, 8.5), (1, 0.8, 0.6))
    for s in (-1, 1):
        x, z = s * 3.3, size[2] * 0.9
        if eyes == "open":
            f.ell("iris", (x, 0.9, z), (1.35, 1.8, 0.8)).ell("white", (x + 0.4, 1.7, z + 0.7), (0.6, 0.7, 0.4))
        else:
            side, middle = (0.6, 1.4) if eyes == "happy" else (0.9, 0.3)
            f.cap("iris", (x - 1.1, side, z + 0.1), (x, middle, z + 0.3), 0.45)
            f.cap("iris", (x, middle, z + 0.3), (x + 1.1, side, z + 0.1), 0.45)
    f.pop()


def tail(f, kind, root, wag):
    x, y, z = root
    if kind == "cat":
        bend, end = (x + wag * 2, y + 3, z - 4), (x + wag * 4, y + 9, z - 4.5)
        f.cap("coat", root, bend, 1.5).cap("coat", bend, end, 1.5, 1.3)
        f.cap("tip", end, (end[0] + wag, end[1] + 2, end[2] + 0.5), 1.3, 1)
    if kind == "dog":
        end = (x + wag * 4, y + 6, z - 3)
        f.cap("coat", root, end, 1.6, 1.2).cap("tip", end, (x + wag * 5, y + 7.5, z - 3), 1.2, 0.8)
    if kind == "fox":
        bend, end = (x + wag * 2, y + 1, z - 5), (x + wag * 3, y + 4, z - 8.5)
        f.cap("coat", root, bend, 1.6, 3).cap("coat", bend, end, 3.2, 2.6)
        f.cap("tip", end, (x + wag * 3.4, y + 6, z - 10.5), 2.3, 0.7)


def standing(f, kind, t, yaw, walks):
    build = BUILD[kind]
    wave = math.sin(2 * math.pi * t)
    bounce = 0.5 * abs(wave) if walks else 0.25 * wave
    length = build["length"]
    y = build["leg"] + 3.4 + bounce
    feet = "mark" if kind == "fox" else "belly"
    f.ell("coat", (0, y, 0), (4.9, 4.5, length)).ell("belly", (0, y - 1.4, 1), (3.9, 3.7, length * 0.75))
    for i, (side, end) in enumerate(((-1, 1), (1, -1), (1, 1), (-1, -1))):
        # The legs that are across from each other move together.
        turn = 2 * math.pi * (t + (0 if i < 2 else 0.5))
        step, lift = (math.sin(turn), max(0, math.cos(turn))) if walks else (0, 0)
        z = end * length * 0.6
        knee = (side * 3, y / 2, z + step * 1.4)
        f.cap("coat", (side * 2.9, y - 1, z), knee, 1.9, 1.6)
        f.cap("mark" if kind == "fox" else "coat", knee, (side * 3, 1.5 + lift * 1.6, z + step * 3.4 + 0.5), 1.6)
        f.ell(feet, (side * 3, 1.2 + lift * 1.6, z + step * 3.4 + 1), (1.8, 1.3, 2.2))
    if kind == "cat":
        for z in (-4, -1, 2):
            f.cap("mark", (-3, y + 3.5, z), (3, y + 3.5, z), 0.6)
    f.cap("coat", (0, y + 1, length * 0.6), (0, build["head_at"] - 2, length * 0.85), 3.4, 3)
    tail(f, kind, (0, y + 2, -length + 0.6), wave * (0.3 if walks else 0.5))
    eyes = "shut" if t == 0.75 and not walks else "open"
    head(f, kind, (0, build["head_at"] + bounce, length + 1.5), eyes, up={0: 30, 90: 20}.get(yaw, 0), turn=-TURN if yaw == 90 else 0)


def sitting(f, kind, t, is_happy):
    wave = math.sin(2 * math.pi * t)
    legs, feet = ("mark", "mark") if kind == "fox" else ("coat", "belly")
    f.ell("coat", (0, 6, -2), (6, 6, 6.2)).cap("coat", (0, 8, 0), (0, 13, 2.5), 4.6, 3.6)
    f.ell("belly", (0, 9.5, 3.6), (3, 4, 2.6))
    for s in (-1, 1):
        f.cap(legs, (s * 2.4, 9, 4), (s * 2.5, 1.5, 5.4), 1.8, 1.6).ell(feet, (s * 2.5, 1.2, 6.2), (1.8, 1.3, 2.1))
        f.ell("coat", (s * 5.2, 2.6, 1), (2.6, 2.6, 4))
    if kind == "cat":
        f.cap("coat", (4, 2, -5), (9, 2 + wave, -2), 1.5)
        f.cap("tip", (9, 2 + wave, -2), (9.5, 3 + 1.5 * wave, 2), 1.4, 1)
    elif kind == "dog":
        f.cap("coat", (3, 3, -6), (8 + wave, 6 + wave * 2, -7), 1.6, 1)
    else:
        f.cap("coat", (4, 2.5, -5), (10, 3 + wave, -3), 2, 3.1)
        f.cap("tip", (10, 3 + wave, -3), (11.5, 4 + 1.5 * wave, 1.5), 2.6, 0.9)
    y = BUILD[kind]["head_at"] + 0.5 - (kind == "dog")
    if is_happy:
        head(f, kind, (0, y, 3.5), "happy", 6 * wave)
    else:
        head(f, kind, (0, y + 0.3 * wave, 3.5), "shut" if t == 0.75 else "open")


def asleep(f, kind, t):
    breath = 0.35 * math.sin(2 * math.pi * t)
    f.ell("coat", (0, 4.5 + breath / 2, -1), (9.5, 5 + breath, 7.5)).ell("belly", (-1, 3, 4), (5, 2.6, 3))
    if kind == "cat":
        for x in (-3, 0, 3):
            f.cap("mark", (x, 9 + breath, -3.5), (x, 9.3 + breath, 0), 0.6)
    # The tail lies around it.
    thick = 2.9 if kind == "fox" else 1.5
    around = [(9 * math.cos(v), 2.4, -1 + 8.6 * math.sin(v)) for v in (-0.3, 0.4, 1.1, 1.8)]
    for i in range(3):
        f.cap("coat" if i < 2 else "tip", around[i], around[i + 1], thick, thick * (1 if i < 2 else 0.6))
    head(f, kind, (-5.5, 6.2, 4.8), "shut", 8)


def pet(kind, pose, t, yaw):
    f = F()
    f.push((0, 0, 0), yaw=yaw)
    if pose in ("idle", "walk"):
        standing(f, kind, t, yaw, pose == "walk")
    elif pose == "sleep":
        asleep(f, kind, t)
    else:
        sitting(f, kind, t, pose == "happy")
    f.pop()
    return f


def basket():
    f = F()
    f.cyl("navy", (16, 2, -14), 12.5, 3, 13, rd=1).tor("navyd", (16, 4, -14), 12, 2.9)
    f.cyl("pink", (16, 4, -14), 9.5, 2.6, rd=1)
    return f


def bowl():
    f = F()
    f.cyl("red", (16, 1.9, -10), 4.6, 3.6, 3.8, rd=0.5).cyl("soil", (16, 3.7, -10), 3.1, 0.6)
    return f


## The size of a picture, and the point between the feet in it. PetSprite in the game has the same numbers, and the same
## order of pictures.
W, H, OX, OY = 56, 52, 28, 42
COLUMNS = 14
## How many pictures, and from how many sides: front, right and back.
POSES = dict(idle=(4, 3), walk=(6, 3), sit=(4, 1), happy=(4, 1), sleep=(4, 1))
FRAMES = [
    (pose, i / count, yaw) for pose, (count, sides) in POSES.items() for yaw in (0, 90, 180)[:sides] for i in range(count)
]
THINGS = dict(basket=basket, bowl=bowl)


def draw(job):
    """One frame of one animal."""
    kind, coat, frame = job
    for name, color in zip(PARTS, COATS[kind][coat]):
        furniture.M[name] = (hxc(color), None, 0)
    return furniture.bake(pet(kind, *frame), W, H, OX, OY)


def draw_thing(name):
    """From the bottom left corner of its tile, with 4 pixels around it."""
    return furniture.bake(THINGS[name](), 40, 40, 4, 34)
