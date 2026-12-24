"""Draft 8, Four Counts: a stage put together from circle, square and triangle.

Lithograph inks on yellow stock, no outline, no shade and no perspective. Depth is what
covers what, and two inks that overlap make a third. Every shape stands on the grid, or at
forty-five degrees to it, or is about to: on the fourth count they turn."""
import math
import sys

import numpy as np

from common import H, W, fbm, save, value_noise
from draft_kit import around, fill, rgb, shrink, skeleton

S = 3
SIZE = (H * S, W * S)
rng = np.random.default_rng(19)
Y, X = np.mgrid[0:H * S, 0:W * S].astype(np.float32) / S
INK, RED, BLUE, CREAM, STOCK = "18171b", "d7301c", "1d4c9f", "f5ebd3", "f3b51b"
tooth = np.clip(value_noise(SIZE, 1.6, rng) * .6 + fbm(SIZE, 4, rng, 3) * .6, 0, 1)
roll = fbm(SIZE, (40, 420), rng, 4)
out = np.ones(SIZE + (3,)) * rgb(STOCK)
out *= (1 + .035 * (fbm(SIZE, (5, 16), rng, 3) - .5))[..., None]


def disc(c, r):
    return np.hypot(X - c[0], Y - c[1]) < r


def poly(points):
    return fill([points], S)


def tri(a, b, c):
    return poly([a, b, c])


def beam(a, b, w):
    """The corners of a straight bar `w` wide."""
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.hypot(*(b - a))
    n = np.array((-d[1], d[0])) * w / 2
    return [a + n, b + n, b - n, a - n]


def bar(a, b, w):
    return poly(beam(a, b, w))


def box(x0, y0, x1, y1):
    return (X >= x0) & (X < x1) & (Y >= y0) & (Y < y1)


def half(c, r, turn):
    """Half a disc whose flat side faces `turn` degrees (0 right, 90 down)."""
    t = math.radians(turn)
    return disc(c, r) & ((X - c[0]) * math.cos(t) + (Y - c[1]) * math.sin(t) < 0)


def ink(mask, colour, over=False, off=(0, 0)):
    """One stone, one colour. `over` lets what is under it show, as thin ink does."""
    at = around(mask, 6)
    m = np.roll(np.roll(mask[at], int(off[1] * S), 0), int(off[0] * S), 1).astype(float)
    a = m * (.955 + .045 * roll[at]) * (1 - .55 * (tooth[at] > .80))
    c = rgb(colour)
    if over:
        c = c * (.10 + .90 * out[at] / 255)
    out[at] += (c - out[at]) * a[..., None]


def dashed(points, w, colour, on=11, gap=8):
    p = np.asarray(points, float)
    d = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
    m = []
    for s in np.arange(0, d[-1], on + gap):
        q = [(np.interp(t, d, p[:, 0]), np.interp(t, d, p[:, 1])) for t in np.linspace(s, min(s + on, d[-1]), 4)]
        m += [beam(a, b, w) for a, b in zip(q, q[1:]) if a != b]
    ink(fill(m, S), colour)


def arc(c, r, a0, a1, n=60):
    t = np.radians(np.linspace(a0, a1, n))
    return np.stack([c[0] + r * np.cos(t), c[1] + r * np.sin(t)], 1)


def solid_arc(c, r, a0, a1, w, colour):
    p = arc(c, r, a0, a1)
    ink(fill([beam(a, b, w) for a, b in zip(p, p[1:])], S), colour)


FLOOR = 588
HUB = (610, FLOOR)

# --- the great shapes, far bigger than the people ---
ink(disc((640, 318), 262), CREAM)
ink(disc((640, 318), 262) & (np.abs(np.hypot(X - 640, Y - 318) - 232) < 3), INK)
ink(poly([(-10, 452), (-10, 330), (620, -300), (742, -300)]), BLUE, True)
ink(bar((-20, 492), (780, -308), 10), INK)
ink(bar((-20, 526), (780, -274), 4), INK)
ink(disc((210, 196), 118), RED, False, (.6, .5))
ink(disc((210, 196), 72), STOCK)
ink(disc((210, 196), 40), INK)
for i in range(7):
    ink(box(1096 + i * 26, 0, 1096 + i * 26 + (13 - i * 1.4), FLOOR), INK)
ink(disc((1048, 176), 128), INK, False)
ink(half((1048, 176), 92, 135), RED)
ink(half((1048, 176), 92, 315), CREAM)
ink(disc((1048, 176), 10), INK)

# --- what holds and what turns ---
ink(box(-5, FLOOR, 424, FLOOR + 30), INK)
ink(box(-5, FLOOR + 40, 424, FLOOR + 50), RED)
for i in range(8):
    ink(box(20 + i * 52, FLOOR + 60, 46 + i * 52, 730), INK)
ink(box(800, FLOOR, 1290, FLOOR + 30), INK)
ink(box(800, FLOOR + 40, 1290, FLOOR + 50), BLUE)
for i in range(4):
    x = 826 + i * 118
    ink(tri((x, FLOOR + 60), (x + 100, FLOOR + 60), (x + 50, 740)), INK)
# The half disc carries now; the broken line is where it stands after the next count.
ink(half(HUB, 160, 270), RED, False, (.6, .4))
ink(half(HUB, 118, 270), "f0702a")
ink(half(HUB, 74, 270), CREAM)
dashed(arc(HUB, 160, -90, 0, 40), 4, INK)
dashed([(HUB[0], FLOOR - 160), (HUB[0], FLOOR)], 4, INK)
ink(disc(HUB, 13), INK)
ink(disc(HUB, 5), CREAM)
solid_arc(HUB, 184, 30, 72, 6, INK)
e = arc(HUB, 184, 30, 72)[0]
ink(tri((e[0] + 9, e[1] - 20), (e[0] - 15, e[1] + 1), (e[0] + 14, e[1] + 10)), INK)

