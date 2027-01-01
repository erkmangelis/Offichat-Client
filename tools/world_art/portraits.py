"""Portraits: the same people as in people.py from close by, turned a little to the side, with shoulders and a face
with more in it. The hair and the extras are the same solids, so that everybody is recognised."""

import math

import numpy as np

from people import ACC, AC, AC2, CH, EY, H, HAIR, MO, S, T, T2, WH, cap0
from shapes import Model, bands, down, shift

SIDE = 96
## How many of our units the picture shows, and where the middle of the head is.
_UNITS, _LEFT, _TOP = 36, 18, 43.5
_HEAD = np.array([0, 26, 0.4])
_TILT, _LEVEL = 0.2, 0.98
## The colour of eyes, in place of the mug that portraits don't have.
IRIS = 13
## More than people on the map have, as these are seen from close by. The last one is the outline.
SHADES, LIGHTEST, OUTLINE = 16, 8, 15


def _body(m, outfit):
    """Shoulders and neck. y is 0 at the lower edge of the picture."""
    m.group()
    m.cap(S, (0, 9, -1.2), (0, 20, -0.6), 3.7, 3.5)
    for s in (-1, 1):
        m.ell(S, (s * 2.6, 12.6, 1.2), (4, 1.6, 3), k=1.5)
    m.group()
    m.ell(T, (0, 3, -0.8), (11, 9.6, 6.4), k=0.01)
    for s in (-1, 1):
        m.ell(T, (s * 10.2, 5, -1), (5.2, 6, 5), k=3)
        m.cap(T, (s * 3.8, 11.2, -1.6), (s * 9, 8.4, -1.2), 2.2, 3, k=2)
    if outfit == "tee":
        m.ell(T, (0, 14.4, 3.6), (4.5, 4, 5), cut=True)
        m.tor(T2, (0, 11.6, 0.8), 4.9, 0.75, pitch=22)
    elif outfit == "dress":
        m.ell(T, (0, 14, 4.2), (6.6, 6.4, 6), cut=True)
        for s in (-1, 1):
            m.cap(T2, (s * 6.4, 11, 2.6), (0, 7.2, 6.2), 0.7)
        m.ell(T2, (0, 7, 6.6), (1.1, 1.1, 0.8))
    elif outfit == "hoodie":
        m.tor(T, (0, 11.6, -1.4), 6.6, 3, pitch=16)
        for s in (-1, 1):
            m.cap(T2, (s * 2.4, 9.2, 6.6), (s * 2.8, 1.5, 7.4), 0.6)
            m.cap(AC2, (s * 2.8, 2.2, 7.4), (s * 2.85, 0.8, 7.4), 0.75)
    elif outfit == "sweater":
        m.tor(T, (0, 12.4, -0.2), 4.1, 1.7, pitch=12)
        for s in (-1, 1):
            m.cap(T2, (s * 13.6, 3.6, 2.6), (0, 4, 6), 1, 1.1)
    elif outfit == "blazer":
        m.ell(T2, (0, 4, 2.4), (5.2, 9.6, 4.6))
        for s in (-1, 1):
            m.cap(T2, (s * 3.3, 13, 2), (s * 1.5, 10.2, 4.8), 1.3, 1.1)
            m.cap(T, (s * 5.2, 12.2, 0.8), (s * 3.2, 1, 6.2), 1.7, 2.3)
        m.cap(AC2, (0, 10.4, 5.8), (0, 9.4, 6.2), 1.3, 1)
        m.cap(AC2, (0, 9, 6.2), (0, 0, 7), 0.9, 1.7)


