#!/usr/bin/env python3
"""Draws every image in assets/. Needs Pillow. Run it from the repository root: python3 tools/make_art.py

Avatar layers are drawn in greys and tinted by the game, so one sheet covers every colour.
Avatar sheets have a column per frame (stand, step, other step, sit) and a row per direction
(down, up, right); left is right mirrored. The hair sheet repeats the rows for each style.
"""
from pathlib import Path

from PIL import Image, ImageDraw

ASSETS = Path(__file__).resolve().parent.parent / "assets"
OUTLINE = (38, 32, 48, 255)
FRAME_W, FRAME_H = 16, 24
STAND, STEP_A, STEP_B, SIT = range(4)
DOWN, UP, RIGHT = range(3)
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


# --- Avatars -------------------------------------------------------------------------------------

def body_offset(frame):
    return {STAND: 1, STEP_A: 0, STEP_B: 0, SIT: 3}[frame]


def avatar_frames(rows):
    for row in range(rows):
        for frame in range(4):
            yield row, frame, frame * FRAME_W, row * FRAME_H


def draw_body():
    c = Canvas(FRAME_W * 4, FRAME_H * 3)
    for facing, frame, x, y in avatar_frames(3):
        c.at(x, y + body_offset(frame))
        c.round(3, 2, 10, 10, LIGHT, 3)  # head
        c.box(4, 10, 8, 1, MID)
        if facing == DOWN:
            c.box(5, 7, 1, 2, OUTLINE).box(10, 7, 1, 2, OUTLINE)
            c.box(4, 9, 1, 1, DARK).box(11, 9, 1, 1, DARK)
        elif facing == RIGHT:
            c.box(10, 7, 1, 2, OUTLINE).box(9, 9, 1, 1, DARK)
        # hands
        swing = {STAND: 0, STEP_A: 1, STEP_B: -1, SIT: 0}[frame]
        if facing == RIGHT:
            c.box(7 + swing * 2, 17, 2, 1, MID)
        else:
            c.box(3, 17 + swing, 1, 1, MID).box(12, 17 - swing, 1, 1, MID)
    c.save("avatar/body.png")


def draw_shirt():
    c = Canvas(FRAME_W * 4, FRAME_H * 3)
    for facing, frame, x, y in avatar_frames(3):
        c.at(x, y + body_offset(frame))
        swing = {STAND: 0, STEP_A: 1, STEP_B: -1, SIT: 0}[frame]
        if facing == RIGHT:
            c.round(4, 11, 8, 8, LIGHT, 1).box(5, 17, 6, 1, DARK)
            c.box(7 + swing, 13, 2, 4, DARK)
        else:
            c.round(3, 11, 10, 8, LIGHT, 1).box(4, 17, 8, 1, DARK)
            c.box(4, 13, 1, 4, DARK).box(11, 13, 1, 4, DARK)
            if facing == DOWN:
                c.box(7, 12, 2, 1, DARK)
        c.box(3, 17, 1, 1, (0, 0, 0, 0)).box(12, 17, 1, 1, (0, 0, 0, 0))
    c.save("avatar/shirt.png")


def draw_pants():
    c = Canvas(FRAME_W * 4, FRAME_H * 3)
    shoe = (70, 66, 82, 255)
    for facing, frame, x, y in avatar_frames(3):
        c.at(x, y)
        if frame == SIT:
            if facing == RIGHT:
                c.round(5, 19, 8, 3, LIGHT, 1).box(11, 21, 2, 2, shoe)
            elif facing == DOWN:
                c.round(4, 19, 8, 4, LIGHT, 1).box(7, 20, 2, 3, OUTLINE).box(5, 22, 2, 1, shoe).box(9, 22, 2, 1, shoe)
            continue
        if facing == RIGHT:
            spread = {STAND: 0, STEP_A: 2, STEP_B: -2}[frame]
            c.outlined(6 - spread, 17, 4, 6, DARK).box(7 - spread, 21, 2, 1, shoe)
            c.outlined(6 + spread, 17, 4, 6, LIGHT).box(7 + spread, 21, 3, 1, shoe)
        else:
            left, right = {STAND: (0, 0), STEP_A: (-1, 0), STEP_B: (0, -1)}[frame]
            c.outlined(4, 17, 5, 6 + left, LIGHT).box(5, 21 + left, 3, 1, shoe)
            c.outlined(7, 17, 5, 6 + right, LIGHT).box(8, 21 + right, 3, 1, shoe)
    c.save("avatar/pants.png")


