"""Draft 3, the Great Swell: a print from cherry wood, one block for every colour.

Colour lies flat between cut lines, except where the printer wiped the block by hand and it
runs out into the paper. The blocks never sit quite true on one another, and the grain of the
plank shows wherever a colour is large."""
import math
import sys

import numpy as np

from common import H, W, fbm, save, value_noise
from draft_kit import around, blur, fighter, fill, limb, rgb, shrink, smooth, stroke, turn

S = 2
SIZE = (H * S, W * S)
rng = np.random.default_rng(5)
Y, X = np.mgrid[0:H * S, 0:W * S] / S
BOX = (X > 30) & (X < W - 30) & (Y > 26) & (Y < H - 26)
KEY, PAPER = rgb("16233f"), rgb("f0e2c1")

# The plank: rings of a tree, cut lengthwise.
bend = fbm(SIZE, (120, 420), rng, 3)
knot = 90 * np.exp(-((X - 900) / 210) ** 2 - ((Y - 120) / 60) ** 2)
rings = np.sin((Y + bend * 150 + knot) * .62) * .5 + .5
grain = rings ** 3 * .6 + fbm(SIZE, (1.2, 90), rng, 2) * .5
mottle = fbm(SIZE, 7, rng, 3)
washi = fbm(SIZE, (4, 14), rng, 3)
paper = PAPER * (1 + .07 * (washi - .5))[..., None]
for _ in range(260):  # fibres in the sheet
    x, y, t = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(0, 3.1)
    n = rng.uniform(5, 18)
    q = stroke(smooth([(x, y), (x + n * math.cos(t), y + n * math.sin(t)),
                       (x + 2 * n * math.cos(t + .5), y + 2 * n * math.sin(t + .5))], 4, False), .6, 1)
    paper[np.repeat(np.repeat(q, S, 0), S, 1)] *= .955
out = paper.copy()
key = np.zeros(SIZE, bool)


def ink(mask, colour, amount=1.0, off=(0, 0), show=.16):
    """Print one block. `amount` may be a picture: that is the wiping."""
    box = around(mask, 8)
    m = np.roll(np.roll((mask & BOX)[box], int(off[1] * S), 0), int(off[0] * S), 1).astype(float)
    m = blur(m, .8)
    share = amount if np.isscalar(amount) else np.broadcast_to(amount, SIZE)[box]
    a = m * share * (1 - show * grain[box]) * (.93 + .14 * mottle[box])
    out[box] += (rgb(colour) - out[box]) * np.clip(a, 0, 1)[..., None]


def lines(mask):
    """Cut `mask` into the key block, and print it at the very end."""
    global key
    key |= mask & BOX


def edge_of(mask, width=2.0):
    box, rim = around(mask, 16), np.zeros(SIZE, bool)
    rim[box] = (blur(mask[box].astype(float), width * S * .5) > .06) & ~mask[box]
    return rim


def shape(mask, colour, width=2.2, amount=1.0, off=(.7, .5)):
    """A thing with its outline, standing in front of all that is printed so far."""
    rim = edge_of(mask, width)
    whole = mask | rim
    key[whole] = False
    out[whole] = paper[whole]
    ink(mask | rim, colour, amount, off)
    lines(rim)


# --- sky: red wiped down from the top, the sun, long clouds left as bare paper ---
sun = np.hypot(X - 905, Y - 262) < 122
ink(BOX, "dd4b2c", np.clip(1.02 - (Y - 20) / 215, 0, 1) ** 1.25)
ink(BOX, "efb16a", np.clip((Y - 130) / 330, 0, 1) * .75)
bands = [(560, 1262, 190, 13), (700, 1190, 214, 8), (480, 1010, 300, 11), (860, 1262, 322, 9), (560, 830, 128, 8)]
cloud = np.zeros(SIZE, bool)
for a, b, y, r in bands:
    cloud |= fill([limb((a, y), (b, y), r, r)], S)
    cloud |= fill([limb((a + 60, y + r * 1.7), (b - 120, y + r * 1.7), r * .8, r * .8)], S)
ink(sun & ~cloud, "d2301f", 1, (1, 1))
ink(cloud, "f6ead0", .9)
lines(edge_of(cloud, .9) & sun)

