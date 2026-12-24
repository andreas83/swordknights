"""Draft 2, the Paper Theatre: sheets of coloured paper, one behind the other, and a lamp.

Nothing is drawn. A sheet is cut, set at a distance from the sheet behind it and throws a real
shadow on that: soft when it stands far off, sharp when it lies close. The lamp hangs at the
back, so far is light and near is dark, which is the whole of the depth."""
import math
import sys

import numpy as np

from common import H, W, fbm, save
from draft_kit import blur, fighter, fill, limb, rgb, shrink, smooth, stroke

S = 2
SIZE = (H * S, W * S)
rng = np.random.default_rng(23)
Y, X = np.mgrid[0:H * S, 0:W * S] / S
LAMP = (742, 236)
far = np.hypot((X - LAMP[0]) * .82, Y - LAMP[1])
fibre = fbm(SIZE, (3, 9), rng, 2) * .5 + fbm(SIZE, 5, rng, 2) * .5
cloud = fbm(SIZE, 150, rng, 3)
out = np.ones(SIZE + (3,)) * rgb("fff3cf")
out *= (1.02 - .42 * np.clip(far / 760, 0, 1) ** 1.1)[..., None]


def shifted(m, dx, dy):
    return np.roll(np.roll(m, int(round(dy * S)), 0), int(round(dx * S)), 1)


def sheet(mask, colour, gap, glow=.0, dark=.55, tone=None):
    """Lay a cut sheet `gap` pixels above what is there. `glow` is lamp light coming through."""
    global out
    m = mask.astype(float)
    away_x, away_y = gap * .55, gap * .95
    for spread, weight in ((gap * .28 + .5, .60), (gap * .95 + 1.0, .40)):
        s = blur(shifted(m, away_x, away_y), spread * S)
        out *= (1 - dark * weight * s)[..., None]
    paper = np.ones(SIZE + (3,)) * rgb(colour) if tone is None else tone
    lit = 1.0 + .16 * (fibre - .5) + .10 * (cloud - .5)
    lit += glow * np.exp(-(far / 300) ** 1.4)
    paper = paper * lit[..., None]
    edge = np.clip(m - shifted(m, .9, .9), 0, 1)
    paper += (edge * .34)[..., None] * (255 - paper)
    under = np.clip(m - shifted(m, -.8, -.8), 0, 1)
    paper *= (1 - .22 * under)[..., None]
    out = np.where(mask[..., None], paper, out)


def leaf(c, ang, n, w):
    t = np.linspace(0, 1, 9)
    side = np.sin(math.pi * t ** .8) * w
    pts = np.concatenate([np.stack([t * n, side], 1), np.stack([t[::-1] * n, -side[::-1]], 1)[1:-1]])
    m = np.array(((math.cos(ang), -math.sin(ang)), (math.sin(ang), math.cos(ang))))
    return pts @ m.T + c


def bough(a, ang, n, w, polys, leaves, depth=0, droop=.0):
    """A branch that bends, forks and carries leaves, cut from the same sheet as its tree."""
    pts, p, t = [np.array(a, float)], np.array(a, float), ang
    steps = 6
    for i in range(steps):
        t += rng.normal(0, .13) + droop
        q = p + n / steps * np.array((math.cos(t), math.sin(t)))
        r = w * (1 - .8 * i / steps)
        polys.append(limb(p, q, r / 2, r * .42))
        if depth < 2 and i in (1, 2, 4):
            s = 1 if (i + depth) % 2 else -1
            bough(q, t + s * rng.uniform(.5, .95), n * rng.uniform(.45, .62), r * .62, polys, leaves,
                  depth + 1, droop)
        if leaves and (depth > 0 or i > 3):
            for s in (-1, 1):
                polys.append(leaf(q, t + s * rng.uniform(.5, 1.0), leaves * rng.uniform(.8, 1.3), leaves * .20))
        p = q
        pts.append(p)
    if leaves:
        polys.append(leaf(p, t, leaves * 1.3, leaves * .22))


