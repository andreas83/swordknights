"""World 1, the Comic, as a game of 2006: ink, dots, a combo counter, everything too loud."""
import math
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw

from common import H, W, bone, figure, font, limbs, save

Z = 2  # drawn at twice the size
INK = (18, 14, 26)
rnd = random.Random(4)


def poly_mask(points):
    m = Image.new("L", (W * Z, H * Z), 0)
    ImageDraw.Draw(m).polygon([(x * Z, y * Z) for x, y in points], fill=255)
    return m


def dots(size, pitch, angle, amount):
    """Halftone: `amount(x, y)` in 0..1 is how much of the paper the ink covers."""
    h, w = size[1], size[0]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    c, s = math.cos(angle), math.sin(angle)
    u, v = (x * c + y * s) / pitch, (-x * s + y * c) / pitch
    r = np.hypot(u - np.round(u), v - np.round(v))
    want = np.sqrt(np.clip(amount(x / Z, y / Z), 0, 1) / math.pi) * 1.25
    return Image.fromarray(((r < want) * 255).astype(np.uint8))


def panel(page, corners, painter, line=7):
    """A picture of its own, cut to `corners`, with an ink border."""
    pic = Image.new("RGB", page.size, (255, 255, 255))
    painter(pic, ImageDraw.Draw(pic))
    page.paste(pic, (0, 0), poly_mask(corners))
    pts = [(x * Z, y * Z) for x, y in corners]
    ImageDraw.Draw(page).line(pts + pts[:2], fill=INK, width=line * Z, joint="curve")


def rays(d, cx, cy, colour, count, inner, seed):
    r = random.Random(seed)
    for i in range(count):
        a = 2 * math.pi * (i + r.uniform(-.3, .3)) / count
        half = r.uniform(.006, .022)
        near = inner * r.uniform(.85, 1.5)
        d.polygon([(Z * (cx + near * math.cos(a)), Z * (cy + near * math.sin(a) * .7)),
                   (Z * (cx + 1500 * math.cos(a - half)), Z * (cy + 1500 * math.sin(a - half))),
                   (Z * (cx + 1500 * math.cos(a + half)), Z * (cy + 1500 * math.sin(a + half)))],
                  fill=colour)


def person(page, j, size, cloth, skin, headless=False, helmet=None, blade=(236, 246, 255)):
    """Fat ink round every limb, flat colour, one hard shade on the side away from the light."""
    j = {k: (x * Z, y * Z) for k, (x, y) in j.items()}
    size *= Z
    o = 5 * Z
    d = ImageDraw.Draw(page)
    parts = [(n, p, t * size * 1.35) for n, p, t in limbs(j)]
    (ax, ay), (bx, by) = j["hand_f"], j["tip"]
    n = math.hypot(bx - ax, by - ay)
    ux, uy = (bx - ax) / n, (by - ay) / n
    q = .03 * size

    def steel(grow, colour):
        w0 = q + grow
        d.polygon([(ax - uy * w0, ay + ux * w0), (bx - ux * 3 * q - uy * w0, by - uy * 3 * q + ux * w0),
                   (bx + ux * grow * 1.6, by + uy * grow * 1.6),
                   (bx - ux * 3 * q + uy * w0, by - uy * 3 * q - ux * w0), (ax + uy * w0, ay - ux * w0)],
                  fill=colour)
    steel(o, INK)
    steel(0, blade)
    d.line([(ax + uy * q * .2, ay - ux * q * .2), (bx, by)], fill=(120, 170, 210), width=int(q * .7))
    gx, gy = ax + ux * .07 * size, ay + uy * .07 * size
    d.line([(gx - uy * 3 * q, gy + ux * 3 * q), (gx + uy * 3 * q, gy - ux * 3 * q)], fill=INK,
           width=int(2.4 * q))
    for _, p, t in parts:
        bone(d, p, t + 2 * o, INK)
    hx, hy = j["head"]
    r = .105 * size
    if not headless:
        d.ellipse((hx - r - o, hy - r - o, hx + r + o, hy + r + o), fill=INK)
    for n, p, t in parts:
        m = Image.new("L", page.size, 0)
        bone(ImageDraw.Draw(m), p, t, 255)
        colour = cloth if n in ("body", "leg_f", "leg_b") else skin
        page.paste(colour, (0, 0), m)
        shade = ImageChops.subtract(m, ImageChops.offset(m, -int(t * .32), -int(t * .22)))
        page.paste(tuple(int(c * .55) for c in colour), (0, 0), shade)
    if not headless:
        d.ellipse((hx - r, hy - r, hx + r, hy + r), fill=skin)
        d.chord((hx - r, hy - r, hx + r, hy + r), 20, 170, fill=tuple(int(c * .6) for c in skin))
    if not headless:
        for e in (.15, .62):
            ex = hx + (r * e if j["tip"][0] > hx else -r * e)
            d.ellipse((ex - 5, hy - 5, ex + 5, hy + 7), fill=INK)
    if helmet and not headless:
        cap = [(hx - r * 1.35, hy - r * .25), (hx - r * .8, hy - r * 1.1), (hx, hy - r * 2.6),
               (hx + r * .8, hy - r * 1.1), (hx + r * 1.35, hy - r * .25)]
        d.polygon(cap, fill=helmet)
        d.line(cap + cap[:2], fill=INK, width=o, joint="curve")


