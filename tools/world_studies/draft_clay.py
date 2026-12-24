"""Draft 7, the Clay World: a table, a lamp, and everything on it pressed by hand.

The one draft with volume. `draft_clay.c` works out the shapes and the light; this file hands
it the two fighters and develops what comes back."""
import os
import subprocess
import sys
import tempfile

import numpy as np

from common import H, W, save
from draft_kit import blur, skeleton

here = os.path.dirname(os.path.abspath(__file__))
# Near limbs come a little towards the eye, far ones go away from it.
SIDE = dict(elbow_f=-.13, hand_f=-.13, tip=-.13, elbow_b=.12, hand_b=.10, knee_f=-.05, foot_f=-.06, knee_b=.05, foot_b=.06)


def joints(pose, x, y, size, face, blade=.62):
    p = skeleton(pose)
    t = np.radians(p["blade"])
    p["tip"] = p["hand_f"] + blade * np.array((np.cos(t), np.sin(t)))
    order = ("hip neck shoulder head elbow_f hand_f tip elbow_b hand_b knee_f foot_f knee_b foot_b").split()
    rows = ["%f %f %f" % (x + face * p[k][0] * size, y + p[k][1] * size, -.25 + SIDE.get(k, 0) * size) for k in order]
    return "\n".join(rows) + "\n%f %d\n" % (size, face)


def main(out, samples=8, part=1):
    with tempfile.TemporaryDirectory() as tmp:
        with open(tmp + "/men", "w") as f:
            f.write(joints("cut", -.78, .125, 2.28, 1) + joints("reel", 1.18, .125, 2.28, -1))
        subprocess.check_call(["gcc", "-O3", "-march=native", "-ffast-math", "-o", tmp + "/t",
                               os.path.join(here, "draft_clay.c"), "-lm", "-lpthread"])
        subprocess.check_call(["nice", tmp + "/t", tmp + "/men", tmp + "/out", str(samples), str(part)])
        a = np.fromfile(tmp + "/out", np.float32).reshape(H // part, W // part, 3).astype(float)
    a = np.nan_to_num(a)
    a += blur(np.clip(a - .9, 0, 3), 16 / part) * .35
    h, w = a.shape[:2]
    Y, X = np.mgrid[0:h, 0:w].astype(float)
    far = np.hypot((X - w * .46) / w, (Y - h * .5) / h)
    a *= (1.06 - .95 * far ** 2)[..., None]
    a = a * 1.02
    a = a * (2.51 * a + .03) / (a * (2.43 * a + .59) + .14)
    a = np.clip(a, 0, 1) ** (1 / 2.2)
    grey = a.mean(-1, keepdims=True)
    a = grey + (a - grey) * 1.10
    a += np.random.default_rng(7).normal(0, .006, (h, w, 1))
    save(a * 255, out)


main(sys.argv[1], *[int(v) for v in sys.argv[2:]])