# --- far shore and sails ---
x = np.linspace(20, 1270, 80)
shore = np.vstack([np.stack([x, 424 - 34 * np.exp(-((x - 1130) / 120) ** 2) - 20 * np.exp(-((x - 1010) / 60) ** 2)
                             - 16 * np.exp(-((x - 640) / 90) ** 2)], 1), [(1270, 500), (20, 500)]])
ink(fill([shore], S), "5c7f93", np.clip(1.15 - (Y - 380) / 60, .1, 1))


def sea(top, tone, light, seed, gap=15, depth=210, lead=2.3):
    """A swell: its line, its body, and the hollows running down along it."""
    r = np.random.default_rng(seed)
    xs = np.linspace(16, W - 16, 240)
    ys = np.array([top(v) for v in xs])
    body = fill([np.vstack([np.stack([xs, ys], 1), [(W - 16, H), (16, H)]])], S)
    base = np.interp(X[0], xs, ys)
    d = Y - base[None]
    shape(body, tone, lead)
    ink(body, "0e2c52", np.clip((d - 40) / depth, 0, .85))
    slope = np.gradient(ys, xs)
    y = 9.0
    while y < 230:
        ph = r.uniform(0, 6.3)
        flat = 1 - y / 300
        wide = 1.2 + 4.6 * np.clip(np.sin(xs * .0125 + ph + y * .03) * .5 + .5, 0, 1) ** 2 * flat
        c = ys * flat + (1 - flat) * ys.mean() + y + slope * 10 + 3 * np.sin(xs * .03 + ph)
        c0, w0 = np.interp(X[0], xs, c), np.interp(X[0], xs, wide)
        on = (np.sin(xs * .021 + ph * 2) > -.72).astype(float)
        w0 = w0 * np.interp(X[0], xs, np.convolve(on, np.ones(9) / 9, "same"))
        ink((np.abs(Y - c0[None]) < w0[None] / 2) & body, light, .92, show=.05)
        y += gap * (1 + y / 160)
    return base


def claw(at, ang, n, bend, solid, forks=2):
    """A finger of foam: it hooks over and splits at the end."""
    p, t = np.array(at, float), ang
    w = n * .24
    for i in range(5):
        t += bend / 5
        q = p + n / 5 * np.array((math.cos(t), math.sin(t)))
        solid.append(limb(p, q, w * (1 - i * .17), w * (.83 - i * .17)))
        if forks and i in (1, 3):
            for s in (-1, 1):
                claw(q, t + s * .8, n * .46, bend * .9 + s * .3, solid, forks - 1 if i == 1 else 0)
        p = q


def foam(curve, sizes, out_side, seed, reach=1.0):
    r = np.random.default_rng(seed)
    solid = []
    curve = np.asarray(curve, float)
    for i, c in enumerate(curve):
        tangent = curve[min(i + 1, len(curve) - 1)] - curve[max(i - 1, 0)]
        tangent = tangent / max(1e-6, np.hypot(*tangent))
        n = np.array((-tangent[1], tangent[0])) * out_side
        a = math.atan2(n[1], n[0])
        rad = sizes[min(i, len(sizes) - 1)]
        solid.append(limb(c - tangent * 4, c + tangent * 4, rad * r.uniform(.7, 1.0), rad * r.uniform(.7, 1.0)))
        claw(c + n * rad * .4, a + r.uniform(-.35, .35), rad * r.uniform(1.4, 2.3) * reach,
             r.uniform(.5, 1.2), solid)
    m = fill(solid, S)
    m |= blur(m.astype(float), 4.5 * S) > .50  # no holes: a block has no crumbs
    shape(m, "f7efdb", 1.7, .9)
    ink(shifted(m, -4, -6) & m & ~shifted(m, 5, 7), "a9c9cc", .8)


def shifted(m, dx, dy):
    return np.roll(np.roll(m, dy * S, 0), dx * S, 1)


far_line = sea(lambda v: 446 + 7 * math.sin(v * .021) + 4 * math.sin(v * .047), "4c8a9d", "cfe0cf", 1, 13)

