"""World 2, China, as a game of 2014: brush and ink, almost nothing there, no display."""
import math
import random
import sys

import numpy as np

from common import H, W, bone, fbm, figure, limbs, mask_of, over, save, value_noise

rng = np.random.default_rng(11)
rnd = random.Random(11)
INK = np.array([34, 36, 40.0])
Y, X = np.mgrid[0:H, 0:W].astype(float)


def brushed(alpha, dry=.5, cell=(3, 26)):
    """Ink from a brush: the hairs leave the paper bare where the stroke ran dry."""
    hair = value_noise((H, W), cell, rng) * .7 + rng.random((H, W)) * .3
    return alpha * np.clip(1.25 - dry * 1.6 * (hair > .62) * hair, 0, 1)


def stroke(points, wide, taper=.8, wobble=.12):
    """One stroke along `points`, thick where the brush was pressed."""
    def draw(d, z):
        n = len(points)
        for i in range(n - 1):
            (x0, y0), (x1, y1) = points[i], points[i + 1]
            steps = max(2, int(math.hypot(x1 - x0, y1 - y0) / 1.5))
            for k in range(steps):
                t = k / steps
                u = (i + t) / (n - 1)
                r = wide * .5 * (1 - taper * u) * (1 + wobble * math.sin(u * 31 + x0))
                x, y = (x0 + (x1 - x0) * t) * z, (y0 + (y1 - y0) * t) * z
                d.ellipse((x - r * z, y - r * z, x + r * z, y + r * z), fill=255)
    return mask_of(draw)


def peak(cx, top, wide, seed, steep=2.6):
    """The outline of a stone pillar: y of its edge for every column."""
    r = random.Random(seed)
    x = np.arange(W)
    t = np.abs(x - cx) / wide
    y = top + (t ** steep) * 300 + 16 * t
    for f, a in ((.021, 11), (.057, 7), (.13, 4), (.31, 2)):
        y = y + a * np.sin(x * f + r.uniform(0, 6)) * np.clip(t * 2, .25, 1)
    return y


def mountain(pic, edge, dark, fade, wash):
    """Dark along the crest, vertical dry strokes down the face, gone in the mist below."""
    depth = Y - edge[None, :]
    inside = np.clip(depth + .5, 0, 1)
    face = np.exp(-np.clip(depth, 0, None) / fade)
    crest = np.exp(-np.clip(depth, 0, None) / 10) * inside
    lines = value_noise((H, W), (58, 5), rng) * value_noise((H, W), (90, 30), rng)
    rocks = np.clip((lines - .28) * 3.2, 0, 1) * face * inside
    soft = fbm((H, W), 120, rng, 3)
    pic = over(pic, (246, 241, 229), inside * np.clip(face * 1.8, 0, 1) * .85)
    pic = over(pic, wash, inside * face * (.25 + .5 * soft) * dark)
    pic = over(pic, INK, brushed(rocks * dark * .85, .4, (30, 3)))
    return over(pic, INK, brushed(np.clip(crest * 1.5, 0, 1) * dark, .5))


def pine(pic, x, y, size, lean, dark=1.0):
    trunk = [(x, y), (x + lean * size * .25, y - size * .3), (x + lean * size * .2, y - size * .6),
             (x + lean * size * .55, y - size)]
    pic = over(pic, INK, brushed(stroke(trunk, size * .09), .35) * dark)
    for k in range(6):
        t = .35 + k * .125
        bx, by = x + lean * size * (.2 + .3 * t), y - size * t
        side = 1 if k % 2 else -1
        reach = size * rnd.uniform(.3, .52) * (1.25 - t * .6)
        tip = (bx + side * reach, by - size * .05)
        pic = over(pic, INK, stroke([(bx, by), (bx + side * reach * .5, by + size * .03), tip],
                                    size * .035) * dark)

        def needles(d, z):
            for _ in range(int(reach * 2.4)):
                u = rnd.uniform(.25, 1.1)
                nx, ny = bx + side * reach * u, by - size * .02 + rnd.uniform(-3, 3)
                a = rnd.uniform(-2.9, -.25)
                q = size * rnd.uniform(.03, .075)
                d.line([(nx * z, ny * z), ((nx + q * math.cos(a)) * z, (ny + q * math.sin(a)) * z)],
                       fill=255, width=z)
        pic = over(pic, INK, mask_of(needles) * .85 * dark)
    return pic


