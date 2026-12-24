"""Draft 5, the Tapestry: wool on linen, stitch by stitch.

There are two stitches. Outlines are stem stitch, short and slanting, each beginning beside
the middle of the last. Areas are laid: threads side by side across the whole shape, held down
by a few threads across them. Light comes from the left and does nothing but show the wool."""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw

from common import H, W, fbm, value_noise
from draft_kit import around, blur, fighter, fill, limb, rgb, save_small, shrink, smooth, turn

S = 3
SIZE = (H * S, W * S)
rng = np.random.default_rng(1077)
Y, X = np.mgrid[0:H * S, 0:W * S].astype(np.float32) / S

# --- linen: over one, under one, no thread quite as thick as the next ---
P = 3.1
wob_x = (value_noise(SIZE, (200, 5), rng) - .5) * 2.0
wob_y = (value_noise(SIZE, (5, 200), rng) - .5) * 2.0
u, v = (X + wob_x) / P, (Y + wob_y) / P
warp, weft = np.abs(np.sin(math.pi * u)), np.abs(np.sin(math.pi * v))
top = (np.floor(u) + np.floor(v)) % 2 == 0
weave = np.where(top, warp ** .6 * (.72 + .28 * weft), weft ** .6 * (.72 + .28 * warp))
slub = value_noise(SIZE, (3, 130), rng) * .5 + value_noise(SIZE, (130, 3), rng) * .5
age = fbm(SIZE, 260, rng, 4)
LINEN = rgb("d9c7a0")
out = LINEN * ((.70 + .32 * weave) * (.90 + .20 * slub) * (.91 + .18 * age))[..., None]
for _ in range(9):  # stains, very old
    c, r = (rng.uniform(0, W), rng.uniform(0, H)), rng.uniform(30, 90)
    d = np.hypot(X - c[0], Y - c[1]) / r + (age - .5) * 2
    out *= (1 - .06 * np.clip(1.2 - d, 0, 1))[..., None]
worked = np.zeros(SIZE, bool)
twist = value_noise(SIZE, 3, rng)
tone_noise = fbm(SIZE, 40, rng, 3)


def laid(mask, colour, angle=0.0, gap=4.0, couch=21, shadow=True):
    """Fill `mask` with wool lying at `angle`, couched every `couch` pixels."""
    if not mask.any():
        return
    box = around(mask, 14)
    m, x, y = mask[box], X[box], Y[box]
    if shadow:
        lift = blur(np.roll(np.roll(m, 5, 0), 4, 1).astype(float), 4)
        out[box] *= (1 - .42 * lift * ~m)[..., None]
    a = math.radians(angle)
    along = x * math.cos(a) + y * math.sin(a)
    across = -x * math.sin(a) + y * math.cos(a) + 1.1 * np.sin(along * .031 + x * .01) + (tone_noise[box] - .5) * 3
    n = np.floor(across / gap)
    s = across / gap - n
    round_ = np.sqrt(np.clip(1 - (2 * s - 1) ** 2, 0, 1))
    dye = np.random.default_rng(3).uniform(.86, 1.12, 4001)[(n.astype(int) * 7) % 4001]
    ply = .5 + .5 * np.sin(along * 1.9 + s * 3.2 + n * 1.3)
    light = .50 + .52 * round_ - .10 * (s - .35) + .10 * ply * round_ + .10 * (twist[box] - .5)
    wool = np.asarray(colour)[None, None] * (light * dye * (.90 + .20 * tone_noise[box]))[..., None]
    if couch:  # threads across, and a small stitch over each
        k = along / couch
        c = np.abs(k - np.round(k)) * couch
        over = c < 1.7
        tie = np.sqrt(np.clip(1 - (c / 1.9) ** 2, 0, 1))
        wool = np.where(over[..., None], np.asarray(colour) * (.62 + .50 * tie)[..., None] * (.94 + .12 * twist[box])[..., None], wool)
        wool *= (1 - .30 * ((c > 1.7) & (c < 2.9)))[..., None]
    rim = blur(m.astype(float), 3)
    wool *= (.55 + .47 * np.clip(rim * 2 - .9, 0, 1))[..., None]
    out[box] = np.where(m[..., None], np.clip(wool, 0, 255), out[box])
    worked[box] |= m


