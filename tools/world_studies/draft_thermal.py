"""Draft 6, the Cold Watch: what a heat camera sees of a works at night.

There is no light in this world and so no shade. There is one number at every point, its
warmth, and a scale from black through violet and orange to white that turns it into colour.
Everything here is therefore painted in degrees."""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw

from common import H, W, fbm, font, save
from draft_kit import blur, fighter, fill, limb, rgb, smooth

rng = np.random.default_rng(37)
Y, X = np.mgrid[0:H, 0:W].astype(float)
SIZE = (H, W)
LOW, HIGH = -12.0, 41.0


def soft(polys, r=1.0):
    return blur(fill(polys, 2).reshape(H, 2, W, 2).mean((1, 3)), r)


def lay(mask, degrees):
    global heat
    heat = heat + (degrees - heat) * mask


def box(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


# --- the night sky and the works, coldest first ---
heat = -11 + 5.0 * np.clip((Y - 40) / 420, 0, 1) + 2.5 * (fbm(SIZE, 180, rng, 4) - .5)
for x0, x1, y0, t in ((-10, 130, 250, -5.5), (600, 700, 150, -5.0), (700, 850, 236, -5.6), (1010, 1100, 92, -4.8), (1100, 1290, 206, -5.6)):
    lay(soft([box(x0, y0, x1, 620)], 1.6), t + 1.4 * (fbm(SIZE, 60, rng, 3) - .5))
    for x in np.arange(x0 + 16, x1 - 14, 25):
        for y in np.arange(y0 + 20, 420, 34):
            if rng.random() < .30:
                lay(soft([box(x, y, x + 10, y + 15)], 1.4), rng.uniform(1, 12))

# The near wall: iron plates, warmer where the pipe runs along them.
wall = soft([box(478, 122, 1290, 600)], 1.0)
plates = 6.0 + 1.6 * (fbm(SIZE, 40, rng, 4) - .5) + 5.0 * np.exp(-np.clip(Y - 150, 0, 999) / 55)
plates -= 2.8 * (np.exp(-((X - 478) % 116 / 1.8) ** 2) + np.exp(-((Y - 358) / 1.8) ** 2))
rivet = np.hypot((X - 478 + 9) % 116 - 9 - 9, (Y - 150) % 23 - 11) < 2.4
plates += 1.6 * blur(rivet.astype(float), .8)
lay(wall, plates)

# --- the furnace, and the steam that leaves it ---
body = soft([smooth([(62, 566), (62, 300), (84, 250), (168, 228), (252, 250), (274, 300), (274, 566)], 6)], 1.5)
round_ = np.clip(1 - ((X - 168) / 112) ** 2, 0, 1) ** .5
lay(body, 7 + 15 * round_ + 5 * (fbm(SIZE, 30, rng, 4) - .5))
for y in (292, 360, 430, 500):
    lay(soft([limb((64, y), (272, y), 5, 5)], 1.2) * body, 9 + 9 * round_)
door = soft([smooth([(110, 536), (110, 440), (134, 408), (202, 408), (226, 440), (226, 536)], 6)], 1.2)
lay(blur(door, 16) * .8, 30)
lay(door, 35)
flame = fbm(SIZE, (70, 18), rng, 4)
lay(soft([smooth([(122, 526), (122, 446), (142, 420), (194, 420), (214, 446), (214, 526)], 6)], 2), 37 + 9 * (flame - .35))
for x in (140, 168, 196):
    lay(soft([box(x - 2.5, 416, x + 2.5, 530)], .8), 24)
lay(soft([box(144, 124, 192, 246)], 1.4), 11 + 13 * np.clip(1 - ((X - 168) / 26) ** 2, 0, 1) ** .5)
warp_x = X + 60 * (fbm(SIZE, 90, rng, 4) - .5)
rise = np.clip((126 - Y) / 170, 0, 1)
drift = 168 + 520 * rise ** 1.05
plume = np.exp(-((warp_x - drift) / (22 + 150 * rise)) ** 2) * np.clip((130 - Y) / 8, 0, 1)
puffs = fbm(SIZE, 52, rng, 5)
lay(np.clip(blur(plume, 5) * (1.9 * puffs - .12), 0, 1) * (1 - .5 * rise), 29)

# --- the hot pipe overhead: something to hang from, and hard to touch ---
PIPE = 92
run = [((274, PIPE + 206), (366, PIPE + 206)), ((366, PIPE + 206), (366, PIPE)), ((366, PIPE), (1290, PIPE))]
halo = soft([limb(a, b, 26, 26) for a, b in run], 14)
heat += halo * 6.5
pipe = soft([limb(a, b, 13, 13) for a, b in run], 1.0)
core = np.clip(1 - ((Y - PIPE + 2) / 14) ** 2, 0, 1) ** .5
lay(pipe, 21 + 13 * np.where(X > 380, core, .75) - 7 * np.clip((X - 380) / 900, 0, 1))
for x in (470, 640, 810, 980, 1150):  # flanges and their hangers, which draw the heat off
    lay(soft([box(x - 7, PIPE - 20, x + 7, PIPE + 20)], 1.0), 19)
    lay(soft([box(x - 1.6, -5, x + 1.6, PIPE - 20)], .8), 6 + 12 * np.clip(Y / 72, 0, 1) ** 2)
leak = np.exp(-((X - 1062 - 14 * np.sin(Y * .05) * np.clip((Y - 106) / 90, 0, 1)) / (3 + np.clip(Y - 106, 0, 200) * .16)) ** 2)
lay(leak * (Y > 102) * np.exp(-np.clip(Y - 106, 0, 999) / 62) * (.45 + .8 * puffs), 30)

# --- the quay: two iron floors, and black water between them ---
FLOOR, PIT = 566, (318, 470)
lay((Y > 604) * 1.0, -10.5 + 1.2 * np.sin(Y * .8 + 3 * np.sin(X * .02)) * np.clip((Y - 604) / 60, 0, 1))
floor = soft([box(-10, FLOOR, PIT[0], 640), box(PIT[1], FLOOR, 1290, 730)], 1.0)
grid = -2.0 * np.exp(-((X - 20) % 58 / 1.5) ** 2) - 2.2 * np.exp(-((Y - 600) / 1.6) ** 2)
lay(floor, 2.4 + 2.2 * (fbm(SIZE, (12, 60), rng, 4) - .5) + grid - 3.2 * np.clip((Y - FLOOR) / 150, 0, 1))
lay(soft([box(-10, FLOOR, PIT[0], FLOOR + 9), box(PIT[1], FLOOR, 1290, FLOOR + 9)], .8), 10.5)
for x in (40, 150, 262):
    lay(soft([box(x, 640, x + 20, 730)], 1), -6.5)
heat += 9 * np.exp(-((X - 168) / 90) ** 2 - ((Y - FLOOR) / 22) ** 2) * floor

# --- the marks heat leaves ---
def sole(x, degrees):
    """A footprint on the quay seen nearly edge on, and what it warms around it."""
    near = np.exp(-((X - x) / 20) ** 2 - ((Y - FLOOR - 6) / 8) ** 2)
    heat[:] = heat + (degrees - heat) * np.clip(near * 1.15, 0, 1) * (Y > FLOOR - 1)


for i, x in enumerate((36, 96, 158, 222, 284)):
    sole(x, 11 + 3.2 * i)
for i, x in enumerate((502, 556, 610)):
    sole(x, 27 + 2.2 * i)
for i, x in enumerate((1262, 1222, 1180, 1140, 1100, 1070)):
    sole(x, 12 + 3.6 * i)
# A hand was laid on the wall there, not long ago.
palm = np.array((1166.0, 300.0))
hand = [np.stack([palm[0] + 9 * np.cos(np.linspace(0, 6.3, 20)), palm[1] + 11 * np.sin(np.linspace(0, 6.3, 20))], 1)]
for a, n in ((-150, 15), (-112, 23), (-92, 25), (-72, 23), (-48, 18)):
    t = math.radians(a)
    c = palm + 7 * np.array((math.cos(t), math.sin(t)))
    hand.append(limb(c, c + n * np.array((math.cos(t), math.sin(t))), 3.6, 3.0))
lay(soft(hand, 2.6), 27)


# --- the people ---
def person(parts, warm, fold):
    everyone = soft([q for _, ps in parts for q in ps], 1.0)
    edge = blur(everyone, 5)
    creases = fbm(SIZE, (34, 11), rng, 4)
    for name, polys in parts:
        t = next((v for k, v in warm.items() if name.startswith(k)), None)
        if t is None:
            continue
        m = soft(polys, .9)
        inner = np.clip(blur(m, 7) * 1.55 - .35, 0, 1) if name not in ("blade", "hilt", "belt", "hand_f", "hand_b") else 1
        lay(m, t[0] + (t[1] - t[0]) * inner * (1 - fold + 2 * fold * creases) * np.clip(edge * 1.3 - .2, .35, 1))


foe = fighter("guard", (1000, FLOOR), 384, -1, "sallet", coat=.24, flare=.10, cloak=.40, wind=.15, stout=1.08)
prince = fighter("guard", (648, FLOOR), 384, 1, "hair", coat=.15, flare=.12, sash=.30, wind=.8, stout=1.04)
person(foe, dict(cloak=(-4.5, -2.0), arm=(-3.5, 1.5), hand=(8, 14), leg=(-4.5, 0), boot=(4, 9), coat=(-4, 0), torso=(-3.5, 2.5),
                 belt=(-6, -6), neck=(4, 9), head=(9, 17), hat=(-6, -4), blade=(-11.5, -11.5), hilt=(-8, -8)), .35)
person(prince, dict(arm=(19, 35), hand=(34, 36), leg=(17, 34), boot=(14, 25), sash=(9, 12), coat=(17, 32), torso=(21, 40),
                    belt=(15, 15), neck=(33, 38), head=(33, 40), hat=(24, 31), blade=(-11.5, -11.5), hilt=(2, 2)), .42)
c = dict(prince)["head"][0].mean(0)
lay(np.exp(-((X - c[0] - 13) / 4.5) ** 2 - ((Y - c[1] - 1) / 2.6) ** 2) * .5, 41)
# Where the blades meet, iron that was as cold as the night is white for a moment.
a, b = (dict(q)["blade"][0] for q in (prince, foe))
a0, a1, b0, b1 = a[0], a[2], b[0], b[2]
k = np.linalg.solve(np.stack([a1 - a0, b0 - b1], 1), b0 - a0)[0]
hit = a0 + (a1 - a0) * k
near = np.exp(-np.hypot(X - hit[0], Y - hit[1]) / 30)
blades = soft([a, b], .9)
heat += blades * near * 52
lay(np.exp(-(np.hypot(X - hit[0], Y - hit[1]) / 9) ** 2), 41)
for i in range(46):
    t, v = rng.uniform(-2.9, .1), rng.uniform(14, 104) ** 1.0
    p = hit + np.array((math.cos(t) * v, math.sin(t) * v * .8 + v * v * .0042))
    way = np.array((math.cos(t), math.sin(t) * .8 + v * .0084)) * rng.uniform(2, 7)
    lay(np.clip(soft([limb(p - way, p + way, .8, 1.5)], .7) * 1.2, 0, 1), 40 - v * .13)

# Breath: his is plain to see, the other's is all that gives him away.
for q, way, t, n in ((prince, 1, 24, .8), (foe, -1, 13, .55)):
    c = dict(q)["head"][0].mean(0)
    px = (X - c[0] - way * 23) * way
    cone = np.exp(-((Y - c[1] - 9 + px * .16) / (4 + np.clip(px, 0, 99) * .24)) ** 2) * (px > 0) * np.exp(-px / 34)
    lay(np.clip(blur(cone, 1.5) * (puffs * 1.9 - .2), 0, 1) * n, t)

# --- heat is mirrored: by the wet iron a little, by the water a little more ---
mirror = np.zeros(SIZE)
for y in range(FLOOR + 8, H):
    src = int(FLOOR - (y - FLOOR) * 1.9)
    if src >= 0:
        s = 5 * math.sin(y * .7) * (y - FLOOR) / 90
        mirror[y] = np.roll(np.clip(heat[src] - 8, 0, 40), int(s))
mirror = blur(mirror, 3.5)
heat += mirror * np.where((X > PIT[0]) & (X < PIT[1]) | (Y > 640) & (X < PIT[0]), .42, .26) * np.clip((Y - FLOOR - 6) / 10, 0, 1)

# --- the camera ---
heat = blur(heat, 1.15)
coarse = Image.fromarray(rng.normal(0, 1, (H // 2, W // 2)).astype(np.float32)).resize((W, H), Image.BICUBIC)
heat += np.asarray(coarse) * .42 + rng.normal(0, .30, (1, W)) + rng.normal(0, .10, (H, 1))
k = np.clip((heat - LOW) / (HIGH - LOW), 0, 1)
STOPS = [(0, "05030f"), (.10, "150b3c"), (.22, "3a1072"), (.36, "7d1483"), (.50, "c42a6b"), (.63, "ee5a2e"), (.76, "fb9a1d"),
         (.88, "fdd84a"), (1, "fffde8")]
at = [s for s, _ in STOPS]
ramp = np.stack([rgb(c) for _, c in STOPS])
out = np.stack([np.interp(k, at, ramp[:, i]) for i in range(3)], 2)
out += blur(np.clip(out - 150, 0, 255), 12) * .16

# Its display: the scale, a frame, the one point it measures.
pic = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))
d = ImageDraw.Draw(pic)
pale = (226, 222, 236)
for y in range(150, 471):
    c = tuple(int(np.interp((470 - y) / 320, at, ramp[:, i])) for i in range(3))
    d.line([(1236, y), (1249, y)], fill=c)
d.rectangle((1235, 149, 1250, 471), outline=pale)
for t in (-10, 0, 10, 20, 30, 40):
    y = 470 - 320 * (t - LOW) / (HIGH - LOW)
    d.line([(1229, y), (1234, y)], fill=pale)
    d.text((1225, y), str(t), font=font("DejaVuSansMono", 12), fill=pale, anchor="rm")
for x, sx in ((22, 1), (W - 22, -1)):
    for y, sy in ((22, 1), (H - 22, -1)):
        d.line([(x, y), (x + sx * 26, y)], fill=pale, width=2)
        d.line([(x, y), (x, y + sy * 26)], fill=pale, width=2)
c = np.vstack(dict(prince)["torso"]).mean(0)
for a in (0, 90, 180, 270):
    u = np.array((math.cos(math.radians(a)), math.sin(math.radians(a))))
    d.line([tuple(c + u * 7), tuple(c + u * 17)], fill=(20, 8, 40), width=2)
d.text((40, 34), "36.9°C", font=font("DejaVuSansMono-Bold", 24), fill=pale)
save(pic, sys.argv[1])