def tree(x, base, h, w, leaves, lean=0.0, first=.36, n=6):
    polys = [smooth([(x - w * 1.3, base), (x - w * .52, base - h * .16), (x - w * .4 + lean * .5, base - h * .5),
                     (x - w * .22 + lean, base - h), (x + w * .22 + lean, base - h),
                     (x + w * .4 + lean * .5, base - h * .5), (x + w * .52, base - h * .16),
                     (x + w * 1.4, base)], 8)]
    for i in range(n):
        s = first + (1 - first) * i / n
        side = 1 if i % 2 else -1
        bough((x + lean * s, base - h * s), -math.pi / 2 + side * rng.uniform(.75, 1.25),
              h * rng.uniform(.26, .36) * (1.15 - .5 * s), w * .42, polys, leaves)
    return polys


def hills(y, height, k, phase):
    x = np.linspace(-10, W + 10, 90)
    top = y - height * (np.sin(x * k + phase) * .6 + np.sin(x * k * 2.3 + phase * 2) * .4)
    return np.vstack([np.stack([x, top], 1), [(W + 10, H + 10), (-10, H + 10)]])


def castle(x, base, s):
    """Towers with pointed roofs; the windows are cut out, so the lamp shows in them."""
    solid, holes = [], []
    for dx, w, h, cap in ((-120, 44, 120, 60), (-64, 60, 176, 78), (0, 74, 250, 104), (70, 50, 150, 70),
                          (118, 38, 100, 54)):
        a, b, t = x + (dx - w / 2) * s, x + (dx + w / 2) * s, base - h * s
        solid.append([(a, base + 90), (a, t), (b, t), (b, base + 90)])
        solid.append([(a - 7 * s, t), ((a + b) / 2, t - cap * s), (b + 7 * s, t)])
        solid.append([((a + b) / 2 - .8, t - cap * s + 4), ((a + b) / 2 - .8, t - cap * s - 22 * s),
                      ((a + b) / 2 + 16 * s, t - cap * s - 15 * s), ((a + b) / 2 + .8, t - cap * s - 8 * s)])
        for row in range(int(h * s / 46)):
            c, y = (a + b) / 2, t + 16 * s + row * 44 * s
            r = 4.6 * s
            holes.append([(c - r, y + 20 * s), (c - r, y + 6 * s), (c, y - 3 * s), (c + r, y + 6 * s), (c + r, y + 20 * s)])
    solid.append([(x - 120 * s, base + 90), (x - 120 * s, base - 62 * s), (x + 118 * s, base - 62 * s),
                  (x + 118 * s, base + 90)])
    for i in range(10):
        a = x - 110 * s + i * 23 * s
        solid.append([(a, base - 60 * s), (a, base - 74 * s), (a + 12 * s, base - 74 * s), (a + 12 * s, base - 60 * s)])
    return fill(solid, S) & ~fill(holes, S)


# --- from the lamp to the eye ---
sheet(np.hypot(X - LAMP[0], Y - LAMP[1]) < 148, "fffbe6", 9, .10, .30)
sheet(fill([hills(470, 40, .0062, .4)], S), "dbe5ae", 10, .10, .40)
sheet(castle(746, 430, 1.02) | fill([hills(500, 34, .0051, 2.2)], S), "a9cf97", 12, .16, .45)
wood = []
for x, h in ((66, 430), (300, 390), (505, 330), (1012, 350), (1180, 420)):
    wood += tree(x, 640, h, 17, 13, rng.uniform(-16, 16))
sheet(fill(wood + [hills(560, 26, .0083, 1.0)], S), "6db383", 14, .14, .50)
wood = []
for x, h, lean in ((176, 560, 22), (424, 470, -14), (1100, 590, -26)):
    wood += tree(x, 700, h, 28, 17, lean, .40)
sheet(fill(wood + [hills(612, 20, .011, 3.0)], S), "35906f", 17, .10, .55)

# --- the stage: two folded boxes and the stair that stands up between them ---
LOW, HIGH, X0, X1 = 584, 446, 446, 806


