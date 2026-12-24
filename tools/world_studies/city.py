"""World 5, City Night, as a game of 2000: few triangles, coarse textures, fog, dither.

A renderer of that year in miniature. What gives the year away is done on purpose:
corners snap to whole pixels, textures slide across their triangles because nothing
corrects them for perspective, light is worked out at the corners only, and the picture
has five bits a colour with a dither over it.
"""
import math
import sys

import numpy as np
from PIL import Image, ImageDraw

from common import H, POSES, W, font, save

w, h = 512, 288
rng = np.random.default_rng(3)
FOG = np.array([38, 26, 66.0])
frame = np.zeros((h, w, 3)) + FOG
depth = np.full((h, w), 1e9)
EYE = np.array([-3.1, 2.35, -4.9])
LOOK = np.array([2.6, 1.05, 1.6])
LAMPS = [((x, 3.4, 2.6), (255, 190, 110), 3.6) for x in (-1, 5, 11, 17)] + \
        [((1.5, 2.2, 5.6), (255, 40, 140), 4.6), ((8.0, 3.0, 5.6), (40, 220, 255), 4.4)]


def tex(kind):
    t = rng.integers(-14, 14, (32, 32, 1)) * np.ones((1, 1, 3))
    if kind == "tile":
        t += (92, 92, 112)
        t[::8] -= 34
        t[:, ::8] -= 34
    elif kind == "brick":
        t += (104, 58, 62)
        for r in range(0, 32, 8):
            t[r] -= 40
            t[r:r + 8, (r // 8 % 2) * 8::16] -= 40
    elif kind == "tower":
        t += (26, 26, 52)
        for r in range(2, 32, 6):
            for c in range(2, 32, 5):
                t[r:r + 3, c:c + 3] += (190, 160, 70) if rng.random() < .42 else (8, 10, 30)
    elif kind == "train":
        t += (120, 128, 150)
        t[8:20, 3:29] = (255, 226, 150)
        t[8:20, 15:17] = (70, 74, 96)
        t[12:20, 6:10] = (60, 40, 50)
        t[11:20, 21:25] = (40, 46, 70)
        t[24:27] = (210, 30, 60)
    elif kind == "edge":
        t += (200, 160, 30)
        for r in range(32):
            t[r, [(r + k) % 32 for k in range(0, 32) if k % 16 < 8]] = (34, 30, 40)
    elif kind == "cloth":
        t += (150, 150, 150)
        t[:, ::6] -= 26
    elif kind == "skin":
        t += (214, 214, 214)
    elif kind == "face":
        t += (214, 214, 214)
        t[12:15, 13:16] = t[12:15, 21:24] = (20, 16, 24)
        t[21:23, 15:22] = (90, 40, 44)
    elif kind == "metal":
        t += (140, 144, 166)
        t[::4] += 30
    return np.clip(t, 0, 255)


TEX = {k: tex(k) for k in "tile brick tower train edge cloth skin face metal".split()}
sign = Image.new("RGB", (64, 32), (24, 6, 36))
ImageDraw.Draw(sign).text((32, 15), "HOTEL", font=font("DejaVuSans-Bold", 17), fill=(255, 60, 160),
                          anchor="mm")
TEX["hotel"] = np.asarray(sign, float)
sign = Image.new("RGB", (64, 32), (4, 22, 40))
ImageDraw.Draw(sign).text((32, 15), "NOODLE", font=font("DejaVuSans-Bold", 11), fill=(60, 240, 255),
                          anchor="mm")
TEX["noodle"] = np.asarray(sign, float)

fwd = (LOOK - EYE) / np.linalg.norm(LOOK - EYE)
side = np.cross((0, 1, 0), fwd)
side /= np.linalg.norm(side)
up = np.cross(fwd, side)
up, side = up * math.cos(.05) + side * math.sin(.05), side * math.cos(.05) - up * math.sin(.05)


def lit(p, n):
    out = np.array([112, 104, 158.0])
    for at, colour, reach in LAMPS:
        to = np.array(at) - p
        far = np.linalg.norm(to)
        out += np.array(colour) * max(0, np.dot(to / far, n) * .7 + .3) * max(0, 1 - far / reach / 1.9) * 1.5
    return out / 255


def tri(ps, uvs, texture, tint, glow, target, mirror):
    pts = []
    for p in ps:
        v = np.array(p, float)
        if mirror:
            v[1] = -v[1]
        v = v - EYE
        z = v @ fwd
        if z < .25:
            return
        pts.append((round(w / 2 + (v @ side) / z * 330), round(h / 2 - (v @ up) / z * 330), z))
    n = np.cross(np.subtract(ps[1], ps[0]), np.subtract(ps[2], ps[0]))
    n = n / (np.linalg.norm(n) + 1e-9)
    if n @ (np.array(ps[0]) - EYE) > 0:
        n = -n
    light = [np.ones(3) * glow if glow else lit(np.array(p, float), n) for p in ps]
    (x0, y0, z0), (x1, y1, z1), (x2, y2, z2) = pts
    area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
    if area == 0:
        return
    xa, xb = max(0, min(x0, x1, x2)), min(w - 1, max(x0, x1, x2))
    ya, yb = max(0, min(y0, y1, y2)), min(h - 1, max(y0, y1, y2))
    if xa > xb or ya > yb:
        return
    y, x = np.mgrid[ya:yb + 1, xa:xb + 1]
    b1 = ((x - x0) * (y2 - y0) - (x2 - x0) * (y - y0)) / area
    b2 = ((x1 - x0) * (y - y0) - (x - x0) * (y1 - y0)) / area
    b0 = 1 - b1 - b2
    z = b0 * z0 + b1 * z1 + b2 * z2
    buf = target[1][ya:yb + 1, xa:xb + 1]
    hit = (b0 >= 0) & (b1 >= 0) & (b2 >= 0) & (z < buf)
    if not hit.any():
        return
    t = TEX[texture]
    u = b0 * uvs[0][0] + b1 * uvs[1][0] + b2 * uvs[2][0]
    v = b0 * uvs[0][1] + b1 * uvs[1][1] + b2 * uvs[2][1]
    col = t[(v * t.shape[0]).astype(int) % t.shape[0], (u * t.shape[1]).astype(int) % t.shape[1]]
    shade = b0[..., None] * light[0] + b1[..., None] * light[1] + b2[..., None] * light[2]
    fog = np.clip((z - 5) / (24 if glow else 17), 0, .96)[..., None]
    col = np.clip(col * np.array(tint) * shade, 0, 255) * (1 - fog) + FOG * fog
    target[0][ya:yb + 1, xa:xb + 1][hit] = col[hit]
    buf[hit] = z[hit]


def quad(a, b, c, d, texture, tint=(1, 1, 1), rep=(1, 1), cut=(1, 1), glow=0, flip=False):
    """a-b along the bottom, d-c along the top; cut into pieces as big floors were."""
    a, b, c, d = [np.array(p, float) for p in (a, b, c, d)]
    nu, nv = cut

    def at(i, j):
        s, t = i / nu, j / nv
        return (a * (1 - s) + b * s) * (1 - t) + (d * (1 - s) + c * s) * t, \
               ((1 - s if flip else s) * rep[0], (1 - t) * rep[1])
    for i in range(nu):
        for j in range(nv):
            p = [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)]
            SCENE.append(([p[0][0], p[1][0], p[2][0]], [p[0][1], p[1][1], p[2][1]], texture, tint, glow))
            SCENE.append(([p[0][0], p[2][0], p[3][0]], [p[0][1], p[2][1], p[3][1]], texture, tint, glow))


def box(x0, y0, z0, x1, y1, z1, texture, tint=(1, 1, 1), rep=(1, 1), cut=(1, 1), glow=0):
    quad((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), texture, tint, rep, cut, glow)
    quad((x0, y0, z1), (x0, y0, z0), (x0, y1, z0), (x0, y1, z1), texture, tint, rep, cut, glow)
    quad((x1, y0, z0), (x1, y0, z1), (x1, y1, z1), (x1, y1, z0), texture, tint, rep, cut, glow)
    quad((x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1), texture, tint, rep, cut, glow)


def tube(p, q, r0, r1, texture, tint, sides=5):
    p, q = np.array(p, float), np.array(q, float)
    along = (q - p) / (np.linalg.norm(q - p) + 1e-9)
    a = np.cross(along, (.1, .2, 1))
    a /= np.linalg.norm(a)
    b = np.cross(along, a)
    ring = [(math.cos(2 * math.pi * i / sides), math.sin(2 * math.pi * i / sides)) for i in range(sides + 1)]
    for i in range(sides):
        (c0, s0), (c1, s1) = ring[i], ring[i + 1]
        quad(p + r0 * (a * c0 + b * s0), p + r0 * (a * c1 + b * s1), q + r1 * (a * c1 + b * s1),
             q + r1 * (a * c0 + b * s0), texture, tint)


def head(at, r, tint, face, hat=None):
    at = np.array(at, float)
    rows = [(-1, .45), (-.4, .95), (.35, 1.0), (.95, .5)]
    for k in range(3):
        for i in range(6):
            a0, a1 = [2 * math.pi * (i + e) / 6 + (0 if face > 0 else math.pi) for e in (-.5, .5)]
            pt = [at + r * np.array((math.cos(a) * rows[m][1], rows[m][0], math.sin(a) * rows[m][1]))
                  for a, m in ((a0, k), (a1, k), (a1, k + 1), (a0, k + 1))]
            quad(*pt, "face" if i in (0, 5) and k == 1 else "skin", tint)
    if hat:
        tube(at + (0, r * .5, 0), at + (0, r * 2.4, 0), r * 1.25, .01, "metal", hat, 6)


def person(pose, at, size, face, cloth, skin, hat=None, headless=False):
    j = {k: np.array((at[0] + face * x * size, at[1] + y * size, at[2])) for k, (x, y) in POSES[pose].items()}
    for k in ("knee_f", "foot_f", "elbow_f", "hand_f"):
        j[k] = j[k] - (0, 0, .11)
    for k in ("knee_b", "foot_b", "elbow_b", "hand_b"):
        j[k] = j[k] + (0, 0, .11)
    s = size
    tube(j["hip"], j["neck"], .085 * s, .125 * s, "cloth", cloth, 6)
    for a, b, c, r in (("hip", "knee_f", "foot_f", .06), ("hip", "knee_b", "foot_b", .06)):
        tube(j[a], j[b], r * s * 1.2, r * s, "cloth", [c * .7 for c in cloth])
        tube(j[b], j[c], r * s, r * s * .7, "cloth", [c * .5 for c in cloth])
        box(*(j[c] - (.07 * s, 0, .05 * s)), *(j[c] + (.07 * s, .06 * s, .05 * s)), "skin", (.2, .2, .26))
    for a, b, c in (("neck", "elbow_f", "hand_f"), ("neck", "elbow_b", "hand_b")):
        tube(j[a], j[b], .055 * s, .045 * s, "cloth", cloth)
        tube(j[b], j[c], .042 * s, .032 * s, "skin", skin)
    along = j["tip"] - j["hand_f"]
    tube(j["hand_f"] - along * .16, j["hand_f"] + along * .05, .02 * s, .02 * s, "skin", (.3, .2, .16), 4)
    tube(j["hand_f"] + along * .05, j["tip"], .024 * s, .006, "metal", (1.7, 1.8, 2.0), 3)
    if not headless:
        head(j["head"], .09 * s, skin, face, hat)
    return j


SCENE = []


def world():
    # The far city: boxes with windows painted on them, eaten by the fog.
    r = np.random.default_rng(8)
    for k in range(26):
        x, z = r.uniform(-6, 34), r.uniform(11, 24)
        tall = r.uniform(4, 13)
        box(x, -6, z, x + r.uniform(2, 4), tall, z + 3, "tower", (1.3, 1.2, 1.5), (3, 5), glow=.9)
    # Across the tracks a brick front with signs.
    for k in range(7):
        x = -6 + k * 4.4
        quad((x, -1, 7.6), (x + 4.2, -1, 7.6), (x + 4.2, 4 + (k * 37 % 5) * .6, 7.6),
             (x, 4 + (k * 37 % 5) * .6, 7.6), "brick", (1, 1, 1), (4, 4), (2, 2))
    quad((.5, 2.2, 7.4), (3.5, 2.2, 7.4), (3.5, 3.5, 7.4), (.5, 3.5, 7.4), "hotel", (1.3,) * 3, glow=1.2)
    quad((6.2, 2.6, 7.4), (9.0, 2.6, 7.4), (9.0, 3.8, 7.4), (6.2, 3.8, 7.4), "noodle", (1.3,) * 3, glow=1.2)
    # The train, on time.
    for k in range(5):
        x = 3.9 + k * 5.2
        box(x, .15, 4.0, x + 5.0, 2.5, 6.2, "train", (1, 1, 1), (3, 1), (3, 1), glow=.95)
    box(3.72, .2, 4.05, 3.9, 2.4, 6.15, "metal", (.6, .6, .8), (1, 1))
    quad((3.70, 1.2, 5.9), (3.70, 1.2, 4.3), (3.70, 2.1, 4.3), (3.70, 2.1, 5.9), "skin", (1.1, 1, .7), glow=1.2)
    for z in (4.35, 5.6):
        quad((3.69, .5, z + .3), (3.69, .5, z), (3.69, .8, z), (3.69, .8, z + .3), "skin", (1.2, 1.2, 1.0), glow=1.5)
    # The platform: floor, warning strip, posts, lamps.
    quad((-7, 0, -7), (26, 0, -7), (26, 0, 3.0), (-7, 0, 3.0), "tile", (1, 1, 1), (33, 10), (33, 10))
    quad((-7, .01, 3.0), (26, .01, 3.0), (26, .01, 3.5), (-7, .01, 3.5), "edge", (1, 1, 1), (33, .5), (33, 1))
    for x in (-1, 5, 11, 17):
        box(x - .1, 0, 2.5, x + .1, 3.4, 2.7, "metal", (.7, .7, .9), (1, 4), (1, 3))
        box(x - .7, 3.4, 2.3, x + .7, 3.55, 2.9, "skin", (1.2, 1.0, .7), glow=1.3)
    box(8.2, 0, 1.7, 9.8, .5, 2.2, "brick", (.8, .7, .6), (2, 1))
    person("lunge", (.75, 0, 1.0), 1.75, 1, (1.5, .35, .4), (1.1, .86, .7))
    person("hurt", (3.0, 0, 1.0), 1.75, -1, (.4, .5, 1.3), (1.0, .76, .62), headless=True)
    head((3.75, 2.5, .8), .16, (1.0, .76, .62), -1, (.9, .9, 1.1))
    for k in range(34):  # blood, as squares: that is what a particle was
        t = r.random()
        p = np.array((2.95 + .9 * t + r.normal(0, .1), 1.42 + 1.1 * t - 1.0 * t * t + r.normal(0, .12), 1.0))
        q = r.uniform(.02, .055)
        quad(p + (-q, -q, 0), p + (q, -q, 0), p + (q, q, 0), p + (-q, q, 0), "skin", (1.0, .05, .08), glow=.95)
    person("guard", (6.6, 0, 1.3), 1.75, -1, (.4, .5, 1.3), (1.0, .76, .62), (.9, .9, 1.1))


def main(out):
    global frame
    sky = np.linspace(0, 1, h)[:, None, None]
    frame[:] = np.array([14, 10, 38]) * (1 - sky) + np.array([70, 34, 92]) * sky
    world()
    wet = (frame.copy(), np.full((h, w), 1e9))
    for t in SCENE:
        if min(p[1] for p in t[0]) > .02:
            tri(*t, wet, True)
    for t in SCENE:
        tri(*t, (frame, depth), False)
    # The wet floor: the scene once more, upside down, seen through the tiles.
    v = (np.arange(w)[None, :] - w / 2)[..., None] / 330 * side + \
        (h / 2 - np.arange(h)[:, None])[..., None] / 330 * up + fwd
    with np.errstate(divide="ignore", invalid="ignore"):
        far = -EYE[1] / v[..., 1]
    z = EYE[2] + far * v[..., 2]
    floor = (far > 0) & (np.abs(far - depth) < .12) & (z < 3.0)
    frame[floor] = frame[floor] * .62 + wet[0][floor] * .5
    for _ in range(420):  # rain
        x, y, q = rng.integers(0, w), rng.integers(0, h - 14), rng.integers(4, 13)
        for k in range(q):
            xx = min(w - 1, x + k // 4)
            frame[y + k, xx] = frame[y + k, xx] * .72 + np.array([150, 160, 210]) * .28

    img = Image.fromarray(np.clip(frame, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    f, small = font("DejaVuSans-Bold", 11), font("DejaVuSans-Bold", 9)

    def bevel(x0, y0, x1, y1, fill, up_=True):
        d.rectangle((x0, y0, x1, y1), fill=fill)
        d.line((x0, y1, x0, y0, x1, y0), (214, 214, 236) if up_ else (20, 20, 40))
        d.line((x0, y1, x1, y1, x1, y0), (40, 40, 66) if up_ else (170, 170, 200))
    bevel(8, 8, 190, 44, (74, 78, 118))
    bevel(12, 12, 40, 40, (30, 24, 60), False)
    d.ellipse((19, 15, 33, 31), fill=(236, 190, 156))
    d.rectangle((17, 32, 35, 39), fill=(210, 40, 60))
    d.point([(27, 22), (31, 22)], (10, 10, 10))
    bevel(45, 24, 185, 38, (24, 16, 30), False)
    for k in range(17):
        c = (240, 60, 40) if k < 5 else ((250, 200, 40) if k < 10 else (70, 220, 80))
        if k < 12:
            d.rectangle((47 + k * 8, 26, 53 + k * 8, 36), fill=c)
            d.line((47 + k * 8, 27, 53 + k * 8, 27), tuple(min(255, v + 70) for v in c))
    d.text((46, 10), "PRINCE", font=f, fill=(20, 16, 40))
    d.text((45, 9), "PRINCE", font=f, fill=(255, 255, 255))
    d.text((128, 10), "COINS 23", font=small, fill=(255, 224, 120))
    bevel(398, 8, 504, 34, (74, 78, 118))
    d.text((451, 21), "LINE 7   0:12", font=f, fill=(255, 224, 120), anchor="mm")
    bevel(8, 262, 226, 281, (74, 78, 118))
    d.text((14, 266), "TIP: THE TRAIN DOES NOT BRAKE", font=small, fill=(236, 236, 255))
    a = np.asarray(img, float)
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - .5
    a = np.round((a + np.tile(bayer, (h // 4, w // 4))[..., None] * 8) / 8) * 8
    save(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), out)


main(sys.argv[1])
