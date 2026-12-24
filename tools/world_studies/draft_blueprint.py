"""Draft 4, the Machine: a sheet of blueprint, with every line drawn to a purpose.

White line on blue and nothing else. How thick a line is says what it is: cut, seen, hidden,
or only measured. The one colour is the red pencil of whoever checks the sheet, and he has
drawn the prince."""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from common import H, W, fbm, value_noise
from draft_kit import blur, fighter, fill, rgb, save_small, shrink

S = 3
SIZE = (H * S, W * S)
rng = np.random.default_rng(8)
white = Image.new("L", (W * S, H * S), 0)
red = Image.new("L", (W * S, H * S), 0)
pen, crayon = ImageDraw.Draw(white), ImageDraw.Draw(red)
CUT, SEEN, THIN, HAIR = (255, 3.0), (225, 1.7), (165, 1.0), (105, .8)


def face(size, bold=False):
    name = "DejaVuSansMono-Bold.ttf" if bold else "DejaVuSansMono.ttf"
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/" + name, int(size * S))


def path(points, kind=SEEN, dash=None, closed=False, d=None):
    """A line of one kind; `dash` is the lengths drawn and left out in turn."""
    d = d or pen
    tone, w = kind
    q = [(float(x) * S, float(y) * S) for x, y in points]
    if closed:
        q.append(q[0])
    if not dash:
        d.line(q, fill=tone, width=max(1, round(w * S)), joint="curve")
        return
    lengths, i, left, on = [v * S for v in dash], 0, dash[0] * S, True
    for a, b in zip(q, q[1:]):
        a, b = np.array(a), np.array(b)
        n = np.hypot(*(b - a))
        done = 0.0
        while n - done > 1e-6:
            step = min(left, n - done)
            if on:
                p0, p1 = a + (b - a) * done / n, a + (b - a) * (done + step) / n
                d.line([tuple(p0), tuple(p1)], fill=tone, width=max(1, round(w * S)))
            done += step
            left -= step
            if left <= 1e-6:
                i = (i + 1) % len(lengths)
                left, on = lengths[i], not on


CENTRE = (16, 4, 3, 4)
HIDDEN = (7, 4)


def ring(c, r, kind=SEEN, dash=None, a0=0, a1=360):
    t = np.radians(np.linspace(a0, a1, max(24, int(r * 1.2))))
    path(np.stack([c[0] + r * np.cos(t), c[1] + r * np.sin(t)], 1), kind, dash)


def wipe(polys):
    m = [[(float(x) * S, float(y) * S) for x, y in q] for q in polys]
    for q in m:
        pen.polygon(q, fill=0)


def hatch(polys, gap, kind=THIN, lean=1, d=None, holes=()):
    """Cut material: slanting lines, kept inside the outlines."""
    inside = fill(polys, S)
    if holes:
        inside &= ~fill(holes, S)
    layer = Image.new("L", white.size, 0)
    ld = ImageDraw.Draw(layer)
    for x in np.arange(-H, W + H, gap):
        ld.line([(x * S, 0), ((x + lean * H) * S, H * S)], fill=kind[0], width=max(1, round(kind[1] * S)))
    a = np.asarray(layer) * inside
    target = red if d is crayon else white
    both = np.maximum(np.asarray(target), a.astype(np.uint8))
    target.paste(Image.fromarray(both))


def arrow(tip, way, d=None, n=8, tone=170):
    d = d or pen
    w = np.array(way, float) / np.hypot(*way)
    s = np.array((-w[1], w[0]))
    t = np.array(tip, float)
    d.polygon([tuple(v * S) for v in (t, t - w * n + s * n * .22, t - w * n - s * n * .22)], fill=tone)


def text(at, words, size=11, tone=200, anchor="mm", bold=False, d=None):
    (d or pen).text((at[0] * S, at[1] * S), words, font=face(size, bold), fill=tone, anchor=anchor)


def measure(a, b, off, words, size=10):
    """A dimension between two points, set `off` to the side."""
    a, b = np.array(a, float), np.array(b, float)
    w = (b - a) / np.hypot(*(b - a))
    n = np.array((-w[1], w[0])) * off
    s = np.sign(off) * np.array((-w[1], w[0]))
    path([a + s * 4, a + n + s * 5], HAIR)
    path([b + s * 4, b + n + s * 5], HAIR)
    p, q = a + n, b + n
    path([p, q], THIN)
    arrow(p, a - b)
    arrow(q, b - a)
    m = (p + q) / 2
    half = len(words) * size * .31 + 3
    wipe([[m + (-half, -7), m + (half, -7), m + (half, 7), m + (-half, 7)]])
    text(m, words, size)