def grass(x0, x1, y, seed):
    r = np.random.default_rng(seed)
    polys = []
    for x in np.arange(x0 + 5, x1 - 5, 5.5):
        n = r.uniform(7, 19)
        polys.append([(x - 2.2, y + 3), (x + r.uniform(-7, 7), y - n), (x + 2.2, y + 3)])
    return fill(polys, S)


def cut_front(x0, x1, y):
    """A box front with a pattern of leaves cut out; the sheet behind shows through."""
    solid = fill([[(x0, y), (x1, y), (x1, H + 20), (x0, H + 20)]], S)
    holes = []
    for i, x in enumerate(np.arange(x0 + 40, x1 - 30, 58)):
        for row in range(int((H - y) / 74) + 1):
            c = np.array((x + (row % 2) * 29, y + 62 + row * 74))
            if c[0] < x1 - 26 and c[1] < H + 10:
                for a in range(4):
                    holes.append(leaf(c + 5 * np.array((math.cos(a * math.pi / 2), math.sin(a * math.pi / 2))),
                                      a * math.pi / 2, 18, 5.2))
    return solid & ~fill(holes, S)


back = fill([[(-9, LOW + 20), (X0 - 8, LOW + 20), (X0 - 8, 800), (-9, 800)], [(X1 + 8, HIGH + 20), (1300, HIGH + 20),
              (1300, 800), (X1 + 8, 800)]], S)
sheet(back, "d9b04a", 12, 0, .5)
sheet(grass(-9, X0, LOW, 1) | grass(X1, 1290, HIGH, 2), "2a7d62", 5, .06, .4)
sheet(cut_front(-9, X0, LOW) | cut_front(X1, 1290, HIGH), "17584f", 9, .05, .55)
lip = fill([[(-9, LOW - 1), (X0, LOW - 1), (X0, LOW + 13), (-9, LOW + 13)],
            [(X1, HIGH - 1), (1290, HIGH - 1), (1290, HIGH + 13), (X1, HIGH + 13)]], S)
sheet(lip, "9fce8c", 3, .10, .45)

# The stair: one strip, folded there and back, cream because it is the thing to use.
steps = 4
run, rise = (X1 - X0) / steps, (LOW - HIGH) / steps
for i in range(steps):
    a, y = X0 + i * run, LOW - i * rise
    top = y - rise
    side = fill([[(a, 760), (a, top), (a + run, top), (a + run, 760)]], S)
    holes = []
    for row in range(5):  # the boxes' pattern again, half as large
        c = np.array((a + run / 2, LOW + 22 + row * 34 - (steps - i - 1) * 0))
        for q in range(4):
            t = q * math.pi / 2
            holes.append(leaf(c + 3 * np.array((math.cos(t), math.sin(t))), t, 12, 3.6))
    side &= ~fill(holes, S)
    shade = 1 - .50 * np.clip((Y - top - 20) / 230, 0, 1) - .10 * np.clip((X - a) / run, 0, 1)
    tone = np.ones(SIZE + (3,)) * rgb("eadfc0") * shade[..., None]
    for d in range(1, 4):  # the creases it lies flat on
        yy = top + d * rise * 1.0
        dash = (np.abs(Y - yy) < .8) & (np.floor(X / 7) % 2 == 0)
        tone[dash] *= .72
    sheet(side, "eadfc0", 5, 0, .5, tone)
    tread = fill([[(a - 1, top), (a + 15, top - 9), (a + run + 13, top - 9), (a + run - 1, top)]], S)
    sheet(tread, "fffaf0", 2, .05, .3)

# The tab that pulls it up, half way out of its slot.
sheet(stroke([(250, 652), (398, 652)], 5, S), "0b2f2d", 0, 0, 0)
tab = fill([smooth([(232, 634), (330, 634), (376, 638), (376, 668), (330, 672), (232, 672)], 6)], S)
arrow = fill([[(252, 653), (276, 638), (276, 648), (318, 648), (318, 658), (276, 658), (276, 668)]], S)
sheet(tab & ~arrow, "f0b63a", 7, 0, .55)