def stem(points, colour, width=4.2, step=6.4, closed=False, fade=None):
    """Stem stitch along a line: short slanting stitches, one beside the next."""
    p = np.asarray(points, float)
    if closed:
        p = np.vstack([p, p[:1]])
    d = np.hypot(*np.diff(p, axis=0).T)
    way = np.concatenate([[0], np.cumsum(d)])
    if way[-1] < 2:
        return
    marks = np.arange(0, way[-1], step)
    xs, ys = np.interp(marks, way, p[:, 0]), np.interp(marks, way, p[:, 1])
    ahead = np.minimum(marks + 1, way[-1])
    tx, ty = np.interp(ahead, way, p[:, 0]) - np.interp(np.maximum(ahead - 2, 0), way, p[:, 0]), \
        np.interp(ahead, way, p[:, 1]) - np.interp(np.maximum(ahead - 2, 0), way, p[:, 1])
    x0, y0 = int(max(0, xs.min() - 14)) * S, int(max(0, ys.min() - 14)) * S
    x1, y1 = int(min(W, xs.max() + 14)) * S, int(min(H, ys.max() + 14)) * S
    if x1 <= x0 or y1 <= y0:
        return
    pic = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
    g = ImageDraw.Draw(pic)
    cast = Image.new("L", pic.size, 0)
    gc = ImageDraw.Draw(cast)
    for i, (x, y, a, b) in enumerate(zip(xs, ys, tx, ty)):
        n = math.hypot(a, b) + 1e-9
        a, b = a / n, b / n
        c, s = math.cos(.30), math.sin(.30)
        a, b = a * c - b * s, a * s + b * c
        half = step * .86
        q = limb((x - a * half, y - b * half), (x + a * half, y + b * half), width * .30, width * .30, width * .22, .5)
        k = rng.uniform(.84, 1.10)
        poly = [((px * S - x0), (py * S - y0)) for px, py in q]
        gc.polygon([(px + 5, py + 6) for px, py in poly], fill=130)
        g.polygon(poly, fill=tuple(int(v * k * .58) for v in colour) + (255,))
        for off, bright, r in ((-.02, .92, .30), (-.14, 1.12, .15)):
            nx, ny = -b * width * off, a * width * off
            if ny > 0:
                nx, ny = -nx, -ny
            q = limb((x - a * half * .8 + nx, y - b * half * .8 + ny), (x + a * half * .8 + nx, y + b * half * .8 + ny),
                     width * r * .7, width * r * .7, width * r * .3, .5)
            g.polygon([((px * S - x0), (py * S - y0)) for px, py in q],
                      fill=tuple(int(min(255, v * k * bright)) for v in colour) + (255,))
    box = (slice(y0, y1), slice(x0, x1))
    sh = blur(np.asarray(cast, float) / 255, 3)
    out[box] *= (1 - .55 * sh)[..., None]
    q = np.asarray(pic, float)
    al = q[..., 3:] / 255
    out[box] = out[box] * (1 - al) + q[..., :3] * (.95 + .1 * twist[box])[..., None] * al
    worked[box] |= q[..., 3] > 0


MADDER, RUST, OCHRE, WOAD, NAVY = rgb("b8352a"), rgb("a4532c"), rgb("d29a35"), rgb("3f6c8c"), rgb("22364d")
SAGE, MOSS, CREAM, STEEL, SKIN = rgb("7d9160"), rgb("41593a"), rgb("ece0bf"), rgb("9fb0b5"), rgb("e6c79c")
BROWN = rgb("4c3022")


def patch(polys, colour, angle=0, line=NAVY, width=3.8, **more):
    laid(fill(polys, S), colour, angle, **more)
    if line is not None:
        for q in polys:
            stem(q, line, width, closed=True)