def _face(m, c):
    m.group()
    m.ell(S, c, (10.3, 9.9, 9.6), k=0.01)
    m.ell(S, c + [0, -4.2, 1], (8.6, 6, 8.1), k=2.5)
    m.ell(S, c + [0, -8, 4], (3.4, 2.2, 3.4), k=3)
    for s in (-1, 1):
        m.ell(S, c + [s * 10.1, -1.8, -0.6], (1.9, 2.7, 1.6))
        m.ell(CH, c + [s * 10.9, -1.8, 0.5], (0.8, 1.5, 0.7))
    m.cap(S, c + [0, -1, 9.5], c + [0, -3, 10.2], 0.5, 1, k=1.2)
    for s in (-1, 1):
        e = c + [s * 4.3, -0.9, 8.3]
        m.ell(WH, e, (2.35, 2.55, 1.5), yaw=s * 20)
        m.ell(IRIS, e + [0.1, -0.1, 0.72], (1.6, 2.15, 1.1), yaw=s * 14)
        m.ell(EY, e + [0.1, 0, 1.2], (0.95, 1.35, 0.9), yaw=s * 14)
        m.ell(WH, e + [-0.55, 0.95, 2], (0.62, 0.72, 0.4))
        # The upper lid, with the lashes a little longer on the outside.
        lid = [(-2.3, 0.9, 0.75), (-1.2, 2.35, 1.25), (0.5, 2.6, 1.3), (1.9, 1.7, 0.75), (2.35, 1.1, 0.4)]
        lid = [e + [s * x, y, z] for x, y, z in lid]
        for a, b in zip(lid, lid[1:]):
            m.cap(EY, a, b, 0.5)
        m.cap(H, e + [-s * 1.9, 4.4, 1], e + [s * 0.6, 5.2, 0.8], 0.6, 0.65)
        m.cap(H, e + [s * 0.6, 5.2, 0.8], e + [s * 2.5, 4.3, -0.1], 0.65, 0.4)
        m.ell(CH, c + [s * 6.5, -4.3, 6.7], (1.9, 1.1, 1.1), yaw=s * 35)
    smile = [(-2.7, -5.1, 8.5), (-1.5, -5.9, 8.95), (0, -6.15, 9.1), (1.5, -5.9, 8.95), (2.7, -5.1, 8.5)]
    for a, b in zip(smile, smile[1:]):
        m.cap(MO, c + a, c + b, 0.42)


def _bun(m, c):
    """Lower than on the map, to fit in the picture."""
    cap0(m, c, 3)
    for s in (-1, 1):
        m.cap(H, c + [0, 9, 8], c + [s * 8.6, 3.8, 6], 2.5, 1.8, k=1.2)
    m.ell(H, c + [0, 13.2, -2.5], (5, 4.3, 5))
    m.tor(T2, c + [0, 10.9, -2], 3.4, 0.9)


def _scarf(m, c):
    m.group()
    m.ell(AC, c + [0, 0.7, -0.9], (12.6, 11.6, 11.4), k=0.01)
    m.ell(AC, c + [0, -9.5, -0.6], (9.6, 5.6, 8.2), k=3)
    m.ell(AC, c + [0, -0.8, 9.5], (8.2, 8.7, 8), cut=True)
    m.cap(AC, c + [-8, -8.6, 4.4], c + [5, -12.6, 7.4], 1.8, 2.4, k=1)
    m.cap(AC, c + [5, -12.6, 7.4], c + [10, -10.6, 2], 2.4, 1.6, k=1)


def _glasses(m, c):
    for s in (-1, 1):
        m.tor(AC2, c + [s * 4.4, -0.8, 11], 3.3, 0.5, pitch=90)
        m.cap(AC2, c + [s * 7.5, 0, 10.6], c + [s * 9.6, 0.2, 5], 0.45)
    m.cap(AC2, c + [-1.2, -0.3, 11.2], c + [1.2, -0.3, 11.2], 0.45)


def _headphones(m, c):
    m.group()
    m.tor(AC2, c + [0, -0.5, 0], 12.9, 1.1, pitch=90, k=0.01)
    m.box(AC2, c + [0, -15, 0], (40, 28, 10), 0.5, cut=True)
    for s in (-1, 1):
        m.cyl(AC, c + [s * 12, -1, 0], 4.6, 3.6, rd=1.3, roll=90)
        m.cyl(AC2, c + [s * 13.9, -1, 0], 3, 0.9, rd=0.4, roll=90)
    m.cap(AC2, c + [-12, -4, 2.5], c + [-9.5, -8, 8], 0.45).cap(AC2, c + [-9.5, -8, 8], c + [-5, -8.6, 10.4], 0.45)
    m.ell(AC2, c + [-4.6, -8.6, 10.6], (1.3, 0.95, 0.95))


