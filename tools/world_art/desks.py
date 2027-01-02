"""The desks that people decorate: table tops with what stands on them, things, and chairs in other colours. Their
names are those that the server has for them, see Desks.cs there."""

import math

from furniture import F, chair, leaves, monitor, old, rbox

## The colour of a top, of its legs and of its drawers.
TOPS = dict(oak="oakl", walnut="walnut", white="white", dark="charcoal")
LEG = dict(oak="white", walnut="dark", white="grey", dark="black")


def table(top, setup):
    f = F()
    t, l = TOPS[top], LEG[top]
    rbox(f, t, 1, 63, 19.5, 22.5, -29, -3, 1)
    for x in (4, 60):
        rbox(f, l, x - 1.6, x + 1.6, 0, 20, -27, -24)
        rbox(f, l, x - 1.6, x + 1.6, 0, 20, -8, -5)
    d = "white" if top != "dark" else "charcoal"
    rbox(f, d, 41, 58, 4, 19.5, -26, -5, 0.8)
    for y in (6, 10.6, 15.2):
        rbox(f, "cream" if top != "dark" else "grey", 42, 57, y, y + 3.6, -5.4, -4.5, 0.3)
        rbox(f, "grey" if top != "dark" else "dark", 47.5, 51.5, y + 1.5, y + 2.3, -4.7, -3.9, 0.2)
    if setup == "one":
        monitor(f, 32, -22)
    if setup == "two":
        monitor(f, 24.5, -22, w=17)
        monitor(f, 42, -22, w=17)
    if setup == "laptop":
        rbox(f, "steel", 23, 41, 22.5, 23.6, -18, -7, 0.4)
        rbox(f, "steel", 23, 41, 23, 35.5, -19.5, -18.3, 0.4)
        rbox(f, "screen", 24.2, 39.8, 24.6, 34.4, -18.5, -17.9, 0.1)
        for i in range(3):
            rbox(f, "dark", 25, 39, 23.5, 23.9, -16.5 + 2 * i, -15.2 + 2 * i, 0.1)
    else:
        rbox(f, "white", 22, 41, 22.5, 23.6, -11, -5.5, 0.4)
        for i in range(3):
            rbox(f, "steel", 23, 40, 23.5, 24, -10.3 + 1.7 * i, -9.2 + 1.7 * i, 0.1)
        f.ell("white", (44.5, 23.3, -8), (1.5, 1.1, 2))
    return f


## The height of the top. Each thing stands at x = 32 and z = -16, and MapView puts it where it belongs.
Y = 22.5