# --- the borders: beasts between slanting bars ---
def beast(at, size, face, colour, kind):
    """A long-necked creature that looks back over its shoulder, or a bird."""
    def put(q):
        q = np.asarray(q, float)
        return np.stack([at[0] + face * q[:, 0] * size, at[1] - q[:, 1] * size], 1)
    if kind == 0:
        body = smooth([(-.55, .30), (-.40, .52), (0, .50), (.32, .56), (.44, .86), (.30, .98), (.06, .90), (.04, .82),
                       (.26, .80), (.24, .68), (.10, .34), (.34, .22), (.40, 0), (.30, 0), (.22, .16), (-.04, .22),
                       (-.26, .20), (-.30, 0), (-.40, 0), (-.40, .20), (-.52, .10)], 4)
        tail = smooth([(-.52, .30), (-.80, .44), (-.66, .78), (-.88, .92)], 6, False)
    else:
        body = smooth([(-.70, .42), (-.30, .52), (.02, .72), (.12, .94), (.28, .98), (.34, .88), (.52, .82), (.32, .78),
                       (.30, .50), (.12, .24), (-.18, .22)], 4)
        tail = smooth([(-.10, .22), (-.06, .04), (.08, .0)], 4, False)
    patch([put(body)], colour, 20 * face, NAVY, 2.8, gap=3.4, couch=14)
    stem(put(tail), NAVY if kind else colour, 3.0)
    e = put([(.12, .885)] if kind == 0 else [(.24, .90)])[0]
    stem([e - (1.5, 0), e + (1.5, 0)], NAVY, 2.6, 3)


for y0, y1 in ((22, 92), (H - 88, H - 20)):
    for y in (y0, y1):
        stem([(x, y + 1.2 * math.sin(x * .02)) for x in np.arange(14, W - 12, 8)], MADDER if y in (y1, H - 88) else WOAD, 4.4)
    for i, x in enumerate(np.arange(16, W, 124)):
        lean = 26
        stem([(x, y1 - 5), (x + lean, y0 + 5)], OCHRE, 4)
        stem([(x + 9, y1 - 5), (x + 9 + lean, y0 + 5)], SAGE, 4)
        if x + 124 < W + 20 and not (y0 > 99 and i in (5, 6, 7)):  # the needle is at work there
            beast((x + 78, y1 - 10), 56, 1 if i % 2 else -1, (OCHRE, WOAD, MADDER, SAGE, RUST)[(i * 2 + (y0 > 99)) % 5],
                  (i + (y0 > 99)) % 2)

# --- far things first: a keep on its mound, a tree that ties itself in knots ---
G = 548


def mound(x0, x1, y, h, tones):
    for i, c in enumerate(tones):
        k = i / len(tones)
        xs = np.linspace(x0, x1, 40)
        s = np.sin(np.linspace(0, math.pi, 40))
        hi, lo = y - h * s * (1 - k), y - h * s * (1 - k - 1 / len(tones))
        patch([np.vstack([np.stack([xs, hi], 1), np.stack([xs, lo], 1)[::-1]])], c, 4 - 8 * k)


mound(884, 1224, G, 66, (SAGE, OCHRE, WOAD))


def bricks(x0, y0, x1, y1, c, lines):
    patch([[(x0, y0), (x1, y0), (x1, y1), (x0, y1)]], c, 90)
    for i, y in enumerate(np.arange(y0 + 17, y1 - 6, 17)):
        stem([(x0 + 3, y), (x1 - 3, y)], lines, 2.6)
        for x in np.arange(x0 + 12 + 13 * (i % 2), x1 - 4, 26):
            stem([(x, y - 15), (x, y - 2)], lines, 2.4)


bricks(988, 268, 1112, 484, CREAM, RUST)
patch([[(1034, 484), (1034, 424), (1050, 404), (1066, 424), (1066, 484)]], NAVY, 90)
patch([[(1040, 352), (1040, 322), (1050, 310), (1060, 322), (1060, 352)]], NAVY, 90)
for x in (980, 1014, 1048, 1082):
    patch([[(x, 268), (x, 236), (x + 24, 236), (x + 24, 268)]], OCHRE, 0)
