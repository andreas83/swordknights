"""Draft 1, the Window: leaded glass with the sun behind it.

Everything, people included, is a pane: one piece of coloured glass, cut out, laid down and
held by lead. A pane has no light of its own; how bright it is depends only on how near it is
to the sun that stands behind the window."""
import math
import sys

import numpy as np
from PIL import Image, ImageFilter

from common import H, W, fbm, save
from draft_kit import blur, fighter, fill, rgb, shrink, smooth, stroke

S = 2
SUN = (318, 232)
rng = np.random.default_rng(11)
label = np.zeros((H * S, W * S), np.int32)
tones, clear, wide = [rgb("0a0a10")], [0.0], [0]


def pane(mask, colour, lamp=0.0, lead=0):
    """One piece of glass. `lamp` is light it has beyond the sun's; `lead` thickens its frame."""
    c = rgb(colour) if isinstance(colour, str) else colour
    c = c * rng.uniform(.80, 1.14) + rng.normal(0, 7, 3)
    label[mask] = len(tones)
    tones.append(np.clip(c, 3, 255))
    clear.append(lamp)
    wide.append(lead)


def pick(*codes):
    return rgb(codes[rng.integers(len(codes))])


Y, X = np.mgrid[0:H * S, 0:W * S] / S
inside = (X > 34) & (X < W - 34) & (Y > 30) & (Y < H - 30)

# The sky is the sun's own rose: rings of panes, gold in the middle, night at the rim.
R, A = np.hypot(X - SUN[0], Y - SUN[1]), np.arctan2(Y - SUN[1], X - SUN[0])
RINGS = [0, 58, 100, 152, 214, 288, 374, 472, 582, 704, 850, 1100]
COUNT = [1, 12, 12, 24, 24, 24, 36, 36, 48, 48, 48]
RING_TONES = [("fff6cf",), ("ffe27a", "ffd24a"), ("ffb52a", "ffc23c"), ("ff8a1e", "f4701c"),
              ("e2401f", "c92b2b"), ("b01f45", "96205c"), ("6d2583", "7f2a78"),
              ("3b2c9a", "4a2a92"), ("2434a0", "1c3f9e"), ("16398c", "1a2f7c"),
              ("102a6a", "12305e")]
for i, tone in enumerate(RING_TONES):
    ring = (R >= RINGS[i]) & (R < RINGS[i + 1]) & inside
    turn = (i % 2) * .5 + .13
    cell = np.floor((A / (2 * math.pi) * COUNT[i] + turn) % COUNT[i])
    for c in range(COUNT[i]):
        m = ring & (cell == c)
        if m.any():
            pane(m, rgb(tone[c % len(tone)]), .28 if i == 0 else 0)


def tower(x, top, w, cap, tone, roof):
    """A far tower of three widths of glass, with a pointed roof and lit windows."""
    base = 598
    y = top
    while y < base:
        h = rng.uniform(44, 66)
        cut = x + w * rng.uniform(.35, .65)
        for a, b in ((x, cut), (cut, x + w)):
            pane((X >= a) & (X < b) & (Y >= y) & (Y < min(base, y + h)), pick(*tone))
        y += h
    pane(fill([[(x - 7, top), (x + w / 2, top - cap), (x + w / 2, top)]], S), pick(*roof))
    pane(fill([[(x + w + 7, top), (x + w / 2, top - cap), (x + w / 2, top)]], S), pick(*roof))
    for yy in range(int(top + 26), 500, 74):
        c = (x + w / 2, yy)
        arch = [(c[0] - 7, yy + 24), (c[0] - 7, yy + 6), (c[0], yy - 6), (c[0] + 7, yy + 6),
                (c[0] + 7, yy + 24)]
        pane(fill([arch], S), "ffd873", .22)


wall = ("4b2a86", "40307c", "57297c")
for t in ((498, 330, 58, 96), (590, 392, 78, 60), (1092, 350, 66, 100), (1176, 300, 58, 80)):
    tower(*t, wall, ("a3263e", "8a2440"))
tower(60, 380, 56, 86, ("7c2f62", "8c3358"), ("c2571f", "b1481f"))

# The ground: a kerb of light glass to run on, dressed stone under it, and the pit.
FLOOR = 598


def ground(x0, x1):
    x = x0
    while x < x1 - 1:
        w = min(x1 - x, rng.uniform(58, 84))
        if x1 - x - w < 30:
            w = x1 - x
        pane((X >= x) & (X < x + w) & (Y >= FLOOR) & (Y < FLOOR + 22), pick("d9e58a", "c8dc7c", "e6e79a"), .30)
        x += w
    y, odd = FLOOR + 22, 0
    for h in (40, 40):
        x = x0 - odd * 36
        while x < x1:
            w = rng.uniform(70, 104)
            m = (X >= max(x, x0)) & (X < min(x + w, x1)) & (Y >= y) & (Y < y + h) & inside
            if m.any():
                pane(m, pick("14694a", "1b7a50", "0f5a4c", "2a7d3e"), .05)
            x += w
        y, odd = y + h, 1 - odd


