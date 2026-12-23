"""What the seven world studies share: a frame, a skeleton, a few noises.

A study is a still that settles how a world of the second journey is drawn
(docs/journey.md) before any of it is built. Every one is computed, like the rest of the
game's art. They need numpy and Pillow; world 4 and 7 need a C compiler as well.
"""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFont

W, H = 1280, 720

# Joints in body heights, y up, the feet's floor at 0, facing right.
POSES = {
    "lunge": dict(hip=(0, .43), neck=(.13, .76), head=(.17, .89), elbow_f=(.32, .73),
                  hand_f=(.51, .74), tip=(1.08, .77), elbow_b=(-.08, .62), hand_b=(-.26, .72),
                  knee_f=(.27, .30), foot_f=(.29, 0), knee_b=(-.2, .23), foot_b=(-.46, 0)),
    "guard": dict(hip=(0, .47), neck=(.02, .79), head=(.04, .92), elbow_f=(.17, .63),
                  hand_f=(.31, .70), tip=(.56, 1.16), elbow_b=(-.13, .6), hand_b=(-.02, .5),
                  knee_f=(.15, .27), foot_f=(.17, 0), knee_b=(-.1, .24), foot_b=(-.22, 0)),
    "hurt": dict(hip=(0, .45), neck=(-.15, .73), head=(-.23, .85), elbow_f=(.06, .74),
                 hand_f=(.2, .88), tip=(.52, 1.3), elbow_b=(-.32, .64), hand_b=(-.4, .8),
                 knee_f=(.17, .28), foot_f=(.27, .02), knee_b=(-.02, .22), foot_b=(-.13, 0)),
    "stand": dict(hip=(0, .5), neck=(0, .82), head=(.01, .94), elbow_f=(.07, .63),
                  hand_f=(.13, .47), tip=(.52, .12), elbow_b=(-.07, .64), hand_b=(-.06, .46),
                  knee_f=(.05, .26), foot_f=(.07, 0), knee_b=(-.04, .25), foot_b=(-.08, 0)),
    "float": dict(hip=(0, .5), neck=(.17, .76), head=(.25, .87), elbow_f=(.36, .78),
                  hand_f=(.5, .9), tip=(.95, 1.22), elbow_b=(-.02, .86), hand_b=(-.17, .97),
                  knee_f=(.2, .33), foot_f=(.02, .16), knee_b=(-.18, .33), foot_b=(-.36, .2)),
    "climb": dict(hip=(0, .45), neck=(.05, .77), head=(.08, .9), elbow_f=(.2, .9),
                  hand_f=(.24, 1.08), tip=(-.3, .3), elbow_b=(.14, .95), hand_b=(.1, 1.1),
                  knee_f=(.17, .33), foot_f=(.14, .08), knee_b=(-.03, .22), foot_b=(-.08, 0)),
}


def figure(pose, at, size, face=1):
    """The joints of `pose` in pixels, its feet's floor at `at`."""
    return {k: (at[0] + face * x * size, at[1] - y * size) for k, (x, y) in POSES[pose].items()}


def limbs(j):
    """Bones from the far side to the near one: name, joints, thickness in body heights."""
    return [("arm_b", [j["neck"], j["elbow_b"], j["hand_b"]], .065),
            ("leg_b", [j["hip"], j["knee_b"], j["foot_b"]], .085),
            ("body", [j["neck"], j["hip"]], .15),
            ("leg_f", [j["hip"], j["knee_f"], j["foot_f"]], .09),
            ("arm_f", [j["neck"], j["elbow_f"], j["hand_f"]], .07)]


def font(name, size):
    root = "/usr/share/fonts/truetype/dejavu/"
    return ImageFont.truetype(root + name + ".ttf", size)


def value_noise(shape, cell, rng):
    """Smooth noise in 0..1, one lattice point every `cell` pixels."""
    h, w = shape
    cy, cx = (cell, cell) if np.isscalar(cell) else cell
    grid = rng.random((int(h / cy) + 3, int(w / cx) + 3))
    y, x = np.arange(h) / cy, np.arange(w) / cx
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = (y - yi)[:, None], (x - xi)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a, b = grid[yi][:, xi], grid[yi][:, xi + 1]
    c, d = grid[yi + 1][:, xi], grid[yi + 1][:, xi + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(shape, cell, rng, octaves=5):
    out, amp, total = np.zeros(shape), 1.0, 0.0
    for i in range(octaves):
        size = np.maximum(np.array(cell) / 2 ** i, 1.0)
        out += amp * value_noise(shape, tuple(np.broadcast_to(size, 2)), rng)
        total += amp
        amp *= .5
    return out / total


def over(base, colour, alpha):
    """`colour` laid on the float picture `base` by the mask `alpha`."""
    return base + (np.asarray(colour, float) - base) * alpha[..., None]


def mask_of(draw_it, size=(W, H), scale=2):
    """What `draw_it(draw, scale)` paints white, as 0..1, drawn large and reduced."""
    big = Image.new("L", (size[0] * scale, size[1] * scale), 0)
    draw_it(ImageDraw.Draw(big), scale)
    return np.asarray(big.resize(size, Image.LANCZOS), float) / 255


def bone(d, points, width, fill):
    d.line(points, fill=fill, width=max(1, int(round(width))), joint="curve")
    r = width / 2
    for x, y in points:
        d.ellipse((x - r, y - r, x + r, y + r), fill=fill)


def save(picture, path):
    if not isinstance(picture, Image.Image):
        picture = Image.fromarray(np.clip(picture, 0, 255).astype(np.uint8))
    picture.convert("RGB").save(path, optimize=True)


def lerp(a, b, t):
    return a + (b - a) * t


def wave(x, *parts):
    return sum(a * math.sin(x * f + p) for a, f, p in parts)