def person(pic, j, size, robe, headless=False, hat=False, staff=False):
    """A handful of strokes: a robe, a head, one line of steel."""
    pic = over(pic, (90, 96, 104) if not staff else INK,
               mask_of(lambda d, z: d.line([tuple(v * z for v in j["hand_f"]),
                                            tuple(v * z for v in j["tip"])], fill=255, width=2 * z)))

    def body(d, z):
        for _, p, t in limbs(j):
            bone(d, [(a * z, b * z) for a, b in p], t * size * z * 1.05, 255)
        nx, ny = j["neck"]
        hx, hy = j["hip"]
        kx, ky = j["knee_b"]
        fx, fy = j["knee_f"]
        d.polygon([(v[0] * z, v[1] * z) for v in ((nx - size * .07, ny), (nx + size * .07, ny),
                  (fx + size * .07, fy + size * .1), (kx - size * .1, ky + size * .12))], fill=255)
    pic = over(pic, robe, mask_of(body, scale=3))
    if headless:
        return pic
    hx, hy = j["head"]
    r = size * .075

    def head(d, z):
        d.ellipse(((hx - r) * z, (hy - r) * z, (hx + r) * z, (hy + r) * z), fill=255)
        if hat:
            d.polygon([((hx - r * 2.8) * z, (hy - r * .1) * z), (hx * z, (hy - r * 1.9) * z),
                       ((hx + r * 2.8) * z, (hy - r * .1) * z)], fill=255)
    return over(pic, INK, mask_of(head, scale=3))


