"""World 6, Underwater, as a game of 2010: glow on everything, light shafts, dust, no hearts."""
import math
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from common import H, W, bone, fbm, figure, font, limbs, mask_of, save, value_noise

rng = np.random.default_rng(6)
rnd = random.Random(6)
Y, X = np.mgrid[0:H, 0:W].astype(float)


def blur(a, r):
    if a.ndim == 2:
        im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))
        return np.asarray(im.filter(ImageFilter.GaussianBlur(r)), float) / 255
    return np.stack([blur(a[..., k] / 4, r) * 4 for k in range(3)], -1)


def tower(d, z, x, base, wide, tall, seed, lean=0):
    """A drowned tower: storeys, arches cut through, a dome or a broken top."""
    r = random.Random(seed)

    def at(u, v):  # u across, v up
        return ((x + u + lean * v) * z, (base - v + lean * u) * z)
    d.polygon([at(-wide / 2, -60), at(wide / 2, -60), at(wide / 2, tall), at(-wide / 2, tall)], fill=255)
    for v in range(0, int(tall), 58):
        d.polygon([at(-wide / 2 - 5, v), at(wide / 2 + 5, v), at(wide / 2 + 5, v + 6), at(-wide / 2 - 5, v + 6)],
                  fill=255)
    if r.random() < .6:
        pts = [at(wide * .56 * math.cos(a), tall + wide * .62 * math.sin(a) ** .8)
               for a in np.linspace(0, math.pi, 20)]
        d.polygon(pts, fill=255)
        d.line([at(0, tall + wide * .5), at(0, tall + wide * .95)], fill=255, width=3 * z)
    else:
        d.polygon([at(-wide / 2, tall), at(-wide * .3, tall + 34), at(-wide * .1, tall + 9),
                   at(wide * .16, tall + 26), at(wide / 2, tall)], fill=255)
    for v in range(8, int(tall) - 34, 58):
        for k in range(max(1, int(wide / 34))):
            u = -wide / 2 + (k + .5) * wide / max(1, int(wide / 34))
            if r.random() < .8:
                d.polygon([at(u - 7, v + 8), at(u + 7, v + 8), at(u + 7, v + 28), at(u + 4, v + 36), at(u, v + 40),
                           at(u - 4, v + 36), at(u - 7, v + 28)], fill=0)


def glow(light, x, y, colour, core, halo, power=1.0):
    q = np.hypot(X - x, Y - y)
    light += (np.exp(-(q / core) ** 2)[..., None] * 1.6 + np.exp(-q / halo)[..., None] * .5) \
        * np.array(colour) * power


def jelly(light, x, y, size, colour):
    u, v = (X - x) / size, (Y - y) / size
    bell = np.clip(1 - np.hypot(u, v * 1.35), 0, 1) * (v < .25 + .06 * np.cos(u * 14))
    rim = np.exp(-((np.hypot(u, v * 1.35) - .93) / .07) ** 2) * (v < .2)
    light += (bell[..., None] ** .6 * .55 + rim[..., None] * .8) * np.array(colour)
    for k in range(9):
        cx = -.72 + k * .18
        long = 2.6 + 1.2 * math.sin(k * 2.3)
        sway = cx + .16 * np.sin(v * 2.6 + k) * np.clip(v, 0, 3)
        light += (np.exp(-((u - sway) / (.028 + .01 * (k % 3))) ** 2) * (v > .15) *
                  np.clip(1 - v / long, 0, 1) * .75)[..., None] * np.array(colour)
    glow(light, x, y, colour, size * .5, size * 1.5, .55)