ground(34, 236)
ground(404, W - 34)
# Water at the bottom of the pit.
for i in range(3):
    y = 640 + 18 * i
    xs = np.linspace(236, 404, 25)
    top = [(x, y + 4 * math.sin(x * .09 + i * 2)) for x in xs]
    pane(fill([top + [(404, 700), (236, 700)]], S) & (X >= 236) & (X < 404) & inside,
         ("0e8f9a", "0b6f8c", "0a5478")[i], .04)

# The gallery overhead, one pale pane of it broken out, and the daylight that comes in there.
G0, G1, TOP, HOLE = 640, W - 34, 118, (918, 1006)
x = G0
while x < G1 - 1:
    w = 92 if x < HOLE[0] - 1 else 88
    w = min(w, G1 - x)
    if G1 - x - w < 24:
        w = G1 - x
    if x == G0:
        w = HOLE[0] - G0 - 2 * 92 + 0
    m = (X >= x) & (X < x + w)
    if abs(x - HOLE[0]) > 2:
        pane(m & (Y >= TOP) & (Y < TOP + 34), pick("f2edd2", "e9e6cf"), .16, 1)
        cx = x + w / 2
        arch = (Y >= TOP + 34) & (Y < TOP + 78) & m
        pane(arch, pick("20519c", "2a5fae"), .12)
        bow = arch & (((X - cx) / (w * .36)) ** 2 + ((Y - TOP - 80) / 34) ** 2 < 1)
        pane(bow, pick("0f1f55", "14265f"), .02)
    x += w
shaft = [(HOLE[0] + 4, 30), (HOLE[1] - 4, 30), (HOLE[1] + 84, FLOOR), (HOLE[0] - 62, FLOOR)]
light = fill([shaft], S) & inside
edges = [30, 118, 214, 318, 430, 520, FLOOR]
for i, (a, b) in enumerate(zip(edges, edges[1:])):
    slant = (X - HOLE[0]) * .10 * (1 if i % 2 else -1)
    row = light & (Y + slant >= a) & (Y + slant < b)
    mid = HOLE[0] + 44 + 12 * (Y - 30) / 568 + (14 if i % 2 else -16)
    for m in (row & (X < mid), row & (X >= mid)):
        pane(m, pick("f4ecd0", "efe4bd", "e2eef4"), .74)
stubs = [[(918, 118), (946, 118), (930, 138), (934, 152), (918, 152)],
         [(1006, 118), (986, 118), (994, 132), (988, 152), (1006, 152)]]
for q in stubs:
    pane(fill([q], S), "e9e6cf", .16)
for _ in range(13):
    c = np.array((rng.uniform(930, 1040), rng.uniform(170, 440)))
    r, t = rng.uniform(6, 14), rng.uniform(0, 6.3)
    q = [c + r * np.array((math.cos(t + a), math.sin(t + a) * k)) for a, k in ((0, 1), (2, .7), (4.2, 1.2))]
    pane(fill([q], S), pick("bfe8f2", "a8d8ee", "d8f2ee"), .2)

# A round window hangs over the pit: the second way across.
for q, c in (([(150, 430), (330, 430), (330, 452), (150, 452)], "e8dc8c"),):
    for a in range(150, 330, 45):
        pane((X >= a) & (X < a + 45) & (Y >= 430) & (Y < 450), pick("e6e79a", "d9e58a"), .22, 1)
        pane((X >= a) & (X < a + 45) & (Y >= 450) & (Y < 486)
             & (((X - a - 22.5) / 22.5) ** 2 + ((Y - 450) / 34) ** 2 < 1), pick("1b7a50", "2a7d3e"), .06)

paint = np.zeros((H * S, W * S), bool)


def person(parts, dress, lamp):
    for name, polys in parts:
        for key, c in dress.items():
            if name.startswith(key):
                pane(fill(polys, S), c, lamp.get(key, .24))
                break


prince = fighter("lunge", (742, FLOOR), 330, 1, "hair", coat=.17, flare=.14, sash=.42, wind=.7)
foe = fighter("dazzled", (1010, FLOOR), 325, -1, "kettle", coat=.24, flare=.08, cloak=.42)
person(foe, dict(cloak="153a8f", arm_b="2b6fd0", hand="f0c9a0", leg="2a2f63", boot="5b3a22",
                 coat="2b6fd0", torso="3580dc", belt="e8b93a", neck="8fa6b8", head="f4d2ab",
                 hat="a9bccb", blade="8fb2cf", hilt="e8b93a", arm_f="4a93e6"), dict(blade=.42))
person(prince, dict(arm_b="a30f20", hand="f0c9a0", leg="4c1630", boot="6b3d1c", sash="ffc52e",
                    coat="c8122a", torso="e01a30", belt="ffc52e", neck="f0c9a0", head="f6d3a8",
                    hat="3a1d12", blade="8fb2cf", hilt="ffc52e", arm_f="f02a3c"),
       dict(blade=.42, torso=.34, coat=.32, arm_f=.36, sash=.4, leg=.12))


# What a glazier paints on before the firing: faces, folds, mail.
def mark(points, width, curve=True):
    global paint
    paint |= stroke(smooth(points, 6, False) if curve else points, width, S)