def draw_hair():
    c = Canvas(FRAME_W * 4, FRAME_H * 12)
    for row, frame, x, y in avatar_frames(12):
        style, facing = divmod(row, 3)
        c.at(x, y + body_offset(frame))
        # The cap that every style shares.
        if facing == UP:
            c.round(3, 1, 10, 9, LIGHT, 3).box(5, 8, 6, 1, DARK)
        elif facing == DOWN:
            c.round(3, 1, 10, 5, LIGHT, 2).box(4, 5, 8, 1, (0, 0, 0, 0)).box(4, 4, 8, 1, MID)
        else:
            c.round(3, 1, 10, 5, LIGHT, 2).box(7, 5, 5, 1, (0, 0, 0, 0))
            c.box(3, 4, 4, 5, LIGHT).box(3, 4, 1, 5, OUTLINE).box(6, 6, 1, 3, DARK)
        if style == 1:  # long
            if facing == UP:
                c.round(2, 4, 12, 10, LIGHT, 2).box(4, 11, 8, 1, DARK).box(5, 3, 6, 2, LIGHT)
            elif facing == DOWN:
                c.outlined(2, 3, 3, 10, LIGHT).outlined(11, 3, 3, 10, LIGHT)
            else:
                c.outlined(2, 3, 5, 11, LIGHT).box(3, 10, 3, 1, DARK)
        elif style == 2:  # spiky
            for i in range(3, 13, 3):
                c.box(i, 0, 2, 2, OUTLINE).box(i, 1, 1, 2, LIGHT)
        elif style == 3:  # bun
            c.round(5 if facing != RIGHT else 1, 0 if facing != RIGHT else 1, 6, 5, LIGHT, 2)
    c.save("avatar/hair.png")


# --- Office --------------------------------------------------------------------------------------

def draw_tiles():
    """Wood, carpet, kitchen tile, lounge carpet, wall top, wall front, pavement."""
    c = Canvas(16 * 7, 16)
    c.at(0, 0).box(0, 0, 16, 16, (204, 166, 124, 255))
    for row, joint in ((0, 11), (8, 3)):
        c.box(0, row + 7, 16, 1, (192, 153, 112, 255)).box(joint, row, 1, 7, (192, 153, 112, 255))
        c.box((joint + 4) % 11, row + 2, 5, 1, (209, 172, 131, 255)).box((joint + 9) % 12, row + 5, 4, 1, (199, 161, 119, 255))
    for i, (base, fleck) in ((1, ((96, 118, 150, 255), (104, 127, 160, 255))), (3, ((138, 104, 132, 255), (148, 114, 142, 255)))):
        c.at(16 * i, 0).box(0, 0, 16, 16, base)
        for x, y in ((2, 3), (9, 1), (13, 6), (5, 9), (11, 12), (1, 13)):
            c.box(x, y, 2, 1, fleck)
    c.at(32, 0).box(0, 0, 16, 16, (226, 230, 230, 255)).box(0, 0, 8, 8, (206, 214, 216, 255)).box(8, 8, 8, 8, (206, 214, 216, 255))
    c.at(64, 0).box(0, 0, 16, 16, (62, 66, 86, 255))
    c.at(80, 0).box(0, 0, 16, 16, (222, 216, 204, 255)).box(0, 0, 16, 3, (62, 66, 86, 255))
    c.box(0, 3, 16, 1, (190, 182, 170, 255)).box(0, 13, 16, 3, (156, 134, 116, 255)).box(0, 13, 16, 1, (128, 108, 94, 255))
    c.at(96, 0).box(0, 0, 16, 16, (75, 85, 109, 255)).box(0, 7, 16, 1, (69, 79, 102, 255)).box(8, 8, 1, 7, (69, 79, 102, 255))
    c.box(0, 0, 1, 16, (65, 74, 96, 255)).box(0, 15, 16, 1, (65, 74, 96, 255))
    c.save("tiles/tiles.png")