patch([smooth([(1050, 236), (1050, 176)], 2, False).tolist() + [(1053, 176), (1053, 236)]], BROWN, 90, None)
patch([smooth([(1053, 178), (1088, 172), (1120, 184), (1152, 176), (1140, 196), (1154, 214), (1118, 212), (1086, 202), (1053, 208)], 5)],
      MADDER, 6)


def rope_tree(x, base, top, tones):
    """Two stems wound round one another, with leaves like open hands."""
    t = np.linspace(0, 1, 40)
    for side, c in ((1, tones[0]), (-1, tones[1])):
        for a, b in ((0, 13), (13, 27), (27, 40)):
            mid = np.stack([x + side * 17 * np.sin(t * math.pi * 3) * (1 - .3 * t), base + (top - base) * t], 1)[a:b + 1]
            d = np.gradient(mid, axis=0)
            nn = np.stack([-d[:, 1], d[:, 0]], 1) / np.hypot(d[:, 0], d[:, 1])[:, None] * 7.5
            if (a // 13 + (side > 0)) % 2:
                patch([np.vstack([mid + nn, (mid - nn)[::-1]])], c, 88)
    for side, c in ((1, tones[0]), (-1, tones[1])):
        mid = np.stack([x + side * 17 * np.sin(t * math.pi * 3) * (1 - .3 * t), base + (top - base) * t], 1)
        d = np.gradient(mid, axis=0)
        nn = np.stack([-d[:, 1], d[:, 0]], 1) / np.hypot(d[:, 0], d[:, 1])[:, None] * 7.5
        for a in ((13, 27) if side > 0 else (0, 13)):
            seg = slice(a, a + 14)
            patch([np.vstack([(mid + nn)[seg], (mid - nn)[seg][::-1]])], c, 88)
    for i, (dx, dy, ang) in enumerate(((-96, 34, 200), (-70, -34, 235), (0, -66, 270), (70, -34, 305), (96, 34, 340))):
        c = np.array((x + dx * .52, top + dy * .7))
        stem(smooth([(x, top + 12), (x + dx * .25, top + dy * .2), c], 5, False), BROWN, 5.4)
        for k, spread in enumerate((-42, 0, 42)):
            leafy = smooth([(0, 0), (.35, .17), (.8, .13), (1.05, 0), (.8, -.13), (.35, -.17)], 4) * (62 if not spread else 48)
            patch([turn(leafy, c, ang + spread)], (tones[2], tones[3], OCHRE)[(i + k) % 3], ang + spread, NAVY, 3.0, gap=3.6, couch=15)


rope_tree(140, G, 292, (RUST, WOAD, SAGE, MOSS))

# --- the words over it: the cloth tells what has been done so far ---
GLYPH = {
    "H": [[(0, 0), (0, 1)], [(.6, 0), (.6, 1)], [(0, .5), (.6, .5)]],
    "E": [[(.55, 0), (0, 0), (0, 1), (.55, 1)], [(0, .5), (.42, .5)]],
    "R": [[(0, 1), (0, 0), (.45, .04), (.55, .25), (.42, .47), (0, .5)], [(.25, .5), (.6, 1)]],
    "T": [[(0, 0), (.7, 0)], [(.35, 0), (.35, 1)]],
    "P": [[(0, 1), (0, 0), (.45, .04), (.57, .27), (.42, .5), (0, .54)]],
    "I": [[(.1, 0), (.1, 1)]],
    "N": [[(0, 1), (0, 0), (.6, 1), (.6, 0)]],
    "C": [[(.6, .12), (.35, 0), (.08, .2), (0, .5), (.08, .8), (.35, 1), (.6, .88)]],
    "O": [[(.33, 0), (.06, .2), (0, .5), (.06, .8), (.33, 1), (.6, .8), (.66, .5), (.6, .2), (.33, 0)]],
    "S": [[(.52, .1), (.28, 0), (.05, .16), (.12, .4), (.45, .58), (.52, .84), (.27, 1), (0, .9)]],
    "V": [[(0, 0), (.33, 1), (.66, 0)]],
    "D": [[(0, 0), (0, 1), (.35, .95), (.6, .7), (.62, .35), (.38, .05), (0, 0)]],
    "G": [[(.6, .12), (.35, 0), (.08, .2), (0, .5), (.08, .8), (.35, 1), (.6, .86), (.6, .55), (.38, .55)]],
    "B": [[(0, 0), (0, 1), (.42, .96), (.56, .74), (.4, .5), (0, .48)], [(.4, .5), (.5, .25), (.38, .03), (0, 0)]],
    "A": [[(0, 1), (.33, 0), (.66, 1)], [(.14, .62), (.52, .62)]],
}


def words(x, y, size, line, colour):
    for ch in line:
        if ch == " ":
            x += size * .34
            stem([(x - size * .10, y + size * .36), (x - size * .10 + 2, y + size * .36)], MADDER, 3.4, 3)
            stem([(x - size * .10, y + size * .70), (x - size * .10 + 2, y + size * .70)], MADDER, 3.4, 3)
            x += size * .22
            continue
        for s in GLYPH[ch]:
            stem([(x + a * size, y + b * size) for a, b in s], colour, 4.0, 5.6)
        x += size * (max(a for s in GLYPH[ch] for a, _ in s) + .26)


words(262, 124, 29, "HERE THE PRINCE", NAVY)
words(706, 124, 29, "CROSSES", NAVY)

# --- the ground, and the row somebody has cut ---
EDGE, HOLE0, HOLE1 = 548, 700, 846


def ground(x0, x1, tones, seed):
    r = np.random.default_rng(seed)
    for i, (y, h, c) in enumerate(((EDGE, 17, tones[0]), (EDGE + 17, 24, tones[1]), (EDGE + 41, 26, tones[2]))):
        xs = np.linspace(x0, x1, 30)
        a = y + 2.2 * np.sin(xs * .045 + i * 2) * (i > 0)
        b = y + h + 2.2 * np.sin(xs * .045 + (i + 1) * 2) * (i < 2)
        patch([np.vstack([np.stack([xs, a], 1), np.stack([xs, b], 1)[::-1]])], c, r.uniform(-3, 3), NAVY, 3.4)


ground(12, HOLE0, (OCHRE, SAGE, MOSS), 1)
ground(HOLE1, W - 12, (OCHRE, SAGE, MOSS), 2)
# Where the wool is gone: needle holes in rows, pale linen, and the thread on its way out.
gone = (X > HOLE0) & (X < HOLE1) & (Y > EDGE) & (Y < EDGE + 66)
out[gone] = out[gone] * .82 + np.array((250, 240, 212)) * .18
for row in range(8):
    for x in np.arange(HOLE0 + 7, HOLE1 - 3, 7.5):
        c = (x + rng.uniform(-1, 1), EDGE + 4 + row * 8.2 + rng.uniform(-1, 1))
        d = np.hypot(X - c[0], Y - c[1])
        box = around(d < 3, 2)
        out[box] *= (1 - .72 * np.clip(1.5 - d[box] / 1.15, 0, 1))[..., None]


def loose(points, colour, r=2.5):
    """A thread that no longer holds anything, lying on the cloth and throwing a shadow."""
    p = smooth(points, 14, False)
    q = np.asarray(p)
    m = Image.new("L", (W * S, H * S), 0)
    ImageDraw.Draw(m).line([(float(a) * S, float(b) * S) for a, b in q], fill=255, width=int(2 * r * S), joint="curve")
    m = np.asarray(m, float) / 255
    out[:] = out * (1 - .45 * blur(np.roll(np.roll(m, 9 * S // 3, 0), 7 * S // 3, 1), 5))[..., None]
    way = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(q, axis=0).T))])
    pic = Image.new("RGB", (W * S, H * S), 0)
    g = ImageDraw.Draw(pic)
    g.line([(float(a) * S, float(b) * S) for a, b in q], fill=tuple(int(c * .60) for c in colour), width=int(2 * r * S), joint="curve")
    marks = np.arange(0, way[-1], 2.6)
    for s in marks:
        x, y = np.interp(s, way, q[:, 0]), np.interp(s, way, q[:, 1])
        x2, y2 = np.interp(min(s + 1, way[-1]), way, q[:, 0]), np.interp(min(s + 1, way[-1]), way, q[:, 1])
        a, b = x2 - x, y2 - y
        n = math.hypot(a, b) + 1e-6
        a, b = a / n, b / n
        g.line([((x - a * 1.5 - b * r * .7) * S, (y - b * 1.5 + a * r * .7) * S),
                ((x + a * 1.5 + b * r * .7) * S, (y + b * 1.5 - a * r * .7) * S)],
               fill=tuple(int(min(255, c * rng.uniform(.98, 1.16))) for c in colour), width=int(1.5 * S))
    q = np.asarray(pic, float)
    out[:] = np.where((m > .5)[..., None] & (q.sum(-1) > 0)[..., None], q, out)


loose([(HOLE1, EDGE + 8), (816, EDGE + 2), (790, EDGE + 26), (806, EDGE + 50), (772, EDGE + 48), (748, EDGE + 16), (728, EDGE + 40),
       (744, EDGE + 72), (786, EDGE + 88), (770, EDGE + 122), (716, EDGE + 116), (688, EDGE + 142), (650, EDGE + 136)], OCHRE)
loose([(HOLE1, EDGE + 30), (828, EDGE + 40), (834, EDGE + 62), (858, EDGE + 80), (838, EDGE + 104), (874, EDGE + 118), (900, EDGE + 108)], SAGE)


# --- the people ---
def rings_on(polys, colour):
    """Mail: rows of rings in one thread."""
    m = fill(polys, S)
    q = np.vstack(polys)
    for j, y in enumerate(np.arange(q[:, 1].min(), q[:, 1].max() + 6, 8.4)):
        for x in np.arange(q[:, 0].min() + 5 * (j % 2), q[:, 0].max() + 6, 10):
            i, k = int(np.clip(y * S, 0, H * S - 1)), int(np.clip(x * S, 0, W * S - 1))
            if m[i, k]:
                t = np.linspace(0, 6.3, 9)
                stem(np.stack([x + 3.3 * np.cos(t), y + 3.3 * np.sin(t)], 1), colour, 2.3, 2.6)


def person(parts, dress, line, mail=()):
    for name, polys in parts:
        c = next((v for k, v in dress.items() if name.startswith(k)), None)
        if c is None:
            continue
        thin = name in ("blade", "belt", "hilt", "sash", "neck") or name.startswith("hand")
        q = polys[0]
        d = q.max(0) - q.min(0)
        ang = {"coat": 82, "cloak": 74, "torso": 86}.get(name)
        if ang is None:
            ang = math.degrees(math.atan2(*(q[-4 % len(q)] - q[0])[::-1])) if name.startswith(("arm", "leg")) else (0 if d[0] > d[1] else 90)
        m = fill(polys, S)
        laid(m, c, ang, 3.6, 0 if thin or name in ("head",) else 17)
        if name in mail:
            rings_on(polys, line)
        if name.startswith("hand"):
            continue
        for q in polys:
            other = fill([r for r in polys if r is not q], S) if len(polys) > 1 else None
            for run in outside(smooth(q, 2) if name in ("coat", "cloak") else q, other):
                stem(run, line, 2.4 if thin else 3.3, 4.6 if thin else 6.0)


def outside(q, other):
    """The stretches of an outline that no other piece of the same part covers."""
    q = np.asarray(q, float)
    n = np.vstack([q, q[:1]])
    d = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(n, axis=0).T))])
    s = np.arange(0, d[-1] + 1.5, 1.5)
    p = np.stack([np.interp(s, d, n[:, 0]), np.interp(s, d, n[:, 1])], 1)
    if other is None:
        return [p]
    yy = np.clip((p[:, 1] * S).astype(int), 0, H * S - 1)
    xx = np.clip((p[:, 0] * S).astype(int), 0, W * S - 1)
    free, runs, now = ~other[yy, xx], [], []
    for a, ok in zip(p, free):
        if ok:
            now.append(a)
        elif now:
            runs.append(now)
            now = []
    if now:
        runs.append(now)
    return [np.array(r) for r in runs if len(r) > 3]


