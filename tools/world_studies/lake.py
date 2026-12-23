"""World 4, the Lake, as a game of 2026: computed, and then treated as film is."""
import os
import subprocess
import sys
import tempfile

import numpy as np

from common import H, W, fbm, save

here = os.path.dirname(os.path.abspath(__file__))


def traced(samples, part):
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.check_call(["gcc", "-O3", "-march=native", "-ffast-math", "-o", tmp + "/t",
                               os.path.join(here, "lake.c"), "-lm", "-lpthread"])
        subprocess.check_call(["nice", tmp + "/t", tmp + "/out", str(samples), str(part)])
        return np.fromfile(tmp + "/out", np.float32).reshape(H // part, W // part, 3).astype(float)


def blur(a, r):
    """Three passes of a running mean in each direction, which is nearly a bell curve."""
    out = a
    for axis in (0, 1) * 3:
        pad = [(r + 1, r) if k == axis else (0, 0) for k in range(a.ndim)]
        c = np.cumsum(np.pad(out, pad, "edge"), axis)
        n = c.shape[axis]
        out = (np.take(c, range(2 * r + 1, n), axis) - np.take(c, range(n - 2 * r - 1), axis)) / (2 * r + 1)
    return out


def main(out, samples=5, part=1):
    rng = np.random.default_rng(4)
    a = np.nan_to_num(traced(samples, part))
    h, w = a.shape[:2]
    Y, X = np.mgrid[0:h, 0:w].astype(float) * part
    # Breath, in the cold: two of them, for the moment.
    puff = fbm((h, w), 46 / part, rng, 5)
    for x, y, way in ((540, 314, 1), (846, 322, -1)):
        u, v = (X - x) * way, Y - y
        cone = np.exp(-(u - 34) ** 2 / 900 - (v + u * .12) ** 2 / (40 + np.clip(u, 0, 99) * 5)) * (u > -4)
        a += (cone * np.clip(puff * 2.2 - .55, 0, 1) * .26)[..., None] * np.array([.9, .85, .8])
    a += np.clip(blur(np.clip(a - .8, 0, 3), 14 // part + 1), 0, 2) * .5 + blur(np.clip(a - .8, 0, 3), 60 // part + 1) * .35
    far = np.hypot((X - W / 2) / W, (Y - H / 2) / H)
    a *= (1.12 - .85 * far ** 2)[..., None]
    a = np.clip(a - .03, 0, None) * 1.12
    a = a * (2.51 * a + .03) / (a * (2.43 * a + .59) + .14)  # a film's shoulder and toe
    a = np.clip(a, 0, 1) ** (1 / 2.2)
    grey = a.mean(-1, keepdims=True)
    a = grey + (a - grey) * 1.12
    a += (1 - grey) ** 2 * np.array([-.012, .004, .016]) + grey ** 2 * np.array([.018, .002, -.022])
    grain = rng.normal(0, 1, (h, w))
    grain = grain * .6 + np.roll(grain, 1, 0) * .3 + np.roll(grain, 1, 1) * .3
    a += grain[..., None] * .017 * (1 - .5 * grey)
    save(a * 255, out)


main(sys.argv[1], *[int(v) for v in sys.argv[2:]])