# --- the swell that is about to break ---
back = smooth([(-30, 620), (10, 440), (70, 285), (160, 160), (270, 92), (380, 88), (468, 132), (506, 212)], 14, False)
face = smooth([(600, 690), (430, 640), (322, 556), (268, 452), (270, 350), (322, 268), (410, 222), (500, 214)], 14, False)
body = fill([np.vstack([back, face[::-1]])], S)
shape(body, "1c5480", 3.0)
ink(body, "0c2a50", np.clip((X - 40 - (Y - 90) * .12) / 420, 0, .8) * np.clip((Y - 60) / 300, 0, 1))
n = len(back)
fr = face[np.linspace(0, len(face) - 1, n).astype(int)]
for i, s in enumerate(np.linspace(.10, .92, 9)):
    mid = back * (1 - s) + fr * s
    t = np.linspace(0, 1, n)
    wide = (6.2 if i % 2 else 13.5) * (1 - t) ** .55 + .8
    d = np.gradient(mid, axis=0)
    d /= np.hypot(d[:, 0], d[:, 1])[:, None]
    nn = np.stack([-d[:, 1], d[:, 0]], 1) * wide[:, None] / 2
    ink(fill([np.vstack([mid + nn, (mid - nn)[::-1]])], S) & body, ("8fbcc4", "e3ead6")[i % 2], .95, show=.06)
ridge = back[int(n * .40):]
foam(ridge[::2], np.interp(np.arange(0, len(ridge), 2), [0, len(ridge) * .5, len(ridge)], [5, 22, 22]), 1, 3, 1.35)
lip = smooth([(500, 206), (470, 226), (420, 236), (372, 256)], 5, False)
foam(lip[::2], [17, 17, 16, 15, 13, 12, 10, 9, 7, 6], -1, 9, 1.7)
for _ in range(70):  # spray
    t = rng.uniform(0, 1)
    c = np.array((400, 90)) + np.array((rng.uniform(-150, 260), rng.uniform(-46, 190)))
    if body[int(c[1] * S), int(c[0] * S)]:
        continue
    shape(np.hypot(X - c[0], Y - c[1]) < rng.uniform(1.6, 4.4), "f7efdb", 1.2)


# --- boats ---
def boat(x, y, half, lean, hull="c98f45"):
    """A long open boat, its deck straight and level from stem to stern."""
    def at(q):
        return turn(q, (x, y), lean)
    low = [at([(-half, 0), (half * .96, 0), (half * 1.06, -28), (half * 1.17, -66), (half * 1.21, -64), (half * 1.10, -8),
               (half * .93, 34), (half * .70, 50), (-half * .82, 50), (-half * .98, 30), (-half * 1.10, -34),
               (-half * 1.06, -36)])]
    m = fill(low, S)
    shape(m, hull, 2.6)
    ink(m & fill([at([(-half * 1.2, 24), (half * 1.2, 24), (half * 1.2, 80), (-half * 1.2, 80)])], S), "8a5227", .75)
    for k in (12, 24, 37):
        lines(stroke(at([(-half * 1.0, k), (half * 1.02, k - 2)]), 1.4, S) & m)
    for u in np.arange(-half * .9, half * .95, 46):
        lines(stroke(at([(u, 12), (u + 4, 24)]), 1.3, S) & m)
        lines(stroke(at([(u + 22, 24), (u + 25, 37)]), 1.3, S) & m)
    rail = fill([at([(-half * 1.02, -7), (half * .99, -7), (half * .99, 4), (-half * 1.02, 4)])], S)
    shape(rail, "f0d28f", 2.0)
    return at


CREST = 512


def middle(v):
    return 604 - 92 * math.exp(-((v - 730) / 235) ** 2) + 26 * math.exp(-((v - 1130) / 120) ** 2) + 5 * math.sin(v * .03)


deck = boat(742, 476, 262, -2.5)
mast = deck([(-150, 0), (-150, -196), (-143, -196), (-143, 0)])
shape(fill([mast], S), "a8692f", 2.0)
flag = deck(smooth([(-143, -192), (-104, -198), (-70, -186), (-30, -192), (-34, -160), (-72, -154), (-106, -166),
                    (-143, -160)], 6))
flag_m = fill([flag], S)
shape(flag_m, "f7efdb", 2.0)
for i in range(4):
    a = deck([(-143, -186 + i * 9), (-30, -188 + i * 9), (-30, -184 + i * 9), (-143, -182 + i * 9)])
    ink(fill([a], S) & flag_m, "1c5480", .95)


def person(parts, dress, cloth):
    for name, polys in parts:
        code = next((c for k, c in dress.items() if name.startswith(k)), None)
        if code is None:
            continue
        m = fill([smooth(q, 3) if name in ("cloak", "coat", "torso") else q for q in polys], S)
        shape(m, code, 1.7 if name not in ("blade", "belt") else 1.3, off=(.5, .5))
        if name in ("coat", "torso", "arm_f", "arm_b"):
            ink(m & cloth[0], cloth[1], .95, show=.05)


