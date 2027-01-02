#!/usr/bin/env python3
"""Draws the small pictures in assets/: emotes, hands, and the icons. Needs Pillow. Run it from the repository root:
python3 tools/make_art.py. The office and the people in it come from tools/world_art/make.py.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ASSETS = Path(__file__).resolve().parent.parent / "assets"
OUTLINE = (38, 32, 48, 255)
LIGHT, MID, DARK = (255, 255, 255, 255), (222, 222, 226, 255), (178, 178, 190, 255)


class Canvas:
    def __init__(self, w, h):
        self.image = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.image)
        self.dx = self.dy = 0

    def at(self, dx, dy):
        self.dx, self.dy = dx, dy
        return self

    def box(self, x, y, w, h, color):
        x, y = x + self.dx, y + self.dy
        self.draw.rectangle((x, y, x + w - 1, y + h - 1), fill=color)
        return self

    def outlined(self, x, y, w, h, color):
        return self.box(x, y, w, h, OUTLINE).box(x + 1, y + 1, w - 2, h - 2, color)

    def round(self, x, y, w, h, color, radius=2):
        x, y = x + self.dx, y + self.dy
        self.draw.rounded_rectangle((x, y, x + w - 1, y + h - 1), radius, fill=color, outline=OUTLINE)
        return self

    def save(self, name):
        path = ASSETS / name
        path.parent.mkdir(parents=True, exist_ok=True)
        self.image.save(path, optimize=True)


WHITE, SCREEN = (240, 243, 246, 255), (92, 178, 214, 255)


# --- Emotes and icon -----------------------------------------------------------------------------

def pattern(name, rows, palette, folder="emotes"):
    c = Canvas(16, 16)
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key in palette:
                c.box(x, y, 1, 1, palette[key])
    c.save(f"{folder}/{name}.png")


def draw_emotes():
    skin, red = (250, 206, 92, 255), (226, 78, 92, 255)
    colors = {"#": OUTLINE, "y": skin, "r": red, "w": WHITE, "b": (124, 84, 60, 255), "c": SCREEN, "p": (255, 150, 160, 255)}
    pattern("wave", ["", "    ##  ##", "   #yy##yy# ##", "   #yy##yy##yy#", "   #yy##yy##yy#", "   #yy##yy##yy#", " ###yyyyyyyyyy#", "#yy#yyyyyyyyyy#", "#yyyyyyyyyyyyy#", " #yyyyyyyyyyyy#", "  #yyyyyyyyyy#", "   #yyyyyyyy#", "    #yyyyyy#", "     ######"], colors)
    pattern("heart", ["", "", "  ####   ####", " #rrrr# #rrrr#", "#rpprrr#rrrrrr#", "#rprrrrrrrrrrr#", "#rrrrrrrrrrrrr#", "#rrrrrrrrrrrrr#", " #rrrrrrrrrrr#", "  #rrrrrrrrr#", "   #rrrrrrr#", "    #rrrrr#", "     #rrr#", "      #r#", "       #"], colors)
    pattern("laugh", ["", "    ########", "  ##yyyyyyyy##", " #yyyyyyyyyyyy#", " #yy##yyyy##yy#", "#yy#yy#yy#yy#yy#", "#yyyyyyyyyyyyyy#", "#ccyyyyyyyyyycc#", "#cc##########cc#", "#yy#wwwwwwww#yy#", "#yyy#rrrrrr#yyy#", " #yyy#rrrr#yyy#", " #yyyy####yyyy#", "  ##yyyyyyyy##", "    ########"], colors)
    pattern("thumbsUp", ["", "       ##", "      #yy#", "      #yy#", "     #yyy#", "    #yyyy#", " ####yyyy#####", "#cc##yyyyyyyyy#", "#cc#yyyyyyyyyy#", "#cc#yyyyyyyyyy#", "#cc#yyyyyyyyyy#", "#cc#yyyyyyyyy#", "#cc##yyyyyyyy#", " ############"], colors)
    pattern("question", ["", "    ######", "   #cccccc#", "  #ccc##ccc#", "  #cc#  #cc#", "   ##   #cc#", "       #ccc#", "      #ccc#", "     #ccc#", "     #cc#", "      ##", "      ##", "     #cc#", "     #cc#", "      ##"], colors)
    pattern("coffee", ["     #   #", "    #   #", "     #   #", "", " ###########", " #bbbbbbbbb###", " #wwwwwwwww#ww#", " #wwwwwwwww# #w#", " #wwwwwwwww# #w#", " #wwwwwwwww#ww#", " #wwwwwwwww###", "  #wwwwwww#", "   #######", " ###########"], colors)


def draw_hands():
    """Rock, paper, scissors."""
    colors = {"#": OUTLINE, "y": (250, 206, 92, 255), "d": (214, 164, 62, 255)}
    pattern("rock", ["", "", "", "   ##########", "  #yy#yy#yy#y#", " #yyy#yy#yy#yy#", " #yyy#yy#yy#yy#", "#yyyy#yy#yy#yy#", "#yyyydddddddyy#", "#yyyyyyyyyyyyy#", "#yyyyyyyyyyyyy#", " #yyyyyyyyyyyy#", "  #yyyyyyyyyy#", "   ##########"], colors, "hands")
    pattern("paper", ["      ##", "   ###yy###", "  #yy#yy#yy#", "  #yy#yy#yy###", "  #yy#yy#yy#yy#", "  #yy#yy#yy#yy#", "  #yy#yy#yy#yy#", "###yyyyyyyyyyy#", "#yy#yyyyyyyyyy#", "#yyyyyyyyyyyyy#", " #yyyyydddyyyy#", "  #yyyyyyyyyy#", "   #yyyyyyyy#", "    #yyyyyy#", "     ######"], colors, "hands")
    pattern("scissors", ["  ##      ##", " #yy#    #yy#", " #yyy#  #yyy#", "  #yy#  #yy#", "  #yyy##yyy#", "   #yy##yy#", "   #yyyyyy###", "  ##yyyyy#yy##", " #yy#yyyy#yy#y#", " #yyyyddddyy#y#", " #yyyyyyyydddy#", "  #yyyyyyyyyy#", "   #yyyyyyyy#", "    #yyyyyy#", "     ######"], colors, "hands")


def draw_voice():
    """White, so that the game can tint them. The crossed-out ones are drawn over the plain ones."""
    def icon(name, paint, crossed=False):
        c = Canvas(16, 16)
        paint(c)
        if crossed:
            for i in range(1, 15):
                c.box(i, 15 - i, 2, 1, WHITE).box(i + 1, 16 - i, 2, 1, (0, 0, 0, 0))
        c.save(f"voice/{name}.png")

    def microphone(c):
        c.box(6, 1, 4, 8, WHITE).box(5, 2, 6, 6, WHITE)
        c.box(3, 6, 1, 3, WHITE).box(12, 6, 1, 3, WHITE).box(4, 9, 1, 2, WHITE).box(11, 9, 1, 2, WHITE)
        c.box(5, 11, 6, 1, WHITE).box(7, 12, 2, 2, WHITE).box(5, 14, 6, 1, WHITE)

    def headphones(c):
        c.box(5, 2, 6, 1, WHITE).box(3, 3, 2, 1, WHITE).box(11, 3, 2, 1, WHITE)
        c.box(2, 4, 2, 5, WHITE).box(12, 4, 2, 5, WHITE)
        c.box(1, 8, 4, 6, WHITE).box(11, 8, 4, 6, WHITE)

    def settings(c):
        for y, knob in ((3, 10), (7, 4), (11, 8)):
            c.box(1, y, 14, 2, WHITE).box(knob, y - 1, 3, 4, WHITE)

    def leave(c):
        for i in range(10):
            c.box(3 + i, 3 + i, 2, 1, WHITE).box(12 - i, 3 + i, 2, 1, WHITE)

    def camera(c):
        c.box(1, 4, 9, 8, WHITE)
        c.box(11, 7, 1, 2, WHITE).box(12, 6, 1, 4, WHITE).box(13, 5, 2, 6, WHITE)

    def screen(c):
        c.box(1, 2, 14, 10, WHITE).box(2, 3, 12, 8, (0, 0, 0, 0))
        c.box(7, 4, 2, 6, WHITE).box(6, 5, 4, 1, WHITE).box(5, 6, 6, 1, WHITE)
        c.box(7, 12, 2, 1, WHITE).box(4, 13, 8, 1, WHITE)

    def call(c):
        c.box(2, 3, 4, 4, WHITE).box(3, 7, 3, 2, WHITE).box(4, 9, 3, 1, WHITE).box(5, 10, 3, 1, WHITE)
        c.box(6, 11, 3, 1, WHITE).box(7, 12, 7, 1, WHITE).box(9, 10, 5, 4, WHITE)

    def announce(c):
        c.box(1, 6, 4, 4, WHITE).box(5, 5, 2, 6, WHITE).box(7, 4, 2, 8, WHITE).box(9, 3, 2, 10, WHITE)
        c.box(3, 10, 2, 4, WHITE).box(13, 7, 2, 2, WHITE).box(12, 4, 2, 1, WHITE).box(12, 11, 2, 1, WHITE)

    def reach(c):
        c.box(1, 6, 4, 4, WHITE).box(6, 6, 2, 4, WHITE).box(5, 4, 2, 2, WHITE).box(5, 10, 2, 2, WHITE)
        c.box(9, 4, 2, 8, WHITE).box(8, 2, 2, 2, WHITE).box(8, 12, 2, 2, WHITE)
        c.box(12, 3, 2, 10, WHITE).box(11, 1, 2, 2, WHITE).box(11, 13, 2, 2, WHITE)

    def hand(c):
        for x, top in ((4, 3), (7, 1), (10, 2)):
            c.box(x, top, 2, 9 - top, WHITE)
        c.box(13, 5, 2, 5, WHITE).box(4, 8, 11, 5, WHITE).box(1, 8, 2, 3, WHITE).box(2, 10, 3, 2, WHITE).box(5, 13, 8, 2, WHITE)

    icon("microphone", microphone)
    icon("reach", reach)
    icon("hand", hand)
    icon("microphone_off", microphone, crossed=True)
    icon("headphones", headphones)
    icon("headphones_off", headphones, crossed=True)
    icon("settings", settings)
    icon("leave", leave)
    icon("call", call)
    icon("announce", announce)
    icon("screen", screen)
    icon("camera", camera)
    icon("camera_off", camera, crossed=True)


def draw_menu():
    """Small pictures for the buttons of the interface."""
    def icon(name, *boxes):
        c = Canvas(16, 16)
        for box in boxes:
            c.box(*box, WHITE)
        c.save(f"ui/{name}.png")

    icon("seat", (4, 2, 2, 12), (4, 8, 8, 2), (10, 8, 2, 6))
    icon("door", (3, 2, 10, 2), (3, 2, 1, 12), (12, 2, 1, 12), (3, 13, 10, 1), (9, 7, 2, 2))
    icon("game", (2, 5, 12, 1), (2, 11, 12, 1), (2, 5, 1, 7), (13, 5, 1, 7), (4, 8, 3, 1), (5, 7, 1, 3), (10, 7, 1, 1), (11, 9, 1, 1))
    icon("chat", (2, 3, 12, 1), (2, 10, 12, 1), (2, 3, 1, 8), (13, 3, 1, 8), (4, 11, 1, 3), (5, 11, 1, 2), (5, 6, 6, 1), (5, 8, 4, 1))
    for name, color in (("available", (95, 207, 128, 255)), ("busy", (240, 113, 107, 255)), ("away", (232, 187, 84, 255))):
        c = Canvas(16, 16)
        c.box(5, 3, 6, 10, color).box(3, 5, 10, 6, color).box(4, 4, 8, 8, color).save(f"ui/{name}.png")
    speaker = ((2, 6, 3, 4), (5, 5, 1, 6), (6, 4, 1, 8), (7, 3, 1, 10))
    icon("sound", *speaker, (9, 6, 1, 4), (11, 4, 1, 1), (12, 5, 1, 6), (11, 11, 1, 1))
    icon("sound_off", *speaker, *((9 + i, 5 + i, 1, 1) for i in range(6)), *((14 - i, 5 + i, 1, 1) for i in range(6)))
    icon("desk", (2, 7, 12, 2), (3, 9, 1, 5), (12, 9, 1, 5), (5, 2, 6, 4), (7, 6, 2, 1))
    icon("note", (3, 2, 10, 1), (3, 2, 1, 12), (12, 2, 1, 8), (3, 13, 7, 1), (9, 10, 1, 3), (9, 10, 4, 1), (11, 11, 1, 1), (10, 12, 1, 1), (5, 5, 6, 1), (5, 7, 4, 1))
    icon("save", (2, 2, 10, 1), (2, 2, 1, 12), (13, 4, 1, 10), (12, 3, 1, 1), (2, 13, 12, 1), (5, 3, 1, 3), (10, 3, 1, 3), (5, 6, 6, 1), (5, 9, 6, 1), (5, 9, 1, 5), (10, 9, 1, 5))
    icon("star", (7, 1, 2, 4), (1, 5, 14, 2), (3, 7, 10, 2), (4, 9, 8, 2), (3, 11, 3, 2), (10, 11, 3, 2), (6, 3, 4, 2))
    icon("lock", (3, 7, 10, 7), (5, 3, 6, 1), (5, 3, 1, 5), (10, 3, 1, 5))


# What the buttons around a shared screen do, and for the pet, on 12 by 12 pixels.
SCREEN_ICONS = {
    "menu": [
        "............", "............", ".##########.", ".##########.",
        "............", ".##########.", ".##########.", "............",
        ".##########.", ".##########.", "............", "............",
    ],
    "eye": [
        "............", "............", "...######...", "..#......#..",
        ".#...##...#.", "#...####...#", "#...####...#", ".#...##...#.",
        "..#......#..", "...######...", "............", "............",
    ],
    "volume": [
        "............", ".....#......", "....##...#..", "...###....#.",
        "######.#...#", "######..#..#", "######..#..#", "######.#...#",
        "...###....#.", "....##...#..", ".....#......", "............",
    ],
    "volume_off": [
        "............", ".....#......", "....##......", "...###......",
        "######.#...#", "######..#.#.", "######...#..", "######..#.#.",
        "...###.#...#", "....##......", ".....#......", "............",
    ],
    "bigger": [
        "............", ".....######.", ".........##.", "........#.#.",
        ".#......#.#.", ".#.....#..#.", ".#..#.....#.", ".#.#......#.",
        ".#.#........", ".##.........", ".######.....", "............",
    ],
    "smaller": [
        "..........#.", "......#..#..", "......#.#...", "......##....",
        "......####..", "............", "............", "..####......",
        "....##......", "...#.#......", "..#..#......", ".#..........",
    ],
    "pop_out": [
        "............", "###########.", "#.........#.", "#.........#.",
        "#.........#.", "#....#######", "#....#######", "#....#######",
        "######.#####", ".....#######", "............", "............",
    ],
    "full_screen": [
        "............", "####....####", "#..........#", "#..........#",
        "#..........#", "............", "............", "#..........#",
        "#..........#", "#..........#", "####....####", "............",
    ],
    "change": [
        "............", "........#...", "........##..", ".##########.",
        "........##..", "........#...", "...#........", "..##........",
        ".##########.", "..##........", "...#........", "............",
    ],
    "close": [
        "............", ".##......##.", ".###....###.", "..###..###..",
        "...######...", "....####....", "....####....", "...######...",
        "..###..###..", ".###....###.", ".##......##.", "............",
    ],
    "picture": [
        "............", "############", "#..........#", "#.......##.#",
        "#.......##.#", "#...#......#", "#..###...#.#", "#.#####.####",
        "#.#########.", "#..........#", "############", "............",
    ],
    "heart": [
        "............", "..###..###..", ".##########.", ".##########.",
        ".##########.", ".##########.", "..########..", "...######...",
        "....####....", ".....##.....", "............", "............",
    ],
    "paw": [
        "............", "...##..##...", "...##..##...", ".#.##..##.#.",
        ".##......##.", ".##.####.##.", "...######...", "..########..",
        "..########..", "..###..###..", "............", "............",
    ],
    "bring_back": [
        "............", "....#.......", "...##.......", "..#########.",
        ".###########", "..#########.", "...##.....##", "....#.....##",
        "..........##", "......#####.", "......####..", "............",
    ],
}


def draw_screen_icons():
    for name, rows in SCREEN_ICONS.items():
        picture = Image.new("RGBA", (12, 12), (255, 255, 255, 0))
        for y, row in enumerate(rows):
            for x, mark in enumerate(row):
                if mark == "#":
                    picture.putpixel((x, y), (255, 255, 255, 255))
        # One and a half times as large, with soft edges instead of uneven ones.
        large = picture.resize((72, 72), Image.NEAREST).resize((18, 18), Image.BOX)
        large.putdata([(255, 255, 255, alpha) for *_, alpha in large.getdata()])
        large.save(ASSETS / "ui" / f"{name}.png")


def draw_icon():
    c = Canvas(32, 32)
    c.round(1, 2, 30, 22, (91, 141, 239, 255), 6)
    c.box(8, 23, 6, 2, (91, 141, 239, 255)).box(7, 24, 5, 4, OUTLINE).box(8, 23, 3, 4, (91, 141, 239, 255))
    c.outlined(9, 8, 14, 10, WHITE).box(12, 11, 3, 3, SCREEN).box(17, 11, 3, 3, SCREEN).box(14, 15, 4, 2, OUTLINE)
    c.image.resize((256, 256), Image.Resampling.NEAREST).save(ASSETS / "icon.png", optimize=True)


if __name__ == "__main__":
    draw_emotes()
    draw_hands()
    draw_voice()
    draw_menu()
    draw_screen_icons()
    draw_icon()