foe = fighter("parry", (640, G), 330, -1, "norman", coat=.27, flare=.09, stout=1.12)
prince = fighter("lunge", (408, G), 338, 1, "hair", coat=.18, flare=.14, sash=.36, cloak=.0, wind=.7, stout=1.08)
# A long shield on the foe's back arm would hide him; it hangs at his back instead.
person(foe, dict(arm=WOAD, hand=SKIN, leg=OCHRE, boot=BROWN, coat=WOAD, torso=WOAD, belt=OCHRE, neck=WOAD, head=SKIN, hat=STEEL,
                 blade=CREAM, hilt=OCHRE), NAVY, ("coat", "torso"))
person(prince, dict(arm=MADDER, hand=SKIN, leg=MOSS, boot=BROWN, sash=OCHRE, coat=MADDER, torso=MADDER, belt=OCHRE, neck=SKIN,
                    head=SKIN, hat=RUST, blade=CREAM, hilt=OCHRE), NAVY)
for parts, way in ((prince, 1), (foe, -1)):
    c = dict(parts)["head"][0].mean(0)
    stem([c + (way * 5, -3), c + (way * 11, -3)], NAVY, 2.4, 3)
    stem([c + (way * 8, 9), c + (way * 13, 8)], RUST, 2.2, 3)
    q = dict(parts)["coat"][0]
    a, b = q.min(0), q.max(0)
    if way == 1:
        for u in (.24, .42, .60, .78):
            stem([(a[0] + (b[0] - a[0]) * (.55 + (u - .5) * .3), a[1] + 26), (a[0] + (b[0] - a[0]) * u, b[1] - 6)], OCHRE, 2.8)