# --- the people: jointed sheets, a brass pin in every joint ---
def person(parts, dress, pins, pleats):
    for name, polys in parts:
        code = next((c for k, c in dress.items() if name.startswith(k)), None)
        if code is None:
            continue
        m = fill(polys, S)
        tone = np.ones(SIZE + (3,)) * rgb(code)
        if name in ("coat", "cloak"):
            q = np.vstack(polys)
            top = np.array((q[:, 0].mean(), q[:, 1].min() - 50))
            fan = np.floor(np.arctan2(X - top[0], Y - top[1]) * pleats) % 2
            tone *= (1 - .20 * fan)[..., None]
        if name == "torso":
            q = np.vstack(polys)
            tone *= (1 - .15 * (X > q[:, 0].mean() + (Y - q[:, 1].mean()) * -.15))[..., None]
        sheet(m, code, 2.6 if name not in ("blade", "belt", "hat", "head") else 1.8, 0, .5, tone)
    for c in pins:
        d = np.hypot(X - c[0], Y - c[1])
        sheet(d < 4.0, "d8a02c", 1.2, 0, .5)
        global out
        out = np.where((np.hypot(X - c[0] + 1.2, Y - c[1] + 1.2) < 1.3)[..., None], rgb("fff2b8"), out)


def pins(parts, names):
    """Limbs start with nine points round the joint they turn on."""
    found = []
    table = dict(parts)
    for n, which in names:
        found.append(table[n][which][:9].mean(0))
    return found


foe = fighter("parry", (972, HIGH), 262, -1, "sallet", coat=.22, flare=.10, cloak=.44, wind=.2)
prince = fighter("leap", (688, 372), 262, 1, "hair", coat=.16, flare=.14, sash=.40, wind=.75)
person(foe, dict(cloak="131f3c", arm_b="1d2f58", hand="efd0a6", leg="16223f", boot="0d1528", coat="28407a",
                 torso="30508f", belt="e0b040", neck="c99f74", head="efd0a6", hat="b9c6cf", blade="f4f8f8",
                 hilt="e0b040", arm_f="3a5ea5"), pins(foe, [("leg_f", 1), ("arm_f", 0), ("arm_f", 1)]), 9)
person(prince, dict(arm_b="931a20", hand="f3d3aa", leg="5a1822", boot="341016", sash="f6c445", coat="c92a26",
                    torso="df3a2e", belt="f6c445", neck="d9ab7f", head="f3d3aa", hat="2a1512", blade="f8fbfb",
                    hilt="e0b040", arm_f="ef5140"),
       pins(prince, [("leg_f", 1), ("leg_b", 1), ("arm_f", 0), ("arm_f", 1)]), 10)

# A few leaves in the air.
for x, y, a in ((560, 214, .5), (884, 160, 2.2), (456, 330, 1.2), (902, 336, 2.9), (610, 130, .1), (1010, 104, 1.0)):
    sheet(fill([leaf(np.array((x, y)), a, 26, 6)], S), "e98a2e", 9, 0, .3)

# --- the nearest sheet: a hole in a dark wood to look through ---
wood = []
wood += tree(-6, 760, 900, 62, 30, 26, .34, 5)
wood += tree(1290, 760, 940, 66, 30, -30, .74, 4)
for x in list(np.arange(-20, 196, 17)) + list(np.arange(1090, 1300, 17)):
    n = 54 + 60 * abs(x - 660) / 640 + rng.uniform(-14, 26)
    t = -math.pi / 2 + rng.uniform(-.4, .4)
    wood.append(leaf(np.array((x, 742.0)), t, n, n * .10))
for x in np.arange(-10, 1300, 30):
    for _ in range(2):
        n = 22 + 58 * (abs(x - 700) / 640) ** 1.6 + rng.uniform(0, 26)
        wood.append(leaf(np.array((x + rng.uniform(-9, 9), -8.0)), math.pi / 2 + rng.uniform(-.7, .7), n + 12, 7))
sheet(fill(wood, S), "0d3535", 26, 0, .62)

out = shrink(out, S)
halo = np.exp(-(shrink(far, S) / 330) ** 1.5)
out += halo[..., None] * np.array((26, 20, 4))
save(out, sys.argv[1])
