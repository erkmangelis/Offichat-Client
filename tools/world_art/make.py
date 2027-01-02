#!/usr/bin/env python3
"""Draws the office: people, furniture, floors and walls. Needs NumPy, Pillow and gcc. Run it from anywhere:
    python3 tools/world_art/make.py [people] [portraits] [furniture] [desks] [pets] [room]

Everything is built from simple solids, rendered from the same angle and turned into pixels, 32 to a tile. The game's
own unit is 16 to a tile, so it shows these pictures at half their size.
"""

import os
import sys
from multiprocessing import Pool
from pathlib import Path

os.environ.setdefault("OMP_NUM_THREADS", "1")

import numpy as np
from PIL import Image

import desks
import furniture
import people
import pets
import portraits
import room

ASSETS = Path(__file__).resolve().parents[2] / "assets"
## Around the tiles of a thing. MapView leaves the same out.
SIDE, BELOW, TALLEST = 32, 8, 140
## For shadows: the border at the sides, how far back and forward a thing reaches, and the slices it is cut into.
## FloorShadows in the game has the same numbers.
EDGE, BACK, FRONT, SLICES, SLICE = 16, 72, 8, 24, 3


def save(name, picture):
    path = ASSETS / f"{name}.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(picture).save(path, optimize=True)


def draw_piece(name):
    width, model = {**furniture.FURNITURE, **desks.PICTURES}[name]
    picture = furniture.bake(model, width + 2 * SIDE, TALLEST, SIDE, TALLEST - BELOW)
    top = np.argwhere(picture[..., 3] > 0)[:, 0].min() // 2 * 2
    return name, picture[top:]


def draw_solid(name):
    """Where a thing is solid, seen from above. Each bit of a pixel is a slice of its height, lowest first, so that
    the game can work out its shadow for any place of the sun."""
    width, model = furniture.FURNITURE[name]
    x, z, i = np.meshgrid(
        np.arange(-EDGE, width + EDGE) + 0.5, np.arange(-BACK, FRONT) + 0.5, np.arange(SLICES), indexing="ij")
    solid = model.inside(np.stack([x, (i + 0.5) * SLICE, z], -1))
    solid = solid.transpose(1, 0, 2).reshape(BACK + FRONT, width + 2 * EDGE, 3, 8)
    return name, np.packbits(solid, axis=-1, bitorder="little")[..., 0]


def draw_furniture():
    with Pool() as pool:
        for name, picture in pool.imap(draw_piece, furniture.FURNITURE):
            save(f"furniture/{name}", picture)
        for name, picture in pool.imap(draw_solid, furniture.FURNITURE):
            save(f"shadows/{name}", picture)


def draw_desks():
    with Pool() as pool:
        for name, picture in pool.imap(draw_piece, desks.PICTURES):
            if name.startswith("thing"):
                # It stands on the desk, so the floor isn't for its shadow.
                picture[picture[..., 3] < 100] = 0
            save(f"desks/{name}", picture)


def draw_frame(job):
    part, style, frame = job
    if part == "body":
        return people.pixel(people.shoot(people.frame(*frame, outfit=style))[0])
    return people.layer(frame, part, style)


def draw_people():
    """One sheet for each outfit, hair style and extra. A pixel is a material times 8 plus its shade, and the game
    looks the colour up in the palette of the person. The frames are in the order of people.FR."""
    sheets = [("body", style) for style in people.OUTFITS]
    sheets += [("hair", style) for style in people.HAIR] + [("acc", style) for style in people.ACC]
    count = len(people.FR)
    with Pool() as pool:
        frames = pool.map(draw_frame, [(*sheet, frame) for sheet in sheets for frame in people.FR], chunksize=8)
    rows = -(-count // people.COLUMNS)
    for i, (part, style) in enumerate(sheets):
        whole = np.zeros((rows * people.HT, people.COLUMNS * people.W), np.uint8)
        for j in range(count):
            y, x = divmod(j, people.COLUMNS)
            whole[y * people.HT : (y + 1) * people.HT, x * people.W : (x + 1) * people.W] = frames[i * count + j]
        save(f"people/{part}_{style}", whole)


def draw_portraits():
    """One picture for each outfit, hair style and extra, which the game puts together and colours."""
    jobs = [("body", style) for style in people.OUTFITS]
    jobs += [("hair", style) for style in people.HAIR] + [("acc", style) for style in people.ACC]
    with Pool() as pool:
        for (part, style), picture in zip(jobs, pool.imap(portraits.draw, jobs)):
            save(f"portraits/{part}_{style}", picture)


def draw_pets():
    """One sheet for each kind and coat, with the frames in the order of pets.FRAMES."""
    sheets = [(kind, coat) for kind, coats in pets.COATS.items() for coat in range(len(coats))]
    with Pool() as pool:
        frames = pool.map(pets.draw, [(*sheet, frame) for sheet in sheets for frame in pets.FRAMES], chunksize=8)
    for i, (kind, coat) in enumerate(sheets):
        whole = np.zeros((-(-len(pets.FRAMES) // pets.COLUMNS) * pets.H, pets.COLUMNS * pets.W, 4), np.uint8)
        for j in range(len(pets.FRAMES)):
            y, x = divmod(j, pets.COLUMNS)
            whole[y * pets.H : (y + 1) * pets.H, x * pets.W : (x + 1) * pets.W] = frames[i * len(pets.FRAMES) + j]
        save(f"pets/{kind}_{coat}", whole)
    for name in pets.THINGS:
        save(f"pets/{name}", pets.draw_thing(name))


def draw_room():
    for name, picture in room.PICTURES.items():
        save(name, picture())


if __name__ == "__main__":
    wanted = sys.argv[1:] or ["people", "portraits", "furniture", "desks", "pets", "room"]
    for what in wanted:
        {"people": draw_people, "portraits": draw_portraits, "furniture": draw_furniture, "desks": draw_desks,
         "pets": draw_pets, "room": draw_room}[what]()