def _cap(m, c):
    m.group()
    m.ell(AC, c + [0, 4.6, -0.6], (12.1, 10.4, 11.6), k=0.01)
    m.box(AC, c + [0, -5.8, 0], (40, 24, 40), 1, cut=True)
    m.cyl(AC, c + [0, 6.6, 9.6], 9.4, 1.3, 9.2, rd=0.6, pitch=14)
    m.cap(AC2, c + [-9.6, 7.1, 6.6], c + [0, 7.6, 11.6], 0.5).cap(AC2, c + [0, 7.6, 11.6], c + [9.6, 7.1, 6.6], 0.5)
    m.ell(AC2, c + [0, 14.9, -0.6], (1.5, 0.9, 1.5))


_HAIR = {**HAIR, "bun": _bun, "scarf": _scarf}
_ACC = {**ACC, "glasses": _glasses, "headphones": _headphones, "cap": _cap}


def build(outfit="tee", hair=None, acc=None):
    m = Model()
    m.push(yaw=-10)
    _body(m, outfit)
    m.pop()
    m.push(_HEAD - [0, 10, 0], yaw=-17, pitch=2, roll=-3)
    c = np.array([0, 10, 0.4])
    _face(m, c)
    if hair:
        _HAIR[hair](m, c)
    if acc:
        _ACC[acc](m, c)
    return m


def _shoot(**choice):
    zoom, samples = SIDE * 3 // _UNITS, 3
    return down(build(**choice).render(_UNITS, _UNITS, _LEFT, _TOP, zoom, _TILT, _LEVEL), samples)[0]


def _pixels(r):
    """A pixel is a material times 16 plus its shade, and 0 for nothing."""
    m = r[..., 0]
    shade = bands(r, LIGHTEST + 1, 0.2, 0.95)
    # Skin is softer, and a face is never in the dark.
    shade = np.where(m == S, np.maximum(bands(r, LIGHTEST + 1, -0.05, 0.9), 2), shade)
    # Hair has strands, which run down from the top of the head.
    around = np.arctan2(r[..., 2] - _HEAD[0], r[..., 4] + 3)
    strands = np.sin(around * 23) + np.sin(around * 41 + 1)
    shade = np.where(m == H, np.clip(shade + (strands > 1.1) - (strands < -1.1), 0, LIGHTEST), shade)
    for dark in (EY, MO):
        shade = np.where(m == dark, 4, shade)
    shade = np.where(m == IRIS, np.clip(shade, 3, 7), shade)
    shade = np.where(m == WH, np.maximum(shade, 6), shade)
    shade = np.where(m == CH, np.maximum(shade, 5), shade)
    return np.where(m >= 0, m * SHADES + shade, 0).astype(int)


def _outline(c, m):
    for dy, dx in ((-1, 0), (1, 0), (0, 1), (0, -1)):
        q = shift(m, dy, dx, -1)
        c = np.where((m < 0) & (c == 0) & (q >= 0), q * SHADES + OUTLINE, c)
    return c.astype(np.uint8)


def draw(job):
    """One layer: ("body", outfit), ("hair", style) or ("acc", extra). Hair and extras are what they add."""
    part, style = job
    if part == "body":
        r = _shoot(outfit=style)
        return _outline(_pixels(r), r[..., 0])
    r, bare = _shoot(**{part: style}), _shoot()
    of_part = [H, T2, AC] if part == "hair" else [AC, AC2]
    keep = np.isin(r[..., 0], of_part) & (
        (r[..., 5] - bare[..., 5] > 0.2) | (bare[..., 0] < 0) | (r[..., 0] != bare[..., 0]))
    c = np.where(keep, _pixels(r), 0)
    for dy, dx in ((-1, 0), (1, 0), (0, 1), (0, -1)):
        q = shift(np.where(keep, r[..., 0], -1), dy, dx, -1)
        c = np.where((r[..., 0] < 0) & (q >= 0) & (c == 0), q * SHADES + OUTLINE, c)
    return c.astype(np.uint8)