WOOD, WOOD_DARK, WOOD_LIGHT = (166, 116, 76, 255), (128, 86, 56, 255), (190, 140, 96, 255)
GREY, GREY_DARK, WHITE = (150, 158, 172, 255), (104, 112, 128, 255), (240, 243, 246, 255)
SCREEN, CLOTH, CLOTH_DARK = (92, 178, 214, 255), (86, 142, 134, 255), (64, 112, 106, 255)


def draw_furniture():
    def new(name, w, h, paint):
        c = Canvas(w, h)
        paint(c)
        c.save(f"furniture/{name}.png")

    def table(c, w, h, top=WOOD_LIGHT):
        c.outlined(2, h - 6, 3, 6, WOOD_DARK).outlined(w - 5, h - 6, 3, 6, WOOD_DARK)
        c.round(0, 2, w, h - 6, top, 2).box(2, h - 6, w - 4, 1, WOOD_DARK)

    def desk(c):
        c.at(0, 8)
        table(c, 32, 16, WOOD)
        c.at(0, 0).outlined(10, 0, 13, 9, GREY_DARK).box(11, 1, 11, 6, SCREEN).box(12, 2, 4, 1, WHITE).box(12, 4, 7, 1, WHITE)
        c.box(15, 9, 3, 2, GREY_DARK).box(12, 14, 9, 2, WHITE).box(24, 13, 2, 3, WHITE).box(4, 12, 4, 4, WHITE).box(5, 13, 2, 1, GREY)

    def meeting(c):
        table(c, 64, 32)
        for x in (8, 26, 44):
            c.box(x, 8, 7, 5, WHITE).box(x + 1, 9, 4, 1, GREY).box(x + 1, 11, 3, 1, GREY)
        c.box(20, 18, 10, 5, GREY_DARK).box(21, 19, 8, 3, SCREEN)

    def round_table(c):
        c.outlined(13, 12, 6, 6, GREY_DARK).round(2, 2, 28, 13, WHITE, 6).box(9, 6, 4, 4, (214, 120, 92, 255)).box(20, 7, 3, 3, CLOTH)

    def coffee_table(c):
        table(c, 32, 14)
        c.box(8, 5, 6, 3, (206, 92, 92, 255)).box(20, 4, 3, 3, WHITE)

    def tic_tac_toe_table(c):
        table(c, 32, 16)
        c.box(9, 3, 14, 8, WHITE)
        for x in (13, 18):
            c.box(x, 3, 1, 8, GREY_DARK)
        c.box(9, 5, 14, 1, GREY_DARK).box(9, 8, 14, 1, GREY_DARK)
        c.box(10, 3, 2, 2, SCREEN).box(15, 6, 2, 2, (214, 92, 92, 255)).box(20, 9, 2, 2, SCREEN)

    def connect_four_table(c):
        c.at(0, 8)
        table(c, 32, 16)
        c.at(0, 0).outlined(6, 0, 20, 14, SCREEN)
        for i in range(12):
            color = [(226, 184, 92, 255), (214, 92, 92, 255), (40, 50, 80, 255)][(i * 5 + i // 4) % 3]
            c.box(8 + i % 4 * 5, 2 + i // 4 * 4, 2, 2, color)

    def pong_table(c):
        table(c, 32, 16, (70, 140, 110, 255))
        c.box(15, 2, 2, 9, WHITE).box(4, 4, 1, 4, WHITE).box(27, 5, 1, 4, WHITE).box(20, 6, 2, 2, WHITE)

    def drawing_board(c):
        c.box(6, 20, 2, 9, WOOD_DARK).box(40, 20, 2, 9, WOOD_DARK)
        c.outlined(0, 0, 48, 22, WOOD).box(3, 3, 42, 16, WHITE)
        c.round(9, 7, 9, 9, (226, 184, 92, 255), 3).box(24, 12, 14, 2, (92, 160, 92, 255)).box(29, 6, 5, 6, (206, 92, 92, 255))
        for x, color in ((8, (206, 92, 92, 255)), (13, SCREEN), (18, (92, 160, 92, 255))):
            c.box(x, 20, 3, 2, color)

    def tag_flag(c):
        c.round(2, 27, 12, 5, GREY_DARK, 2).box(7, 2, 2, 26, WOOD_DARK)
        c.outlined(8, 2, 8, 8, (224, 82, 77, 255))

    def arcade(c):
        c.outlined(0, 0, 16, 34, (96, 74, 150, 255)).box(2, 2, 12, 4, (242, 206, 62, 255))
        c.box(2, 8, 12, 9, (30, 34, 50, 255)).box(4, 10, 3, 3, (240, 145, 59, 255)).box(8, 10, 3, 3, (242, 206, 62, 255))
        c.box(1, 19, 14, 4, GREY_DARK).box(4, 18, 2, 3, (224, 82, 77, 255)).box(9, 20, 2, 1, SCREEN).box(12, 20, 2, 1, (92, 160, 92, 255))
        c.box(5, 26, 6, 5, (70, 54, 112, 255))

    def whiteboard(c):
        c.outlined(0, 0, 48, 20, GREY).box(2, 2, 44, 16, WHITE)
        for x, y, w, color in ((5, 5, 12, SCREEN), (5, 9, 18, GREY_DARK), (5, 13, 9, GREY_DARK), (29, 5, 3, CLOTH), (33, 8, 3, SCREEN), (37, 6, 3, (214, 120, 92, 255))):
            c.box(x, y, w, 1 if w > 3 else 16 - y, color)
        c.box(6, 20, 2, 5, GREY_DARK).box(40, 20, 2, 5, GREY_DARK)

    def plant(c):
        c.round(4, 17, 8, 7, (196, 112, 80, 255), 1)
        green, dark = (92, 160, 92, 255), (62, 122, 74, 255)
        c.round(1, 6, 7, 9, green, 3).round(8, 5, 7, 10, green, 3).round(4, 0, 8, 12, green, 3)
        c.box(7, 5, 1, 13, dark).box(4, 9, 1, 4, dark).box(11, 8, 1, 5, dark)

    def bookshelf(c):
        c.outlined(0, 0, 32, 32, WOOD_DARK)
        colors = ((206, 92, 92, 255), SCREEN, (226, 184, 92, 255), CLOTH, (150, 112, 176, 255), WHITE)
        for shelf in range(3):
            y = 2 + shelf * 10
            c.box(2, y, 28, 8, (84, 56, 40, 255))
            for i in range(9):
                height = 5 + (i * 7 + shelf * 3) % 3
                c.box(3 + i * 3, y + 8 - height, 2, height, colors[(i + shelf * 2) % len(colors)])

    def counter(c):
        c.outlined(0, 4, 32, 20, (206, 196, 180, 255)).box(0, 4, 32, 5, GREY_DARK).box(1, 5, 30, 3, GREY)
        c.box(15, 10, 1, 13, OUTLINE).box(12, 14, 2, 1, GREY_DARK).box(18, 14, 2, 1, GREY_DARK)

    def coffee_machine(c):
        c.outlined(0, 9, 16, 15, (206, 196, 180, 255)).box(0, 9, 16, 4, GREY_DARK)
        c.outlined(2, 0, 12, 12, (70, 72, 86, 255)).box(4, 2, 3, 2, (226, 92, 92, 255)).box(9, 2, 3, 2, SCREEN).box(6, 7, 4, 3, WHITE)

    def fridge(c):
        c.outlined(0, 0, 16, 32, WHITE).box(1, 11, 14, 1, GREY).box(12, 5, 1, 4, GREY_DARK).box(12, 14, 1, 7, GREY_DARK).box(3, 4, 3, 3, (226, 184, 92, 255))

    def doormat(c):
        c.box(2, 1, 28, 14, (141, 79, 74, 255)).box(4, 3, 24, 10, (176, 106, 95, 255))

    def water_cooler(c):
        c.outlined(2, 11, 12, 15, WHITE).box(5, 16, 2, 2, (206, 92, 92, 255)).box(9, 16, 2, 2, SCREEN)
        c.round(3, 0, 10, 12, (150, 206, 232, 255), 2).box(5, 2, 2, 7, WHITE)

    def rug(c):
        c.round(1, 1, 94, 78, (214, 176, 132, 255), 4)
        c.draw.rounded_rectangle((6, 6, 89, 73), 3, outline=(186, 128, 104, 255), width=2)

    def stage(c):
        c.outlined(0, 0, 64, 32, (166, 112, 78, 255)).box(1, 26, 62, 5, (118, 76, 60, 255))
        for y in (6, 13, 20):
            c.box(1, y, 62, 1, (140, 92, 68, 255))
        for x in (8, 24, 40, 56):
            c.box(x - 1, 28, 3, 1, (255, 226, 140, 255))

    def sofa(c):
        c.round(0, 0, 48, 14, CLOTH, 3).round(0, 6, 6, 14, CLOTH_DARK, 2).round(42, 6, 6, 14, CLOTH_DARK, 2)
        c.outlined(5, 9, 38, 10, CLOTH).box(17, 10, 1, 8, CLOTH_DARK).box(30, 10, 1, 8, CLOTH_DARK)

    def chair(facing, seat, dark):
        def paint(c):
            c.box(7, 13, 2, 5, GREY_DARK).box(4, 17, 8, 1, OUTLINE)
            if facing == "down":
                c.round(3, 2, 10, 9, dark, 2).round(3, 8, 10, 6, seat, 2)
            elif facing == "up":
                c.round(3, 8, 10, 5, seat, 2).round(3, 5, 10, 9, dark, 2)
            else:
                x = 2 if facing == "right" else 10
                c.round(3, 8, 10, 6, seat, 2).round(x, 1, 4, 11, dark, 1)
        return paint

    def armchair(facing):
        def paint(c):
            x = 0 if facing == "right" else 11
            c.round(0, 6, 16, 12, CLOTH, 2).round(x, 0, 5, 18, CLOTH_DARK, 2)
        return paint

    new("desk", 32, 24, desk)
    new("meetingTable", 64, 32, meeting)
    new("roundTable", 32, 18, round_table)
    new("coffeeTable", 32, 14, coffee_table)
    new("ticTacToeTable", 32, 16, tic_tac_toe_table)
    new("connectFourTable", 32, 24, connect_four_table)
    new("pongTable", 32, 16, pong_table)
    new("drawingBoard", 48, 29, drawing_board)
    new("tagFlag", 16, 32, tag_flag)
    new("arcade", 16, 34, arcade)
    new("whiteboard", 48, 25, whiteboard)
    new("plant", 16, 24, plant)
    new("bookshelf", 32, 32, bookshelf)
    new("counter", 32, 24, counter)
    new("coffeeMachine", 16, 24, coffee_machine)
    new("fridge", 16, 32, fridge)
    new("waterCooler", 16, 26, water_cooler)
    new("doormat", 32, 16, doormat)
    new("rug", 96, 80, rug)
    new("stage", 64, 32, stage)
    new("sofa", 48, 20, sofa)
    for facing in ("down", "up", "left", "right"):
        new(f"chair_{facing}", 16, 18, chair(facing, (98, 112, 146, 255), (74, 86, 118, 255)))
    for facing in ("left", "right"):
        new(f"armchair_{facing}", 16, 18, armchair(facing))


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
    icon("lock", (3, 7, 10, 7), (5, 3, 6, 1), (5, 3, 1, 5), (10, 3, 1, 5))


# What the buttons around a shared screen do, on 12 by 12 pixels.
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
    draw_body()
    draw_shirt()
    draw_pants()
    draw_hair()
    draw_tiles()
    draw_furniture()
    draw_emotes()
    draw_hands()
    draw_voice()
    draw_menu()
    draw_screen_icons()
    draw_icon()