def main(out):
    down = Y / H
    deep, high = np.array([3, 14, 30.0]) / 255, np.array([34, 132, 150.0]) / 255
    near_sun = np.exp(-np.hypot((X - 820) / 560, (Y + 60) / 420))
    pic = deep + (high - deep) * (near_sun * 1.35 + .1 * (1 - down))[..., None]
    murk = fbm((H, W), (120, 220), rng, 5)
    pic *= (.75 + .5 * murk)[..., None]

    # The city, storey behind storey, each layer nearer and darker.
    layers = [(.62, 5, 560, (120, 300), 50, 3), (.36, 5, 600, (170, 380), 78, 4), (.13, 3, 640, (240, 420), 120, 5)]
    for fade, count, base, tall, wide, seed in layers:
        r = random.Random(seed)

        def draw(d, z):
            for k in range(count + 2):
                x = (k + r.uniform(.05, .8)) * W / count - 90
                if fade < .2 and 380 < x < 960:
                    continue
                tower(d, z, x, base, wide * r.uniform(.7, 1.25), r.uniform(*tall), r.randrange(999), r.uniform(-.09, .09))
        m = mask_of(draw)
        haze = np.array([16, 74, 92.0]) / 255 * (.35 + near_sun[..., None] * 1.5)
        rim = np.clip(m - np.roll(m, (5, -4), (0, 1)), 0, 1)
        stone = haze * fade + np.array([2, 9, 18.0]) / 255 * (1 - fade)
        pic = pic * (1 - m[..., None]) + stone * m[..., None]
        pic += (rim * near_sun * .55 * (1.1 - fade))[..., None] * np.array([.45, .95, .9])

    # Shafts from the surface, broken by the waves up there.
    angle = np.arctan2(X - 860, Y + 330)
    rays = value_noise((1, 2400), (1, 26), rng)[0] * value_noise((1, 2400), (1, 90), rng)[0]
    shaft = np.interp(angle, np.linspace(-1.4, 1.4, 2400), rays)
    shaft = np.clip(shaft - .22, 0, 1) * np.clip(1.15 - down * .95, 0, 1) ** 1.3 * (.35 + near_sun)
    pic += (shaft * 1.5)[..., None] * np.array([.42, .88, .82])

    # The street: broken arches, coral, plants that shine.
    def street(d, z):
        pts = [(0, H)] + [(x, 604 + 10 * math.sin(x * .011) + 5 * math.sin(x * .05) + 3 * math.sin(x * .19))
                          for x in range(0, W + 8, 8)] + [(W, H)]
        d.polygon([(a * z, b * z) for a, b in pts], fill=255)
        for x, y, q in ((300, 612, 28), (352, 618, 18), (1010, 612, 34), (960, 616, 17), (640, 616, 13)):
            d.polygon([((x - q) * z, (y + 6) * z), ((x - q * .7) * z, (y - q * .8) * z), ((x + q * .4) * z, (y - q) * z),
                       ((x + q) * z, (y - q * .2) * z), ((x + q) * z, (y + 6) * z)], fill=255)
        d.arc((40 * z, 330 * z, 270 * z, 640 * z), 180, 322, fill=255, width=34 * z)
        d.rectangle((40 * z, 480 * z, 74 * z, 620 * z), fill=255)
        for k in range(46):  # weed
            x = rnd.choice((rnd.uniform(20, 420), rnd.uniform(860, 1270)))
            tall = rnd.uniform(18, 70)
            pts = [((x + 9 * math.sin(t * 4 + k) * t) * z, (612 - tall * t) * z) for t in np.linspace(0, 1, 9)]
            d.line(pts, fill=255, width=int(2.5 * z))
    m = mask_of(street)
    grain = fbm((H, W), 26, rng, 5)
    caustic = np.abs(value_noise((H, W), (10, 34), rng) - value_noise((H, W), (8, 26), rng))
    caustic = np.exp(-caustic * 26) * np.exp(-np.abs(Y - 622) / 26) * np.exp(-((X - 760) / 330) ** 2)
    ground = np.array([4, 18, 26.0]) / 255 * (.4 + 1.3 * grain[..., None])
    top = np.clip(m - np.roll(m, 4, 0), 0, 1) * (.25 + near_sun * 1.6)
    pic = pic * (1 - m[..., None]) + ground * m[..., None]
    pic += ((top * .7 + caustic * m * .55))[..., None] * np.array([.4, .95, .85])

    light = np.zeros((H, W, 3))
    for x, y, s, c in ((214, 214, 44, (.45, .75, 1.0)), (1106, 316, 32, (1.0, .45, .85)), (352, 130, 20, (.45, .8, 1.0)),
                       (1022, 118, 17, (.9, .5, .95)), (498, 296, 15, (.4, .9, 1.0))):
        jelly(light, x, y, s, c)
    for k in range(34):
        x = rnd.choice((rnd.uniform(10, 470), rnd.uniform(880, 1270)))
        glow(light, x, 606 - rnd.uniform(4, 66), rnd.choice(((.2, 1, .7), (.2, .8, 1), (1, .7, .25))),
             rnd.uniform(2, 4), rnd.uniform(7, 16), .8)
    pic += light

    # The shark: a shape first, and then rather more of one.
    def shark(d, z):
        body = [(1262, 402), (1180, 372), (1096, 366), (1046, 376), (1008, 392), (1000, 400), (1016, 410), (1052, 424),
                (1100, 436), (1180, 430), (1262, 416)]
        for fin in ([(1126, 372), (1160, 318), (1172, 374)], [(1096, 428), (1138, 484), (1140, 430)],
                    [(1210, 384), (1228, 366), (1232, 390)]):
            body2 = [(a * z, b * z) for a, b in fin]
            d.polygon(body2, fill=255)
        d.polygon([(a * z, b * z) for a, b in body], fill=255)
    m = blur(mask_of(shark), 1.2)
    belly = np.clip((Y - 400) / 34, 0, 1)
    skin = np.array([10, 40, 54.0]) / 255 * (1 - belly[..., None]) + np.array([50, 104, 112.0]) / 255 * belly[..., None]
    pic = pic * (1 - .93 * m[..., None]) + skin * (.8 + .5 * grain[..., None]) * .93 * m[..., None]
    pic += (np.clip(m - np.roll(m, 4, 0), 0, 1) * .5)[..., None] * np.array([.5, 1, .95])

    # Two who fight, without a floor under them, and the cloud that brings the shark.
    a, b = figure("float", (600, 520), 190), figure("hurt", (818, 500), 186, -1)
    b["tip"] = (720, 236)

    def swimmer(j, size, cloth, headless=False):
        nonlocal pic
        z = 3
        big = Image.new("L", (W * z, H * z), 0)
        d = ImageDraw.Draw(big)
        for _, p, t in limbs(j):
            bone(d, [(x * z, y * z) for x, y in p], t * size * z * 1.1, 255)
        if not headless:
            hx, hy = j["head"]
            r = .082 * size
            d.ellipse(((hx - r) * z, (hy - r * 1.15) * z, (hx + r) * z, (hy + r * 1.15) * z), fill=255)
        nx, ny = j["neck"]
        px, py = j["hip"]
        lean = 1 if j["tip"][0] > nx else -1
        d.polygon([((nx + lean * 7) * z, (ny - 2) * z), ((nx - lean * 50) * z, (ny + 20) * z),
                   ((px - lean * 88) * z, (py + 6) * z), ((px - lean * 58) * z, (py + 16) * z),
                   ((px - lean * 34) * z, (py + 40) * z), ((px + lean * 10) * z, (py + 12) * z)], fill=255)
        body = np.asarray(big.resize((W, H), Image.LANCZOS), float) / 255
        round_ = blur(body, 5)
        lit = np.clip(round_ - np.roll(round_, (7, -5), (0, 1)), 0, 1) * 4
        lit = np.clip(lit, 0, 1)
        col = np.array(cloth) * (.22 + .8 * lit[..., None]) + np.array([.10, .30, .30]) * lit[..., None] ** 2
        pic = pic * (1 - body[..., None]) + col * body[..., None]
        edge = np.clip(body - np.roll(body, (2, -2), (0, 1)), 0, 1)
        pic += edge[..., None] * np.array([.3, .8, .75]) * .5

        def steel(d, z):
            (x0, y0), (x1, y1) = j["hand_f"], j["tip"]
            q = math.hypot(x1 - x0, y1 - y0)
            ux, uy = (x1 - x0) / q, (y1 - y0) / q
            d.polygon([((x0 - uy * 3.4) * z, (y0 + ux * 3.4) * z), (x1 * z, y1 * z), ((x0 + uy * 3.4) * z, (y0 - ux * 3.4) * z)],
                      fill=255)
        s = mask_of(steel, scale=3)
        pic = pic * (1 - s[..., None]) + np.array([.62, .95, .95]) * s[..., None]
        pic += blur(s, 5)[..., None] * np.array([.3, .7, .7])
    swimmer(b, 186, (.16, .24, .40), True)
    swimmer(a, 190, (.62, .10, .14))

    nx, ny = b["neck"]
    warp = fbm((H, W), 70, rng, 5) - .5
    warp2 = fbm((H, W), 70, rng, 5) - .5
    u, v = X - nx - 22 + warp * 170, Y - ny + 20 + warp2 * 150
    cloud = np.exp(-(u / 92) ** 2 - (v / 58) ** 2) + .55 * np.exp(-((u - 110) / 88) ** 2 - ((v + 34) / 34) ** 2)
    cloud = np.clip(cloud * (.45 + 1.2 * fbm((H, W), 34, rng, 5)), 0, 1)
    red = np.array([.50, .015, .03]) * (.55 + 1.0 * np.clip(cloud - np.roll(cloud, (9, -6), (0, 1)), 0, 1)[..., None] * 5)
    pic = pic * (1 - .94 * cloud[..., None] ** .8) + red * cloud[..., None] ** .8
    # His head, sinking.
    hx, hy = 934, 262
    q = np.hypot(X - hx, (Y - hy) / 1.15)
    ball = np.clip(17 - q, 0, 1)
    shade = np.clip(.5 - ((X - hx) * -.35 + (Y - hy) * .8) / 24, .12, 1)
    pic = pic * (1 - ball[..., None]) + (np.array([.34, .46, .46]) * shade[..., None]) * ball[..., None]
    for ex in (926, 938):
        pic *= (1 - np.exp(-((X - ex) ** 2 + (Y - 262) ** 2) / 7) * .9)[..., None]

    # Dust, bubbles, and lights out of focus in front of it all.
    light = np.zeros((H, W, 3))
    for _ in range(420):
        x, y, s = rnd.uniform(0, W), rnd.uniform(0, H), rnd.choice((.8, 1, 1.3, 1.9))
        x0, x1, y0, y1 = int(max(0, x - 8)), int(min(W, x + 9)), int(max(0, y - 8)), int(min(H, y + 9))
        light[y0:y1, x0:x1] += (np.exp(-((X[y0:y1, x0:x1] - x) ** 2 + (Y[y0:y1, x0:x1] - y) ** 2) / (2 * s * s)) *
                                rnd.uniform(.12, .6))[..., None] * np.array([.6, 1, .95])
    for k in range(60):
        t = rnd.random()
        x, y, r = 652 + 26 * math.sin(k) * (1 + t), 322 - 280 * t, rnd.uniform(2, 7) * (.5 + t * .6)
        q = np.hypot(X - x, Y - y)
        light += (np.exp(-((q - r) / .9) ** 2) * .5 + np.exp(-((X - x + r * .4) ** 2 + (Y - y + r * .4) ** 2) / 2) * .6)[..., None] \
            * np.array([.7, 1, 1])
    for _ in range(17):
        x, y, r = rnd.uniform(0, W), rnd.uniform(0, H), rnd.uniform(12, 34)
        q = np.hypot(X - x, Y - y)
        light += (np.clip((r - q) / 3, 0, 1) * .055 + np.exp(-((q - r) / 2) ** 2) * .05)[..., None] * \
            np.array(rnd.choice(((.4, 1, .9), (.5, .8, 1), (1, .7, .5))))
    pic += light

    # Bloom, as much as there was then; the hurt screen; corners gone dark.
    bright = np.clip(pic - .5, 0, 4)
    pic += blur(bright, 9) * .7 + blur(bright, 34) * .9
    far = np.hypot((X - W / 2) / (W / 2), (Y - H / 2) / (H / 2))
    pic *= (1.08 - .42 * np.clip(far - .45, 0, 1))[..., None]
    veins = fbm((H, W), 60, rng, 6)
    ridge = np.exp(-np.abs(veins - .5) * 42)
    hurt = np.clip((far - 1.02) * 1.7 + (veins - .5) * .8, 0, 1) * .8
    hurt = np.clip(hurt + ridge * np.clip(far - .82, 0, 1) * 1.1, 0, 1)
    pic = pic * (1 - hurt[..., None]) + np.array([.42, .01, .02]) * hurt[..., None]
    pic = 1 - np.exp(-pic * 1.45)
    pic = np.stack([np.roll(pic[..., 0], 1, 1), pic[..., 1], np.roll(pic[..., 2], -1, 1)], -1)

    words = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(words)
    f = font("DejaVuSans-ExtraLight", 21)
    x = 86
    for letter in "OBJECTIVE UPDATED":
        d.text((x, 74), letter, font=f, fill=255)
        x += d.textlength(letter, font=f) + 5
    d.line((86, 106, x, 106), fill=170)
    d.text((86, 114), "Reach the bell tower", font=font("DejaVuSans", 16), fill=210)
    d.polygon([(66, 90), (72, 82), (78, 90), (72, 98)], outline=255)
    t = np.asarray(words, float) / 255
    pic = pic + (t * .95 + blur(t, 5) * 1.1)[..., None] * np.array([.8, 1, 1])
    save(np.clip(pic, 0, 1) * 255 + rng.normal(0, 1.5, (H, W, 1)), out)


main(sys.argv[1])