# A step of a quarter disc, and one of a square, on their own pins.
Q = (300, 430)
ink(disc(Q, 92) & (X < Q[0]) & (Y > Q[1]), BLUE)
ink(disc(Q, 92) & (X < Q[0]) & (Y > Q[1]) & (np.hypot(X - Q[0], Y - Q[1]) < 46), CREAM)
ink(box(Q[0] - 92, Q[1] - 8, Q[0], Q[1]), INK)
ink(disc(Q, 9), INK)
solid_arc(Q, 108, 98, 128, 5, INK)
e = arc(Q, 108, 98, 128)[-1]
ink(tri((e[0] - 9, e[1] - 12), (e[0] + 13, e[1] - 1), (e[0] - 3, e[1] + 14)), INK)

# --- the counts: three gone, the fourth to come ---
for i in range(4):
    c = (736 + i * 48, 40)
    if i < 3:
        ink(disc(c, 15), INK)
    else:
        ink(disc(c, 15) & ~disc(c, 10.5), INK)


# --- the people: the same three shapes ---
def person(pose, at, size, face, main, second, skin, helmet):
    p = skeleton(pose)

    def j(k):
        return np.array((at[0] + face * p[k][0] * size, at[1] - p[k][1] * size))
    u = size / 300
    hip, neck, sh, head = j("hip"), j("neck"), j("shoulder"), j("head")
    t = math.radians(p["blade"])
    way = np.array((face * math.cos(t), -math.sin(t)))
    nn = np.array((-way[1], way[0]))

    def limb(a, b, w0, w1, colour):
        d = (b - a) / np.hypot(*(b - a))
        n = np.array((-d[1], d[0]))
        ink(poly([a + n * w0 * u, b + n * w1 * u, b - n * w1 * u, a - n * w0 * u]) | disc(a, w0 * u) | disc(b, w1 * u), colour)

    limb(sh, j("elbow_b"), 13, 9, second)
    limb(j("elbow_b"), j("hand_b"), 9, 7, second)
    ink(disc(j("hand_b"), 9.5 * u), skin)
    for s, c in (("b", second), ("f", main)):
        k, f = j("knee_" + s), j("foot_" + s)
        limb(hip, k, 18, 12, c)
        limb(k, f, 12, 7, c)
        heel = f + np.array((-face * 10 * u, 9 * u))
        ink(tri(heel, heel + (face * 46 * u, 0), heel + (face * 6 * u, -24 * u)), INK if main != INK else BLUE)
    d = (neck - hip) / np.hypot(*(neck - hip))
    n = np.array((-d[1], d[0]))
    ink(poly([neck + n * 27 * u - d * 8 * u, neck - n * 27 * u - d * 8 * u, hip - n * 15 * u, hip + n * 15 * u]), main)
    ink(tri(hip + d * 26 * u, j("knee_f") * .62 + hip * .38 + (face * 6 * u, 8 * u), j("knee_b") * .62 + hip * .38 + (-face * 14 * u, 8 * u)), second)
    ink(poly([hip + d * 26 * u + n * 17 * u, hip + d * 26 * u - n * 17 * u, hip + d * 16 * u - n * 17 * u, hip + d * 16 * u + n * 17 * u]), STOCK if main == RED else RED)
    limb(neck - d * 6 * u, head, 8, 8, skin)
    ink(disc(head, 19.5 * u), skin)
    if helmet:
        ink(disc(head, 21 * u) & (Y < head[1] - 1 * u), INK)
        ink(tri(head + (-26 * u, 0), head + (26 * u, 0), head + (0, -46 * u)), INK)
        ink(box(head[0] - 12 * u + face * 9 * u, head[1] + 3 * u, head[0] + 9 * u + face * 9 * u, head[1] + 7 * u) & disc(head, 19.5 * u), INK)
    else:
        ink(disc(head, 20.5 * u) & ((X - head[0]) * face * .8 - (head[1] - Y) * .6 < -2 * u), INK)
        ink(disc(head + (face * 9 * u, -1 * u), 2.7 * u), INK)
    hand = j("hand_f")
    a, tip = hand + way * 12 * u, hand + way * .66 * size
    for grow, c in ((3.2, INK), (0, CREAM)):  # a blade is seen on every ground
        ink(poly([a + nn * (6.5 + grow) * u - way * grow, tip + way * grow * 3.2, a - nn * (6.5 + grow) * u - way * grow]), c)
    ink(bar(hand + way * 9 * u + nn * 24 * u, hand + way * 9 * u - nn * 24 * u, 7 * u), INK if main == RED else RED)
    ink(bar(hand - way * 22 * u, hand + way * 9 * u, 7 * u), INK if main == RED else RED)
    limb(sh, j("elbow_f"), 14, 10, main)
    limb(j("elbow_f"), hand, 10, 7.5, main)
    ink(disc(hand, 10 * u), skin)


person("parry", (902, FLOOR), 318, -1, INK, BLUE, CREAM, True)
person("cut", (560, FLOOR), 318, 1, RED, "96201a", "eba678", False)

# The stone wears, the sheet has been handled, and black prints a little shiny.
out *= (1 - .05 * np.clip(np.hypot((X - W / 2) / W, (Y - H / 2) / H) * 2 - .55, 0, 1))[..., None]
save(shrink(out, S), sys.argv[1])
