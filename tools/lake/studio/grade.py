"""The last step of a film: a little light bleeding out of the bright parts, cold shadows, warm
light, a darker edge and grain. args: in.png out.png [flat]   (flat: no edge, no grain)"""
import sys

import bpy
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
flat = "flat" in args
image = bpy.data.images.load(args[0])
image.colorspace_settings.name = "Non-Color"
w, h = image.size
a = np.array(image.pixels[:], np.float32).reshape(h, w, 4)[..., :3]


def blur(p, r):
    k = np.exp(-.5 * (np.arange(-int(3 * r), int(3 * r) + 1) / r) ** 2)
    k /= k.sum()
    m = len(k) // 2
    for axis in (0, 1):
        q = np.pad(p, [(m, m) if i == axis else (0, 0) for i in range(3)], mode="edge")
        p = sum(c * np.take(q, np.arange(i, i + p.shape[axis]), axis=axis) for i, c in enumerate(k))
    return p


light = np.clip((a - .72) / .28, 0, 1)
s = 4                                                    # a glow needs no more than a quarter
small = light[:h // s * s, :w // s * s].reshape(h // s, s, w // s, s, 3).mean((1, 3))
glow = sum(blur(small, w / s * r) * c for r, c in ((.006, .10), (.025, .08)))
yi, xi = np.clip(np.linspace(0, h // s - 1, h), 0, None), np.linspace(0, w // s - 1, w)
y0, x0 = yi.astype(int), xi.astype(int)
y1, x1 = np.minimum(y0 + 1, h // s - 1), np.minimum(x0 + 1, w // s - 1)
fy, fx = (yi - y0)[:, None, None], (xi - x0)[None, :, None]
glow = (glow[y0][:, x0] * (1 - fx) + glow[y0][:, x1] * fx) * (1 - fy) \
    + (glow[y1][:, x0] * (1 - fx) + glow[y1][:, x1] * fx) * fy
a = 1 - (1 - a) * (1 - glow)
y = (a @ np.array([.2126, .7152, .0722], np.float32))[..., None]
curve = y + .30 * (y - .42) * y * (1 - y) * 4            # a soft S around the mist's grey
a = a * (curve / np.maximum(y, 1e-3))
cold, warm = np.array([.965, 1., 1.055]), np.array([1.02, 1., .965])
a = a * (cold + (warm - cold) * np.clip(y * 1.25 - .15, 0, 1))
if flat:
    a = a * np.array([.945, .995, 1.05])
if not flat:
    v, u = np.mgrid[0:h, 0:w]
    r = np.hypot((u / w - .5) * 1.1, v / h - .5)
    a = a * (1 - .34 * np.clip((r - .28) / .5, 0, 1) ** 1.6)[..., None]
    a = a + (np.random.default_rng(3).normal(0, .012, (h, w)))[..., None] * (1 - np.clip(y, 0, 1) * .5)
out = bpy.data.images.new("out", w, h)
out.colorspace_settings.name = "Non-Color"
out.pixels[:] = np.concatenate([np.clip(a, 0, 1), np.ones((h, w, 1))], 2).astype(np.float32).ravel()
out.filepath_raw = args[1]
out.file_format = "PNG"
out.save()