def at(parts, name):
    return np.vstack(dict((n, q) for n, q in parts)[name])


for parts, way in ((prince, 1), (foe, -1)):
    h = at(parts, "head")
    c, r = h.mean(0), 19
    if way == 1:
        mark([c + (6, -6), c + (11, -8), c + (15, -6)], 1.8)
        mark([c + (9, -2), c + (13, -2)], 2.6)
        mark([c + (8, 11), c + (14, 10)], 1.6)
        mark([c + (-2, 4), c + (0, 9), c + (3, 15)], 1.1)
    else:
        mark([c + (-15, -1), c + (-8, 0)], 2.2)
        mark([c + (-14, 11), c + (-8, 11)], 1.8)
    coat = at(parts, "coat")
    x0, x1 = coat[:, 0].min(), coat[:, 0].max()
    body = fill([coat], S)
    lines = np.zeros_like(paint)
    top = np.array((coat[:, 0].mean(), coat[:, 1].min()))
    for u in np.linspace(x0 + 12, x1 - 12, 6):
        lines |= stroke([top + ((u - top[0]) * .3, 14), (u, coat[:, 1].max() + 4)], 1.5, S)
    paint |= lines & body
    chest = at(parts, "torso")
    m = fill([chest], S)
    if way == -1:  # mail
        rings = ((np.hypot((X + (np.floor(Y / 7) % 2) * 4.5) % 9 - 4.5, Y % 7 - 1) - 3.6))
        paint |= m & (np.abs(rings) < .55)
    else:
        a, b = chest.min(0), chest.max(0)
        for u in (.3, .5, .72):
            paint |= m & stroke(smooth([(a[0] + (b[0] - a[0]) * u + 12, a[1]),
                                        (a[0] + (b[0] - a[0]) * u - 4, b[1])], 6, False), 1.4, S)
# A blade is ground hollow: one line down its middle.
for parts in (prince, foe):
    b = dict(parts)["blade"][0]
    mark([(b[0] + b[4]) / 2, b[2]], 1.0, False)

# The frame: small panes in turn, as every window has.
n = 0
for x in np.arange(0, W, 40):
    for y0, y1 in ((8, 26), (H - 26, H - 8)):
        pane((X >= x + 1) & (X < x + 40) & (Y >= y0) & (Y < y1), ("b3182c", "1d49a8")[n % 2], .10)
        n += 1
    n += 1
for y in np.arange(30, H - 34, 41.2):
    for x0, x1 in ((8, 28), (W - 28, W - 8)):
        pane((X >= x0) & (X < x1) & (Y >= y) & (Y < y + 41.2), ("1d49a8", "b3182c")[n % 2], .10)
        n += 1
    n += 1

# --- light through all of it ---
edge = np.zeros(label.shape, bool)
edge[1:] |= label[1:] != label[:-1]
edge[:, 1:] |= label[:, 1:] != label[:, :-1]
soft = blur(edge.astype(float), 2.0)
lead = soft > .06
tones, clear = np.array(tones), np.array(clear)
near = blur(lead.astype(float), 7)
lean = Image.fromarray(fbm((H * S * 2, W * S * 2), (150, 26), rng, 4).astype(np.float32))
lean = np.asarray(lean.rotate(24, Image.BILINEAR))[H:H + H * S, W:W + W * S]
streak = lean * .7 + fbm(label.shape, 120, rng, 5) * .3
sunny = 1.30 * np.exp(-(R / 250) ** 1.3) + .40 * np.exp(-R / 700) + .20
glow = sunny + clear[label]
glass = tones[label] / 255
glass = glass ** 1.25
body = glow * (.42 + 1.02 * streak) * (1.06 - .62 * near)
out = glass * body[..., None]
out += (np.clip(glow - .95, 0, 1) * (1 - near) * .55)[..., None] * (glass * .5 + .5)
seeds = np.zeros(label.shape)
for _ in range(900):  # bubbles in the glass
    y, x = rng.integers(8, H * S - 8), rng.integers(8, W * S - 8)
    seeds[y:y + 3, x:x + rng.integers(2, 5)] = 1
out *= (1 + .30 * blur(seeds, .8))[..., None]
soot = np.asarray(Image.fromarray((paint * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.7)), float) / 255
out *= (1 - .90 * soot)[..., None]
black = label == 0
lead |= black
ridge = blur(lead.astype(float), 1.5)
rim = np.clip(ridge - np.roll(np.roll(ridge, 3, 0), 3, 1), 0, 1)
metal = np.array((.040, .040, .052)) + rim[..., None] * np.array((.17, .17, .20)) * .8
a = np.clip(blur(lead.astype(float), .8) * 1.5 - .25, 0, 1)[..., None]
out = out * (1 - a) + metal * a
out = shrink(out, S)
bright = np.clip(out - .62, 0, 2)
out = out + blur(bright, 9) * .55 + blur(bright, 42) * .34
out += blur(out, 90) * .03
out = 1 - np.exp(-out * 1.55)
out = out ** .90
save(out * 255, sys.argv[1])