# What a cut costs here: his red thread, pulled through to the far side.
loose([(757, 313), (780, 322), (772, 348), (796, 362), (790, 392), (818, 400), (812, 430)], MADDER, 2.2)

# --- the needle: steel, and it is still in the cloth ---
a, b = np.array((986.0, 676.0)), np.array((806.0, 640.0))
d = (b - a) / np.hypot(*(b - a))
nn = np.array((-d[1], d[0]))
t = np.linspace(0, 1, 30)
half = 5.6 * np.minimum(1, (t * 1.0) / .75 + .02) ** .8 * np.minimum(1, (1 - t) * 14 + .35)
mid = a + (b - a) * t[:, None]
shape = np.vstack([mid + nn * half[:, None], (mid - nn * half[:, None])[::-1]])
m = fill([shape], S)
eye = fill([limb(a + d * 158, a + d * 172, 2.1, 2.1)], S)
sh = blur(np.roll(np.roll(m, 24, 0), 18, 1).astype(float), 8)
out *= (1 - .5 * sh)[..., None]
side = ((X - a[0]) * nn[0] + (Y - a[1]) * nn[1]) / 5.6
steel = 150 + 95 * np.exp(-((side + .25) / .22) ** 2) - 70 * np.clip(side, 0, 1)
out = np.where((m & ~eye)[..., None], steel[..., None] * np.array((.94, .99, 1.04)), out)
loose([a + d * 165, a + d * 165 + (-30, -22), (742, 646), (718, 612), (HOLE0 + 1, EDGE + 28)], SAGE, 2.2)

light = 1.06 - .16 * (X / W) - .10 * np.clip((Y / H - .5) * 2, 0, 1) ** 2
out *= light[..., None]
save_small(shrink(out, S), sys.argv[1])