def splash(page, cx, cy, size, seed, lean=0.0):
    r = random.Random(seed)
    d = ImageDraw.Draw(page)
    shapes = []
    for i in range(30):
        a = 2 * math.pi * i / 30
        reach = size * (r.uniform(.9, 2.1) if i % 2 else r.uniform(.55, .75))
        shapes.append((Z * (cx + reach * math.cos(a) + lean * reach), Z * (cy + reach * math.sin(a) * .8)))
    for _ in range(26):
        a, reach, q = r.uniform(2.9, 6.6), size * r.uniform(1.2, 3.4), size * r.uniform(.04, .15)
        x, y = Z * (cx + reach * math.cos(a) + lean * reach), Z * (cy + reach * math.sin(a) * .7)
        d.ellipse((x - q * Z - 6, y - q * Z - 6, x + q * Z + 6, y + q * Z + 6), fill=INK)
        d.ellipse((x - q * Z, y - q * Z, x + q * Z, y + q * Z), fill=(226, 12, 34))
    d.line(shapes + shapes[:2], fill=INK, width=9 * Z, joint="curve")
    d.polygon(shapes, fill=(226, 12, 34))
    d.ellipse(((cx - size * .4) * Z, (cy - size * .35) * Z, (cx + size * .1) * Z, cy * Z),
              fill=(255, 96, 90))