def thing(n):
    f = F()
    x, z = 32, -16
    if n == "plant":
        f.cyl("potd", (x, Y + 3, z), 3.6, 6, 4, rd=0.6)
        leaves(f, (x, Y + 5.5, z), 11, 8, ["leaf", "leaf3"], 2, 1.9)
    if n == "cactus":
        f.cyl("terra", (x, Y + 2.6, z), 3.4, 5.2, 4.1, rd=0.5)
        f.cap("leaf2", (x, Y + 6, z), (x, Y + 14, z), 2.7)
        f.cap("leaf2", (x + 2, Y + 9, z), (x + 5, Y + 10, z), 1.3).cap(
            "leaf2", (x + 5, Y + 10, z), (x + 5, Y + 13, z), 1.3
        )
        f.ell("rose", (x, Y + 17, z), (1.7, 1.3, 1.7))
    if n == "flowers":
        f.cyl("glass", (x, Y + 3.6, z), 2.4, 7.2, 3, rd=0.5)
        for i, c in enumerate(("rose", "yellow", "red", "rose", "cream")):
            a = i * 1.26
            p = (x + 4 * math.cos(a), Y + 13 + 1.6 * math.sin(i * 2), z + 2.6 * math.sin(a))
            f.cap("leaf2", (x, Y + 6, z), p, 0.5)
            f.ell(c, p, (2.3, 2, 2.3))
    if n == "lamp":
        f.cyl("dark", (x, Y + 0.7, z), 3.6, 1.4).cap("dark", (x, Y + 1, z), (x - 3.6, Y + 11, z), 0.7).cap(
            "dark", (x - 3.6, Y + 11, z), (x + 1, Y + 17, z + 2), 0.7
        ).cyl("red", (x + 2, Y + 16, z + 4), 3.9, 4.5, 2, rd=0.4, pitch=-10).ell(
            "lamp", (x + 2, Y + 14, z + 4.5), (2.8, 1.5, 2.8)
        )
    if n == "lavaLamp":
        f.cyl("steel", (x, Y + 1.8, z), 2.6, 3.6, 3.4, rd=0.4).cyl("lavag", (x, Y + 9, z), 3.3, 11, 2, rd=0.6).cyl(
            "steel", (x, Y + 15.4, z), 2, 2, 1.5, rd=0.3
        )
        f.ell("lava", (x - 0.4, Y + 6.4, z + 2), (1.9, 2.1, 1.6)).ell(
            "lava", (x + 0.6, Y + 11, z + 1.6), (1.2, 1.5, 1.2)
        )
    if n == "mug":
        f.cyl("rust", (x, Y + 2.6, z), 2.9, 5.2, rd=0.5).cyl("soil", (x, Y + 4.9, z), 2.1, 1.2).tor(
            "rust", (x + 3.4, Y + 2.6, z), 1.5, 0.55, pitch=90
        )
    if n == "bubbleTea":
        f.cyl("milk", (x, Y + 4.5, z), 2.5, 9, 3.2, rd=0.4).cyl("white", (x, Y + 9.3, z), 3.5, 1, rd=0.3).cap(
            "rose", (x, Y + 6, z), (x + 2, Y + 15, z), 0.7
        )
        for i in range(5):
            f.ell("soil", (x - 2 + i, Y + 1.6 + i % 2, z + 2.3), (0.7, 0.7, 0.5))
    if n == "books":
        rbox(f, "rust", x - 5, x + 5, Y, Y + 2.2, z - 4, z + 4, 0.3)
        rbox(f, "teal", x - 4.2, x + 4.6, Y + 2.2, Y + 4.2, z - 3.6, z + 3.8, 0.3)
        rbox(f, "mustard", x - 4.8, x + 3.6, Y + 4.2, Y + 6, z - 3.8, z + 3.2, 0.3)
    if n == "photo":
        rbox(f, "walnut", x - 5, x + 5, Y, Y + 11, z - 1, z + 0.4, 0.4)
        rbox(f, "skyb", x - 3.7, x + 3.7, Y + 1.5, Y + 9.5, z + 0.2, z + 0.8, 0.1)
        f.ell("fur", (x - 1.5, Y + 4.8, z + 0.9), (1.5, 1.7, 0.5)).ell(
            "rust", (x + 1.8, Y + 4.2, z + 0.9), (1.5, 1.7, 0.5)
        )
        rbox(f, "leaf", x - 3.7, x + 3.7, Y + 1.5, Y + 3, z + 0.9, z + 1.3, 0.1)
    if n == "clock":
        f.cyl("teal", (x, Y + 6, z), 5.2, 3, rd=0.8, pitch=90).cyl(
            "paper", (x, Y + 6, z + 1.2), 4, 1.4, rd=0.2, pitch=90
        )
        f.cap("dark", (x, Y + 6, z + 2.2), (x, Y + 8.8, z + 2.2), 0.5).cap(
            "dark", (x, Y + 6, z + 2.2), (x + 2, Y + 5, z + 2.2), 0.5
        )
        for q in (-1, 1):
            f.cap("dark", (x + q * 3, Y, z), (x + q * 2.4, Y + 2, z), 0.8).ell(
                "gold", (x + q * 3, Y + 11, z), (1.7, 1.3, 1.5)
            )
    if n == "duck":
        f.ell("duck", (x, Y + 2.9, z), (4.2, 3, 3.2)).ell("duck", (x + 2, Y + 7.2, z + 0.6), (2.6, 2.5, 2.5)).ell(
            "beak", (x + 4.6, Y + 6.8, z + 1.2), (1.5, 0.8, 1.2)
        ).ell("eye", (x + 2.9, Y + 7.9, z + 2.9), (0.65, 0.75, 0.4)).ell("duck", (x - 4, Y + 4.6, z), (1.4, 1.6, 1.4))
    if n == "cat":
        f.ell("white", (x, Y + 4, z), (3.6, 4.2, 3)).ell("white", (x, Y + 10, z), (3.9, 3.4, 3.1))
        for s in (-1, 1):
            f.ell("rose", (x + s * 2.4, Y + 13, z), (1.1, 1.8, 0.9)).ell(
                "eye", (x + s * 1.5, Y + 10.4, z + 3), (0.55, 0.7, 0.3)
            )
        f.cap("white", (x + 3.2, Y + 5, z + 1), (x + 4.6, Y + 12, z + 1.6), 1.25)
        f.tor("red", (x, Y + 7.2, z), 2.9, 0.6).ell("gold", (x, Y + 6.3, z + 3), (1, 1, 0.8))
    if n == "robot":
        rbox(f, "steel", x - 3.2, x + 3.2, Y + 2, Y + 8, z - 2.4, z + 2.4, 0.8)
        rbox(f, "steel", x - 3.8, x + 3.8, Y + 8.6, Y + 14, z - 2.6, z + 2.6, 1)
        rbox(f, "dark", x - 2.9, x + 2.9, Y + 10, Y + 12.6, z + 2.3, z + 2.9, 0.3)
        for s in (-1, 1):
            f.ell("led", (x + s * 1.5, Y + 11.3, z + 3), (0.7, 0.7, 0.4)).cap(
                "grey", (x + s * 1.7, Y, z), (x + s * 1.7, Y + 2.4, z), 1
            ).cap("grey", (x + s * 4.2, Y + 7, z), (x + s * 4.7, Y + 3.4, z + 0.6), 0.9)
        f.cap("grey", (x, Y + 14, z), (x, Y + 16, z), 0.5).ell("red", (x, Y + 16.7, z), (1, 1, 1))
    if n == "trophy":
        rbox(f, "walnut", x - 3.2, x + 3.2, Y, Y + 2.6, z - 2.8, z + 2.8, 0.4)
        f.cap("gold", (x, Y + 2.6, z), (x, Y + 6, z), 0.9).cyl("gold", (x, Y + 10, z), 1.6, 7.4, 3.1, rd=0.5).cyl(
            "soil", (x, Y + 13.4, z), 2.1, 1.2
        )
        for s in (-1, 1):
            f.tor("gold", (x + s * 3.4, Y + 10.6, z), 1.9, 0.6, pitch=90)
    if n == "headphones":
        f.cyl("walnut", (x, Y + 0.8, z), 3.6, 1.6).cap("walnut", (x, Y + 1, z), (x, Y + 12, z), 0.8)
        for i in range(8):
            a, b = math.pi * i / 8, math.pi * (i + 1) / 8
            f.cap(
                "charcoal",
                (x + 4.4 * math.cos(a), Y + 9 + 4.4 * math.sin(a), z),
                (x + 4.4 * math.cos(b), Y + 9 + 4.4 * math.sin(b), z),
                0.8,
            )
        for s in (-1, 1):
            f.ell("teal", (x + s * 4.3, Y + 7.4, z), (1.6, 2.7, 2.3))
    if n == "gamepad":
        f.cap("white", (x - 3, Y + 1.8, z), (x + 3, Y + 1.8, z), 2.1).cap(
            "white", (x - 3.6, Y + 1.6, z), (x - 5, Y + 1.2, z + 3.6), 1.6
        ).cap("white", (x + 3.6, Y + 1.6, z), (x + 5, Y + 1.2, z + 3.6), 1.6).ell(
            "dark", (x - 3.1, Y + 3.9, z), (1, 0.6, 1)
        )
        f.ell("red", (x + 3.9, Y + 3.9, z), (0.7, 0.5, 0.7)).ell("blue", (x + 2.3, Y + 3.9, z + 0.5), (0.7, 0.5, 0.7))
    if n == "globe":
        f.cyl("walnut", (x, Y + 0.8, z), 3.4, 1.6).cap("gold", (x, Y + 1.4, z), (x, Y + 4, z), 0.7).ell(
            "blue", (x, Y + 8.6, z), (4.7, 4.7, 4.7)
        ).ell("leaf", (x - 1.6, Y + 10, z + 3), (2, 2, 1.6)).ell("leaf", (x + 2.4, Y + 7, z + 3.2), (1.5, 1.9, 1.4))
    if n == "snowGlobe":
        f.cyl("rust", (x, Y + 1.5, z), 4, 3, 3.5, rd=0.4).ell("glass", (x, Y + 6.8, z), (4.5, 4.5, 4.5)).cyl(
            "leaf2", (x, Y + 6.6, z + 3.5), 1.9, 4.5, 0.2, rd=0.1
        )
        for i, (a, b) in enumerate(((-2.8, 8), (2.5, 9), (2.9, 5.5), (-1, 9.8))):
            f.ell("paper", (x + a, Y + b, z + 3.6), (0.55, 0.55, 0.3))
    return f


CHAIRS = dict(navy="navy", rust="rust", teal="teal", mustard="mustard", pink="pink", charcoal="charc")
SCREENS = ("one", "two", "laptop")
THINGS = (
    "plant",
    "cactus",
    "flowers",
    "lamp",
    "lavaLamp",
    "mug",
    "bubbleTea",
    "books",
    "photo",
    "clock",
    "duck",
    "cat",
    "robot",
    "trophy",
    "headphones",
    "gamepad",
    "globe",
    "snowGlobe",
)
PICTURES = {f"top_{top}_{screen}": (64, table(top, screen)) for top in TOPS for screen in SCREENS}
PICTURES |= {f"thing_{name}": (64, thing(name)) for name in THINGS}
PICTURES |= {
    f"chair_{name}_{facing}": old(chair(facing, cloth))
    for name, cloth in CHAIRS.items()
    for facing in ("up", "down", "left", "right")
}