def main(out):
    fibre = fbm((H, W), (2, 40), rng, 2) * .5 + fbm((H, W), 180, rng, 4) * .5
    pic = np.ones((H, W, 3)) * (243, 237, 223) + (fibre[..., None] - .5) * (16, 18, 24)

    # Behind everything a pale disc: bare paper, the wash left round it.
    ring = np.hypot(X - 905, Y - 168)
    pic = over(pic, (214, 210, 200), np.exp(-np.clip(ring - 62, 0, None) / 60) * (ring > 62) * .5)

    for cx, top, wide, seed in ((250, 210, 60, 1), (365, 262, 46, 2), (620, 235, 70, 3),
                                (1090, 215, 74, 4), (1210, 270, 60, 5)):
        pic = mountain(pic, peak(cx, top, wide, seed), .30, 70, (176, 182, 184))
    for cx, top, wide, seed in ((150, 262, 92, 6), (1165, 300, 96, 7), (505, 372, 60, 8)):
        pic = mountain(pic, peak(cx, top, wide, seed), .58, 105, (132, 140, 144))
    mist = fbm((H, W), (46, 330), rng, 5)
    band = np.exp(-((Y - 440) / 100) ** 2)
    pic = over(pic, (246, 241, 230), np.clip(band * (mist * 2.6 - .45), 0, 1))

    # The two cliffs, and the bridge between them.
    left = np.where(np.arange(W) < 405, 0, 900.0)
    x = np.arange(W)
    rough = 5 * np.sin(x * .045) + 3 * np.sin(x * .17 + 1) + 2 * np.sin(x * .41)
    left = 452 + rough * .5 + np.clip(x - 372, 0, None) ** 1.75 * .35
    right = 470 + rough * .5 + np.clip(930 - x, 0, None) ** 1.75 * .35
    for edge in (left, right):
        pic = over(pic, (241, 235, 221), np.clip(Y - edge[None, :], 0, 1))
        pic = mountain(pic, edge, 1.0, 150, (104, 112, 116))
    pic = over(pic, (246, 241, 230), np.clip((Y - 560) / 150, 0, 1) * np.clip(mist * 1.5 + .1, 0, 1))

    def sag(px, low):
        t = (px - 380) / (930 - 380)
        return 452 + (470 - 452) * t + low * 4 * t * (1 - t)

    def ropes(d, z):
        for lift in (0, -46):
            pts = [(px * z, (sag(px, 42) + lift) * z) for px in range(376, 935, 6)]
            d.line(pts, fill=255, width=int(2.2 * z))
        for px in range(380, 932, 34):
            d.line([(px * z, (sag(px, 42) - 46) * z), (px * z, sag(px, 42) * z)], fill=200, width=z)
    pic = over(pic, INK, mask_of(ropes) * .9)

    def planks(d, z):
        for i, px in enumerate(range(382, 930, 11)):
            if i in (14, 15, 16, 33, 40, 41):
                continue
            y = sag(px, 42)
            d.line([((px - 4) * z, (y + rnd.uniform(-1, 1)) * z), ((px + 4) * z, (y + 1) * z)],
                   fill=255, width=int(4.5 * z))
        for px, py, a in ((548, 560, .5), (562, 618, 1.2), (786, 640, -.6)):
            d.line([((px - 5 * math.cos(a)) * z, (py - 5 * math.sin(a)) * z),
                    ((px + 5 * math.cos(a)) * z, (py + 5 * math.sin(a)) * z)], fill=230, width=4 * z)
    pic = over(pic, INK, mask_of(planks))

    pic = pine(pic, 338, 456, 150, 1)
    pic = pine(pic, 1010, 474, 92, -1, .9)
    pic = pine(pic, 214, 452, 78, -1, .55)

    # A cut, and what the wind does with it: the only strong colour in the world.
    ax, ay = 672, sag(672, 42) - 2
    person_a = figure("lunge", (ax - 40, ay), 66)
    person_b = figure("hurt", (ax + 42, ay), 66, -1)
    pic = person(pic, person_a, 66, (58, 62, 68))
    pic = person(pic, person_b, 66, (120, 124, 124), hat=True, staff=True)
    nx, ny = person_b["neck"]
    red = np.zeros((H, W))
    for k in range(9):
        up, far = rnd.uniform(18, 92), rnd.uniform(120, 330)
        pts = [(nx + far * t + 8 * math.sin(t * 5 + k), ny + 8 - up * math.sin(t * 2.1) + 16 * t * t)
               for t in np.linspace(0, 1, 14)]
        red = np.maximum(red, stroke(pts, rnd.uniform(5, 15), .97, .35) * rnd.uniform(.7, 1))

    def spots(d, z):
        for _ in range(130):
            t = rnd.random() ** .7
            x0, y0 = nx + 390 * t, ny - 78 * math.sin(t * 2.2) + rnd.gauss(0, 22) * (.3 + t)
            q = rnd.uniform(.6, 3.6) * (1.2 - t * .6)
            d.ellipse(((x0 - q * 1.5) * z, (y0 - q) * z, (x0 + q * 1.5) * z, (y0 + q) * z), fill=255)
    red = np.maximum(brushed(red, .45, (3, 30)), mask_of(spots))
    pic = over(pic, (186, 14, 22), red)

    # His head, hat and all, on the way down.
    def lost(d, z):
        q, fx, fy = 5, 838, 556
        d.ellipse(((fx - q) * z, (fy - q) * z, (fx + q) * z, (fy + q) * z), fill=255)
        d.polygon([((fx - 15) * z, (fy - 1) * z), ((fx + 3) * z, (fy - 11) * z),
                   ((fx + 12) * z, (fy + 3) * z)], fill=255)
    pic = over(pic, INK, mask_of(lost))

    # Birds that have heard it, and the wind, seen coming as bent grass and leaves.
    def birds(d, z):
        for k in range(7):
            bx, by, q = 520 + k * 27 + 14 * math.sin(k * 2.1), 128 - k * 9 + 12 * math.sin(k), 6 + k % 3
            d.line([((bx - q) * z, (by - q * .5) * z), (bx * z, by * z), ((bx + q) * z, (by - q * .6) * z)],
                   fill=255, width=int(1.6 * z))
        for k in range(150):
            gx = rnd.choice((rnd.uniform(10, 372), rnd.uniform(940, 1270)))
            gy = 451 if gx < 400 else 470
            q = rnd.uniform(6, 15)
            d.line([(gx * z, (gy + 2) * z), ((gx + q * .5) * z, (gy - q * .8) * z),
                    ((gx + q * 1.3) * z, (gy - q) * z)], fill=230, width=z)
    pic = over(pic, INK, mask_of(birds) * .85)
    save(pic + rng.normal(0, 1.6, (H, W, 1)), out)


main(sys.argv[1])