dots = np.hypot((X + (np.floor(Y / 9) % 2) * 5) % 10 - 5, Y % 9 - 4.5) < 1.7
check = (np.floor(X / 6) + np.floor(Y / 6)) % 2 == 0
u = deck([(90, -6), (-64, -6)])
foe = fighter("high", u[0], 178, -1, "straw", coat=.26, flare=.12, wind=.3, stout=1.12)
prince = fighter("guard", u[1], 178, 1, "hair", coat=.22, flare=.14, sash=.36, wind=.8, stout=1.08)
person(foe, dict(arm="3c4a63", hand="efcda2", leg="d9ccb0", boot="4a3524", coat="3c4a63", torso="3c4a63", belt="d8a23c",
                 neck="efcda2", head="efcda2", hat="ddb25a", blade="f8f3e4", hilt="16233f"), (check, "aab7b6"))
person(prince, dict(arm="cf3423", hand="efcda2", leg="28324d", boot="4a3524", sash="f0c050", coat="cf3423", torso="cf3423",
                    belt="f0c050", neck="efcda2", head="efcda2", hat="16233f", blade="f8f3e4", hilt="16233f"),
       (dots, "f6e6c4"))
for parts, way in ((prince, 1), (foe, -1)):  # an eye and a mouth, two cuts each
    c = dict(parts)["head"][0].mean(0)
    lines(stroke([c + (way * 3, -1), c + (way * 7, -2)], 1.4, S) | stroke([c + (way * 5, 6), c + (way * 8, 5.5)], 1.1, S))

# --- the next boat, down in the trough ---
low = boat(1206, 560, 118, 5, "b9773a")
post = low([(-20, 0), (-20, -84), (-15, -84), (-15, 0)])
shape(fill([post], S), "a8692f", 1.8)
lamp = fill([smooth(low([(-34, -84), (0, -84), (6, -64), (0, -42), (-34, -42), (-40, -64)]), 5)], S)
shape(lamp, "f2c14e", 1.8)
for k in (-74, -63, -52):
    lines(stroke(low([(-39, k), (5, k)]), 1.0, S) & lamp)

sea(middle, "1f5c88", "a9cdca", 4, 14)
ends = [(v, middle(v)) for v in np.linspace(440, 592, 17)]
foam(ends, [3, 4, 5, 6, 7, 8, 8, 9, 9, 9, 8, 8, 7, 6, 5, 4, 3], -1, 12, 1.0)


def front(v):
    return 662 - 58 * math.exp(-((v - 190) / 120) ** 2) - 30 * math.exp(-((v - 960) / 150) ** 2) + 6 * math.sin(v * .023 + 1)


sea(front, "163f6d", "7fb0bd", 8, 13)
foam([(v, front(v)) for v in np.linspace(96, 266, 15)], [4, 7, 9, 11, 13, 14, 15, 15, 14, 12, 10, 9, 7, 5, 3], -1, 21, 1.2)
foam([(v, front(v)) for v in np.linspace(880, 1040, 15)], [3, 4, 6, 7, 8, 9, 10, 10, 9, 9, 8, 7, 6, 4, 3], -1, 31, 1.0)

# --- birds, the title slip, the key block and the edge of the print ---
for x, y, k in ((640, 86, 1.0), (706, 64, .8), (760, 104, .7), (1130, 120, .9), (1184, 98, .7)):
    q = smooth([(x - 26 * k, y - 8 * k), (x - 12 * k, y - 10 * k), (x, y), (x + 13 * k, y - 11 * k), (x + 28 * k, y - 6 * k)], 6, False)
    d = np.concatenate([q, (q + np.stack([np.zeros(len(q)), 6 * k * np.sin(np.linspace(0, math.pi, len(q)))], 1))[::-1]])
    shape(fill([d], S), "f7efdb", 1.4)
frame = BOX & ~((X > 32.5) & (X < W - 32.5) & (Y > 28.5) & (Y < H - 28.5))
key &= BOX
key |= frame
wear = value_noise(SIZE, 5, rng) * .6 + mottle * .4
a = blur(key.astype(float), .9) * np.where(wear < .16, .45, .96) * (1 - .10 * grain)
out += (KEY - out) * np.clip(a, 0, 1)[..., None]
save(shrink(out, S), sys.argv[1])