def balloon(at, to, n):
    path([at, to], THIN)
    pen.ellipse([(to[0] - 2.4) * S, (to[1] - 2.4) * S, (to[0] + 2.4) * S, (to[1] + 2.4) * S], fill=200)
    wipe([np.stack([at[0] + 12 * np.cos(np.linspace(0, 6.3, 24)), at[1] + 12 * np.sin(np.linspace(0, 6.3, 24))], 1)])
    ring(at, 12, SEEN)
    text(at, str(n), 12, 235, bold=True)


def box(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


# --- the sheet: squared faintly, with a frame that is lettered like a map ---
for x in range(40, W - 39, 20):
    path([(x, 40), (x, H - 40)], (34 if (x - 40) % 100 else 58, .7))
for y in range(40, H - 39, 20):
    path([(40, y), (W - 40, y)], (34 if (y - 40) % 100 else 58, .7))
path(box(22, 22, W - 22, H - 22), THIN, closed=True)
path(box(40, 40, W - 40, H - 40), CUT, closed=True)
for i in range(8):
    x = 40 + 150 * i
    path([(x, 22), (x, 40)], THIN)
    path([(x, H - 40), (x, H - 22)], THIN)
    text((x + 75, 31), str(i + 1), 10, 170)
    text((x + 75, H - 31), str(i + 1), 10, 170)
for i in range(4):
    y = 40 + 160 * i
    path([(22, y), (40, y)], THIN)
    path([(W - 40, y), (W - 22, y)], THIN)
    text((31, y + 80), "ABCD"[i], 10, 170)
    text((W - 31, y + 80), "ABCD"[i], 10, 170)

# --- the great wheel, seen from the front, that drives it all ---
C, R = (1106, 196), 112


def gear(c, r, teeth, kind, turn=0.0):
    pts = []
    for i in range(teeth):
        a = 2 * math.pi * i / teeth + turn
        s = 2 * math.pi / teeth
        for k, rr in ((-.27, r - 13), (-.15, r + 1), (.15, r + 1), (.27, r - 13)):
            pts.append((c[0] + rr * math.cos(a + k * s), c[1] + rr * math.sin(a + k * s)))
    return pts


teeth = gear(C, R, 30, SEEN)
wipe([teeth])
path(teeth, SEEN, closed=True)
for r in (92, 84, 36, 28, 12):
    ring(C, r, SEEN if r in (92, 28) else THIN)
ring(C, R - 6, THIN, CENTRE)
for i in range(6):
    a = i * math.pi / 3 + .2
    u, v = np.array((math.cos(a), math.sin(a))), np.array((-math.sin(a), math.cos(a)))
    c = np.array(C, float)
    path([c + u * 35 + v * 10, c + u * 84 + v * 6], SEEN)
    path([c + u * 35 - v * 10, c + u * 84 - v * 6], SEEN)
    path([c + u * 35, c + u * 84], HAIR)
    ring(c + np.array((math.cos(a + .52), math.sin(a + .52))) * 60, 11, THIN)
small = (968, 236)
teeth = gear(small, 38, 10, SEEN, .12)
wipe([teeth])
path(teeth, SEEN, closed=True)
for r in (22, 8):
    ring(small, r, SEEN)
for c, r in ((C, R + 18), (small, 50)):
    path([(c[0] - r, c[1]), (c[0] + r, c[1])], THIN, CENTRE)
    path([(c[0], c[1] - r), (c[0], c[1] + r)], THIN, CENTRE)
ring(C, R + 12, THIN, None, 205, 245)
a = math.radians(245)
arrow((C[0] + (R + 12) * math.cos(a), C[1] + (R + 12) * math.sin(a)), (-math.sin(a), math.cos(a)), n=11, tone=220)

# --- a lattice mast on the left ---
for x in (92, 142):
    path([(x, 118), (x, 520)], SEEN)
for i in range(8):
    y = 118 + i * 50.2
    path([(92, y), (142, y)], THIN)
    path([(92, y), (142, y + 50.2)] if i % 2 else [(142, y), (92, y + 50.2)], THIN)
path([(76, 118), (330, 118), (330, 100), (142, 84), (92, 84), (76, 100)], SEEN, closed=True)
for i in range(8):
    x = 142 + i * 23.5
    path([(x, 118), (x + 12, 86 + (x - 142) * .085)], THIN)
    path([(x + 12, 86 + (x - 142) * .085), (x + 23.5, 118)], THIN)
ring((318, 118), 9, SEEN)
path([(327, 118), (327, 214)], SEEN)
ring((327, 222), 8, SEEN, None, -90, 160)

# --- the ground is cut through: heavy line, slanted hatch ---
LEFT, RIGHT, AXIS = 482, 346, 630
left = [(40, LEFT), (236, LEFT), (236, 610), (204, 610), (204, 680), (40, 680)]
right = [(1024, RIGHT), (W - 40, RIGHT), (W - 40, 548), (1056, 548), (1056, 566), (1024, 566)]
for q in (left, right):
    wipe([q])
hatch([left, right], 11, (130, 1.0))
path(left[:5], CUT)
path([(1240, RIGHT), (1024, RIGHT), (1024, 566), (1056, 566), (1056, 548), (1240, 548)], CUT)
for q in (box(40, LEFT, 236, LEFT + 12), box(1024, RIGHT, W - 40, RIGHT + 12)):
    wipe([q])
    path(q, CUT, closed=True)
    pen.rectangle([q[0][0] * S, (q[0][1] + 4) * S, q[1][0] * S, (q[0][1] + 8) * S], fill=70)

# --- the engine, drawn apart along its shaft, and far larger than anybody on it ---
path([(AXIS, 48), (AXIS, 676)], THIN, CENTRE)


def slab(y, half, thick, inner=20, teeth=0):
    """A turned part in section: hatched on both sides of the bore, toothed at the rim."""
    q = box(AXIS - half, y, AXIS + half, y + thick)
    wipe([q])
    hatch([box(AXIS - half + teeth, y, AXIS - inner, y + thick)], 8, lean=1)
    hatch([box(AXIS + inner, y, AXIS + half - teeth, y + thick)], 8, lean=-1)
    path(q, CUT, closed=True)
    for s in (-1, 1):
        path([(AXIS + s * inner, y), (AXIS + s * inner, y + thick)], SEEN)
        if teeth:
            path([(AXIS + s * (half - teeth), y), (AXIS + s * (half - teeth), y + thick)], SEEN)
            for k in (.28, .5, .72):
                path([(AXIS + s * (half - teeth + 2), y + thick * k), (AXIS + s * (half - 2), y + thick * k)], THIN)
    path([(AXIS - half, y), (AXIS + half, y)], (255, 4.0))


def guides(y0, y1, *halves):
    """What the parts slide along when the engine closes again."""
    for half in halves:
        for s in (-1, 1):
            path([(AXIS + s * half, y0), (AXIS + s * half, y1)], THIN, HIDDEN)


HIGH, WHEEL = 236, 452
guides(92, 122, 70)
guides(142, HIGH - 4, 18, 96)
guides(HIGH + 28, WHEEL - 4, 26, 92)
guides(WHEEL + 34, 566, 120)
guides(588, 616, 150)
dome = [(AXIS - 88, 92)] + [(AXIS - 88 * math.cos(t), 92 - 38 * math.sin(t)) for t in np.linspace(0, math.pi, 24)] + [(AXIS + 88, 92)]
inner = [(AXIS - 64, 92)] + [(AXIS - 64 * math.cos(t), 92 - 22 * math.sin(t)) for t in np.linspace(0, math.pi, 22)] + [(AXIS + 64, 92)]
wipe([dome])
hatch([dome], 8, holes=[inner])
path(dome, CUT, closed=True)
path(inner, SEEN, closed=True)
slab(124, 112, 18)
slab(HIGH, 226, 26, 26, 24)
slab(WHEEL, 330, 32, 34, 30)
pts = [(AXIS + (62 if i % 2 else -62), 492 + i * 7.6) for i in range(9)]
path(pts, SEEN)
path([(x, y + 6) for x, y in pts], THIN)
slab(566, 210, 22, 26)
slab(616, 270, 34, 30)
for at, to, n in (((752, 66), (704, 80), 1), ((464, 104), (532, 132), 2), ((888, 282), (842, 252), 3),
                  ((926, 512), (906, 470), 4), ((744, 522), (690, 522), 5), ((872, 546), (828, 576), 6)):
    balloon(at, to, n)
measure((AXIS - 270, 616), (AXIS - 270, WHEEL + 32), -40, "132", 10)
measure((236, 650), (AXIS - 270, 650), 14, "124", 9)

# --- how he got here: two jumps, measured ---
size = 146


def ghost(pose, at):
    whole = fill([q for _, ps in fighter(pose, at, size, 1, "hair", coat=.16, flare=.14) for q in ps], S)
    m = blur(whole.astype(float), .7 * S)
    rows, cols = np.mgrid[0:H * S, 0:W * S]
    a = np.asarray(red).copy()
    a[(m > .06) & (m < .62) & (np.floor((rows + cols) / (4 * S)) % 2 == 0)] = 235
    red.paste(Image.fromarray(a))


def jump(start, land, high):
    t = np.linspace(0, 1, 40)
    path(np.stack([start[0] + (land[0] - start[0]) * t, start[1] + (land[1] - start[1]) * t - 4 * high * t * (1 - t)], 1),
         (255, 2.4), (6, 5), d=crayon)


ghost("run", (150, LEFT))
ghost("leap", (268, 424))
jump((168, LEFT - 6), (380, WHEEL - 6), 84)
jump((392, WHEEL - 6), (716, WHEEL - 40), 84)
for x, y in ((168, LEFT - 5), (386, WHEEL - 5)):
    crayon.ellipse([(x - 5) * S, (y - 5) * S, (x + 5) * S, (y + 5) * S], fill=250)

# --- the people on it ---
foe = fighter("parry", (846, WHEEL), 150, -1, "great", coat=.24, flare=.08, stout=1.12)
guard = fighter("stand", (806, HIGH), 150, -1, "great", coat=.24, flare=.08, stout=1.12)
prince = fighter("leap", (650, 432), 150, 1, "hair", coat=.16, flare=.14, sash=.36, wind=.8, stout=1.08)


def person(parts, d, heavy, gap):
    for name, polys in parts:
        m = fill(polys, S)
        rim = (blur(m.astype(float), heavy * S * .5) > .05) & ~m
        for img in (white, red):
            a = np.asarray(img).copy()
            a[m | rim] = 0
            img.paste(Image.fromarray(a))
        img = white if d is pen else red
        a = np.asarray(img).copy()
        a[rim] = 250
        if name == "blade" or d is crayon and name in ("belt", "boot_f", "boot_b", "torso", "sash", "hat"):
            a[m] = 255 if name == "blade" else 225
        img.paste(Image.fromarray(a))
        if d is pen and name in ("torso", "coat", "hat", "leg_b", "arm_b") or d is crayon and name in ("coat", "leg_b", "arm_b", "arm_f"):
            hatch(polys, gap, (190, 1.0), -1 if d is pen else 1, d)


person(guard, pen, 1.5, 4)
person(foe, pen, 1.7, 4)
person(prince, crayon, 1.7, 3)

# --- title block, with the engine shut and open ---
wipe([box(900, 582, W - 40, 680)])
path(box(900, 582, W - 40, 680), CUT, closed=True)
path([(1054, 582), (1054, 680)], SEEN)
path([(1054, 614), (1240, 614)], SEEN)
path([(1054, 647), (1240, 647)], SEEN)
path([(1150, 614), (1150, 680)], SEEN)
text((1147, 598), "LIFTING ENGINE", 14, 245, bold=True)
text((1102, 630), "SHEET 4", 10)
text((1195, 630), "SECTION A-A", 10)
text((1102, 663), "1 : 40", 10)
text((1195, 663), "CHECKED", 10)
for cx, gap, word in ((938, 0, "SHUT"), (1012, 7, "OPEN")):
    y = 652
    path([(cx, 592), (cx, 658)], HAIR, (4, 2))
    for half, h in ((26, 6), (20, 5), (31, 6), (22, 5), (12, 4), (8, 5)):
        y -= h
        wipe([box(cx - half, y, cx + half, y + h)])
        path(box(cx - half, y, cx + half, y + h), (225, 1.2), closed=True)
        y -= gap * .55
    text((cx, 668), word, 8, 200)
path([(964, 630), (978, 630)], SEEN)
arrow((983, 630), (1, 0), n=8, tone=225)

# --- paper: exposed unevenly, folded in eight, washed ---
Y, X = np.mgrid[0:H * S, 0:W * S] / S
cloud = fbm((H, W), 170, rng, 5).repeat(S, 0).repeat(S, 1)
fine = fbm(SIZE, 6, rng, 3)
blue = np.ones(SIZE + (3,)) * rgb("1a4f94")
blue += (cloud - .5)[..., None] * np.array((26, 40, 44)) + (fine - .5)[..., None] * 13
edge = np.minimum(np.minimum(X, W - X), np.minimum(Y, H - Y))
blue *= (1 - .20 * np.exp(-edge / 60))[..., None]
crease = np.zeros(SIZE)
for x in (320, 640, 960):
    crease += np.exp(-((X - x - .8 * np.sin(Y * .05)) / 1.1) ** 2) * .5 - np.exp(-((X - x - 3) / 3.0) ** 2) * .28
crease += np.exp(-((Y - 360) / 1.1) ** 2) * .5 - np.exp(-((Y - 363) / 3.0) ** 2) * .28
blue += (crease * (.5 + fine))[..., None] * np.array((60, 66, 60))
chalk = np.clip(.78 + .5 * (value_noise(SIZE, 4, rng) - .3), 0, 1)
a = np.asarray(white, float) / 255
bleed = blur(a, 1.4 * S)
line = np.clip(a * chalk + bleed * .16, 0, 1)
out = blue + (rgb("eaf4fb") - blue) * line[..., None]
wax = np.clip(1.3 * value_noise(SIZE, 2.2, rng) + .28, 0, 1)
b = np.asarray(red, float) / 255
b = np.clip(blur(b, .6) * wax * 1.1, 0, 1)
out += (rgb("ff6a4d") - out) * b[..., None]
save_small(shrink(out, S), sys.argv[1])