def lettering(page, text, at, size, fill, turn=0, deep=16, squash=1.0):
    """Block letters with a side to them, thick enough to stand on."""
    f = font("DejaVuSans-Bold", size * Z)
    box = f.getbbox(text, stroke_width=0)
    pad = 40 * Z
    big = Image.new("RGBA", (box[2] + 2 * pad, box[3] + 2 * pad), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    for i in range(deep * Z, -1, -1):
        d.text((pad + i * .6, pad + i), text, font=f, fill=INK, stroke_width=9 * Z,
               stroke_fill=INK)
    for i in range(deep * Z, 0, -1):
        d.text((pad + i * .6, pad + i), text, font=f, fill=tuple(int(c * .5) for c in fill))
    d.text((pad, pad), text, font=f, fill=fill, stroke_width=3 * Z, stroke_fill=(255, 255, 255))
    d.text((pad, pad), text, font=f, fill=fill)
    big = big.resize((big.width, int(big.height * squash)))
    big = big.rotate(turn, expand=True, resample=Image.BICUBIC)
    page.paste(big, (int(at[0] * Z), int(at[1] * Z)), big)


def city(d, base, colour, seed, low, high, lit=None):
    r = random.Random(seed)
    x = -20
    while x < W + 40:
        w, h = r.randint(50, 120), r.randint(low, high)
        d.rectangle((x * Z, (base - h) * Z, (x + w) * Z, base * Z), fill=colour)
        if r.random() < .5:
            d.polygon([(x * Z, (base - h) * Z), ((x + w / 2) * Z, (base - h - 34) * Z),
                       ((x + w) * Z, (base - h) * Z)], fill=colour)
        if lit:
            for yy in range(base - h + 14, base - 10, 24):
                for xx in range(x + 10, x + w - 14, 20):
                    if r.random() < .4:
                        d.rectangle((xx * Z, yy * Z, (xx + 8) * Z, (yy + 12) * Z), fill=lit)
        x += w + r.randint(-6, 14)


def main(out):
    page = Image.new("RGB", (W * Z, H * Z), (252, 250, 243))

    def dusk(pic, d):
        d.rectangle((0, 0, W * Z, H * Z), fill=(255, 196, 38))
        pic.paste((255, 122, 48), (0, 0), dots(pic.size, 17, .5, lambda x, y: (y - 90) / 420))
        d.ellipse((90 * Z, 84 * Z, 250 * Z, 244 * Z), fill=(255, 244, 190))
        city(d, 640, (214, 60, 92), 2, 200, 330)
        city(d, 700, (92, 28, 98), 5, 120, 240, (255, 214, 70))

    def kill(pic, d):
        d.rectangle((0, 0, W * Z, H * Z), fill=(0, 178, 214))
        rays(d, 735, 300, (255, 255, 255), 70, 215, 3)
        pic.paste((0, 104, 170), (0, 0), dots(pic.size, 17, .9, lambda x, y: (y - 330) / 330))

    def night(pic, d):
        d.rectangle((0, 0, W * Z, H * Z), fill=(112, 44, 160))
        pic.paste((58, 18, 104), (0, 0), dots(pic.size, 17, .3, lambda x, y: 1.05 - y / 420))
        d.ellipse((1100 * Z, 60 * Z, 1200 * Z, 160 * Z), fill=(255, 246, 160))
        city(d, 700, (40, 12, 70), 9, 150, 300, (0, 224, 220))

    left = [(26, 26), (400, 26), (352, 566), (26, 590)]
    mid = [(432, 26), (985, 26), (960, 524), (386, 560)]
    right = [(1018, 26), (1254, 26), (1254, 610), (992, 600)]
    panel(page, left, dusk)
    panel(page, mid, kill)
    panel(page, right, night)
    d = ImageDraw.Draw(page)

    # The thick lower border of a panel is the floor.
    def floor(points, colour):
        pts = [(x * Z, y * Z) for x, y in points]
        d.polygon(pts, fill=colour)
        d.line(pts + pts[:2], fill=INK, width=7 * Z, joint="curve")
        x0, y0 = points[0]
        x1, y1 = points[1]
        for k in range(1, int((x1 - x0) / 30)):
            x = x0 + k * 30
            y = y0 + (y1 - y0) * (x - x0) / (x1 - x0)
            d.line([(x * Z, (y + 8) * Z), ((x - 12) * Z, (y + 30) * Z)], fill=INK, width=2 * Z)

    floor([(26, 520), (356, 500), (352, 566), (26, 590)], (255, 238, 90))
    floor([(391, 506), (962, 476), (960, 524), (386, 560)], (255, 255, 255))
    floor([(998, 545), (1254, 556), (1254, 610), (992, 600)], (0, 214, 200))

    # A fourth picture has tipped over and lies across the gutter.
    def tipped(pic, dd):
        dd.rectangle((0, 0, W * Z, H * Z), fill=(255, 84, 128))
        pic.paste((190, 20, 84), (0, 0), dots(pic.size, 15, .7, lambda x, y: (x - 240) / 420))
        for k in range(6):
            dd.line([((230 + k * 62) * Z, 760 * Z), ((300 + k * 62) * Z, 560 * Z)], fill=INK,
                    width=3 * Z)
    panel(page, [(222, 640), (668, 592), (676, 660), (230, 706)], tipped)
    d = ImageDraw.Draw(page)
    for k in range(3):  # it is still rocking
        d.arc(((196 - k * 16) * Z, (640 - k * 8) * Z, (236 - k * 8) * Z, (712 + k * 6) * Z), 110, 230,
              fill=INK, width=4 * Z)

    lettering(page, "SPLUTCH", (690, 512), 92, (255, 214, 0), turn=3, deep=20)

    person(page, figure("lunge", (575, 494), 232), 232, (232, 40, 62), (255, 214, 170))
    person(page, figure("hurt", (862, 480), 226, -1), 226, (44, 62, 150), (240, 190, 150),
           headless=True)
    splash(page, 902, 262, 54, 8, .1)
    # The head, on its way out of the picture.
    d = ImageDraw.Draw(page)
    for k in range(5):
        d.arc((850 * Z, (60 + k * 9) * Z, (1090 - k * 20) * Z, (330 - k * 6) * Z), 200, 296, fill=INK,
              width=(7 - k) * Z)
    x, y, r = 1030 * Z, 86 * Z, 31 * Z
    d.ellipse((x - r - 10, y - r - 10, x + r + 10, y + r + 10), fill=INK)
    d.ellipse((x - r, y - r, x + r, y + r), fill=(240, 190, 150))
    cap = [(x + r * 1.3, y - r * .1), (x + r * 1.0, y - r * 1.1), (x + r * .5, y - r * 2.6),
           (x - r * .7, y - r * 1.2), (x - r * 1.3, y - r * .2)]
    d.polygon(cap, fill=(130, 142, 160))
    d.line(cap + cap[:2], fill=INK, width=5 * Z, joint="curve")
    for e in (-12, 8):
        d.ellipse((x + e * Z - 9, y + 4 * Z - 9, x + e * Z + 9, y + 4 * Z + 9), fill=INK)
    d.ellipse((x - 5 * Z, y + 13 * Z, x + 5 * Z, y + 24 * Z), fill=INK)
    person(page, figure("guard", (1160, 552), 190, -1), 190, (44, 62, 150), (240, 190, 150),
           helmet=(130, 142, 160))
    d = ImageDraw.Draw(page)

    # Captions, and the display of its year.
    def caption(box, text, size=19):
        x0, y0, x1, y1 = [v * Z for v in box]
        d.rectangle((x0 + 8, y0 + 8, x1 + 8, y1 + 8), fill=INK)
        d.rectangle((x0, y0, x1, y1), fill=(255, 246, 170), outline=INK, width=4 * Z)
        d.text((x0 + 12 * Z, y0 + 8 * Z), text, font=font("DejaVuSans-BoldOblique", size * Z),
               fill=INK)
    caption((40, 42, 352, 104), "MEANWHILE, SOMEWHERE\nABOVE THE NECK")
    balloon = (1052, 176, 1244, 250)
    d.ellipse([v * Z for v in balloon], fill=(255, 255, 255), outline=INK, width=4 * Z)
    d.polygon([(1100 * Z, 244 * Z), (1066 * Z, 300 * Z), (1136 * Z, 246 * Z)], fill=(255, 255, 255))
    d.line([(1100 * Z, 246 * Z), (1066 * Z, 300 * Z), (1138 * Z, 246 * Z)], fill=INK, width=4 * Z)
    d.text((1148 * Z, 213 * Z), "NOT AGAIN,\nGERALD", font=font("DejaVuSans-BoldOblique", 18 * Z),
           fill=INK, anchor="mm", align="center")
    star = []
    for i in range(28):
        a, q = 2 * math.pi * i / 28, 118 if i % 2 else 82
        star.append(((128 + q * math.cos(a)) * Z, (328 + q * .86 * math.sin(a)) * Z))
    d.polygon(star, fill=(232, 40, 62))
    d.line(star + star[:2], fill=INK, width=6 * Z, joint="curve")
    lettering(page, "x7", (22, 232), 78, (255, 255, 255), turn=8, deep=8)
    d = ImageDraw.Draw(page)
    d.text((128 * Z, 392 * Z), "COMBO", font=font("DejaVuSans-BoldOblique", 24 * Z),
           fill=(255, 246, 170), anchor="mm", stroke_width=4 * Z, stroke_fill=INK)
    person(page, figure("climb", (690, 640), 120), 120, (0, 178, 120), (255, 214, 170))
    save(page.resize((W, H), Image.LANCZOS), out)


main(sys.argv[1])
