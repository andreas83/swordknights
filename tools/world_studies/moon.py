"""World 7, the Moon, as a game of the year 3000: two values, no display, a polite voice."""
import os
import subprocess
import sys
import tempfile

import numpy as np

from common import H, W, fbm, font, mask_of, save

here = os.path.dirname(os.path.abspath(__file__))


def traced(name):
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.check_call(["gcc", "-O3", "-march=native", "-ffast-math", "-o", tmp + "/t",
                               os.path.join(here, name), "-lm", "-lpthread"])
        subprocess.check_call([tmp + "/t", tmp + "/out"])
        return np.fromfile(tmp + "/out", np.float32).reshape(H, W, 3).astype(float)


def main(out):
    rng = np.random.default_rng(9)
    Y, X = np.mgrid[0:H, 0:W].astype(float)
    a = traced("moon.c")
    lit, thing, empty = a[..., 0], a[..., 1], a[..., 2]
    pic = np.clip((lit - .10) / .05, 0, 1)  # lit, or not: no value between
    # Dust is not grey here either: it is white with black grains, fewer towards the sun.
    grain = rng.random((H, W))
    dust = (thing < .05) & (empty < .5)
    pic = np.where(dust, pic * (grain < .42 + lit * 1.0), pic)
    visor = (np.abs(thing - .5) < .02)
    pic = np.where(visor, np.clip((lit - .2) / .05, 0, 1), pic)
    # A fighter keeps a line round him, white on the dark and dark on the white, or half of
    # him would be nowhere.
    who = ((np.abs(thing - .2) < .02) | (np.abs(thing - .3) < .02) | (np.abs(thing - .4) < .02)
           | visor) & (empty < .5)
    grow = who.copy()
    for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
        for k in (1, 2):
            grow |= np.roll(who, (dy * k, dx * k), (0, 1))
    less = who.copy()
    for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        less &= np.roll(who, (dy, dx), (0, 1))
    pic = np.where(who & ~less, 1.0, pic)
    around = grow & ~who
    sky = np.where(around, 0, empty)
    pic = np.where(around, 0.0, pic)
    stars = np.zeros((H, W))
    for _ in range(170):
        x, y = rng.integers(2, W - 2), rng.integers(2, 520)
        stars[y, x] = 1
        if rng.random() < .12:
            stars[y, x - 1:x + 2] = 1
            stars[y - 1:y + 2, x] = 1
    # Earth, half of it at home.
    cx, cy, r = 1010, 176, 104
    q = np.hypot(X - cx, Y - cy)
    disc = np.clip(r - q, 0, 1)
    u, v = (X - cx) / r, (Y - cy) / r
    bulge = np.sqrt(np.clip(1 - u * u - v * v, .02, 1))
    land = fbm((H, W), 74, rng, 6)
    cloud = fbm((H, W), (12, 60), rng, 4)
    day = np.clip((-u * .80 - v * .34 + bulge * .42 - .06) * 30, 0, 1)
    lines = ((np.arcsin(np.clip(v, -1, 1)) * 26) % 1 < .5)
    face = np.where(land > .52, 1.0, np.where(cloud > .6, 1.0, lines * 1.0))
    rim = np.exp(-((q - r) / .9) ** 2)
    earth = np.maximum(face * day, rim * .9)
    stars *= (q > r + 2)
    pic = pic * (1 - sky) + sky * np.maximum(stars, earth * np.maximum(disc, rim))

    def words(d, z):
        f = font("DejaVuSans-ExtraLight", 23 * z)
        for i, line in enumerate(("HE HAS STOPPED MOVING.", "WE ASSUME THAT HE IS HAPPY NOW.")):
            x = 70 * z
            for letter in line:
                d.text((x, (92 + i * 36) * z), letter, font=f, fill=255)
                x += d.textlength(letter, font=f) + 3 * z
    pic = np.maximum(pic, mask_of(words, scale=3))
    save(np.repeat(pic[..., None], 3, 2) * 255, out)


if __name__ == "__main__":
    main(sys.argv[1])
