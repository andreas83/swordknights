"""What the eight drafts share: fighters with grown-up proportions, cut into parts.

A draft is a still for a world nobody has asked for yet (docs/world-drafts.md). The eight
differ in what they are made of, so what they share is only the thing they must agree on:
two people fighting. `fighter` answers with outlines, part by part from the far arm to the
near one, and every draft paints, cuts, stitches or leads them in its own way.

A pose names where hips, neck, hands and feet are; knees and elbows follow from the length of
the bones, so no pose can give anybody a longer arm than the last. Needs numpy and Pillow.
"""
import math

import numpy as np
from PIL import Image, ImageDraw

W, H = 1280, 720
THIGH, SHIN, UPPER, FORE = .25, .245, .165, .16

# Body heights, y up, facing right: hips, neck, head, hands and ankles, then the blade's angle.
POSES = {
    "stand": dict(hip=(0, .50), neck=(.01, .80), head=(.03, .905), hand_f=(.10, .50),
                  hand_b=(-.08, .48), foot_f=(.08, .03), foot_b=(-.09, .03), blade=-38),
    "lunge": dict(hip=(0, .37), neck=(.12, .645), head=(.18, .74), hand_f=(.42, .655),
                  hand_b=(-.20, .70), foot_f=(.32, .03), foot_b=(-.40, .035), blade=4),
    "guard": dict(hip=(0, .46), neck=(-.01, .76), head=(.02, .865), hand_f=(.25, .63),
                  hand_b=(-.17, .57), foot_f=(.18, .03), foot_b=(-.19, .03), blade=52),
    "parry": dict(hip=(-.03, .44), neck=(-.09, .735), head=(-.08, .84), hand_f=(.17, .73),
                  hand_b=(-.30, .62), foot_f=(.18, .03), foot_b=(-.26, .03), blade=112),
    "high": dict(hip=(0, .45), neck=(.02, .75), head=(.05, .85), hand_f=(.215, .955),
                 hand_b=(.165, .925), foot_f=(.23, .03), foot_b=(-.25, .03), blade=122),
    "cut": dict(hip=(0, .42), neck=(.10, .705), head=(.16, .80), hand_f=(.36, .50),
                hand_b=(-.17, .60), foot_f=(.29, .03), foot_b=(-.31, .035), blade=-16),
    "leap": dict(hip=(0, .53), neck=(.10, .82), head=(.15, .92), hand_f=(.30, 1.01),
                 hand_b=(-.17, .93), foot_f=(.27, .32), foot_b=(-.34, .25), blade=48),
    "run": dict(hip=(0, .47), neck=(.09, .76), head=(.15, .86), hand_f=(-.13, .60),
                hand_b=(.27, .66), foot_f=(.28, .13), foot_b=(-.33, .13), blade=196),
    "reel": dict(hip=(0, .44), neck=(-.13, .71), head=(-.19, .805), hand_f=(.12, .83),
                 hand_b=(-.38, .82), foot_f=(.24, .05), foot_b=(-.11, .03), blade=72),
    "dazzled": dict(hip=(0, .45), neck=(-.07, .745), head=(-.09, .845), hand_f=(.14, .50),
                    hand_b=(.08, .89), foot_f=(.17, .03), foot_b=(-.20, .03), blade=-22),
    "fall": dict(hip=(0, .52), neck=(-.05, .81), head=(-.08, .91), hand_f=(.20, 1.00),
                 hand_b=(-.29, .95), foot_f=(.20, .16), foot_b=(-.13, .10), blade=80),
}


def joint(a, b, la, lb, side):
    """Where a limb of two bones bends between `a` and `b`, on `side` of the line."""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    n = max(1e-6, np.hypot(*d))
    reach = min(n, (la + lb) * .999)
    along = (la * la - lb * lb + reach * reach) / (2 * reach)
    out = math.sqrt(max(0, la * la - along * along))
    u = d / n
    return a + u * along + np.array((-u[1], u[0])) * out * side


def skeleton(pose):
    p = {k: np.array(v, float) if k != "blade" else v for k, v in POSES[pose].items()}
    p["shoulder"] = p["neck"] * .9 + p["hip"] * .1
    for s in "fb":
        p["knee_" + s] = joint(p["hip"], p["foot_" + s], THIGH, SHIN, 1)
        p["elbow_" + s] = joint(p["shoulder"], p["hand_" + s], UPPER, FORE, -1)
    if pose == "run":
        p["elbow_f"] = joint(p["shoulder"], p["hand_f"], UPPER, FORE, -1)
    return p


def disc(c, r, n=20, squash=1.0):
    t = np.linspace(0, 2 * math.pi, n, endpoint=False)
    return np.stack([c[0] + r * np.cos(t), c[1] + r * squash * np.sin(t)], 1)


def limb(a, b, ra, rb, belly=0.0, at=.35):
    """A tapering bone with round ends, thicker by `belly` at `at` of its length."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    ang = math.atan2(d[1], d[0])
    pts = []
    for t in np.linspace(math.pi / 2, 3 * math.pi / 2, 9):
        pts.append(a + ra * np.array((math.cos(ang + t), math.sin(ang + t))))
    side = np.array((math.sin(ang), -math.cos(ang)))
    for s in (.2, .35, .5, .7):
        r = ra + (rb - ra) * s + belly * math.exp(-((s - at) / .25) ** 2)
        pts.append(a + d * s + side * r)
    for t in np.linspace(-math.pi / 2, math.pi / 2, 9):
        pts.append(b + rb * np.array((math.cos(ang + t), math.sin(ang + t))))
    for s in (.7, .5, .35, .2):
        r = ra + (rb - ra) * s + belly * math.exp(-((s - at) / .25) ** 2)
        pts.append(a + d * s - side * r)
    return np.array(pts)


def turn(points, about, degrees):
    t = math.radians(degrees)
    m = np.array(((math.cos(t), -math.sin(t)), (math.sin(t), math.cos(t))))
    return (np.asarray(points, float)) @ m.T + np.asarray(about)


HATS = {
    # Outlines about the head's middle, head radius 1, facing right.
    "hair": [(-1.05, -.5), (-1.12, .3), (-.75, .95), (0, 1.22), (.7, 1.0), (.98, .45), (.5, .5),
             (.1, .35), (-.2, .1), (-.35, -.7), (-.8, -1.0)],
    "kettle": [(-1.75, .1), (-1.0, .45), (-.8, 1.0), (0, 1.45), (.8, 1.0), (1.0, .45),
               (1.75, .1), (1.0, .12), (-1.0, .12)],
    "sallet": [(-1.9, -.75), (-1.15, .1), (-1.05, .8), (-.3, 1.3), (.5, 1.2), (1.1, .6),
               (1.25, .12), (.2, .05), (-.4, -.3), (-1.1, -.75)],
    "great": [(-1.05, -1.15), (-1.12, .7), (-.7, 1.2), (.7, 1.2), (1.15, .7), (1.22, 0),
              (1.05, -1.0), (.4, -1.3), (-.6, -1.3)],
    "norman": [(-1.05, .0), (-.9, .65), (.1, 1.75), (.85, .7), (1.05, .15), (1.12, .1),
               (1.18, -.45), (.98, -.45), (.92, .08)],
    "straw": [(-2.2, .15), (0, 1.45), (2.2, .15), (1.0, .3), (0, .36), (-1.0, .3)],
    "hood": [(-1.3, -1.3), (-1.45, .2), (-1.2, 1.0), (-.3, 1.4), (.6, 1.2), (1.0, .6),
             (.55, .55), (.3, 0), (.35, -.8), (.5, -1.4), (-.4, -1.7)],
    "cap": [(-1.05, .2), (-.95, .85), (0, 1.25), (.85, .9), (1.05, .25)],
}


def fighter(pose, at, size, face=1, hat="hair", coat=.16, flare=.10, cloak=0.0, sash=0.0,
            blade=.62, stout=1.0, wind=0.0):
    """The parts of one fighter, far to near: a list of (name, [outlines]) in pixels.

    `at` is the floor under the hips. `coat` is how far the skirt hangs below the hips and
    `flare` how wide it swings; `cloak` and `sash` are lengths, 0 for none; `wind` blows both
    back. Outlines of one part overlap and are meant to be painted as one."""
    p = skeleton(pose)
    k = stout
    up = p["neck"] - p["hip"]
    up = up / np.hypot(*up)
    fwd = np.array((up[1], -up[0]))
    parts = []

    def leg(s):
        kn, an = p["knee_" + s], p["foot_" + s]
        parts.append(("leg_" + s, [limb(p["hip"], kn, .062 * k, .044 * k, .008, .3),
                                   limb(kn, an, .043 * k, .025 * k, .012, .3)]))
        shin = an - kn
        tilt = math.degrees(math.atan2(shin[1], shin[0])) + 90
        toe = 0 if an[1] < .05 else tilt * .8 - (18 if s == "b" else 0)
        if s == "b" and an[1] < .05 and pose == "lunge":
            toe = -14
        boot = [(-.034, .10), (.034, .10), (.034, .035), (.105, -.002), (.112, -.03),
                (-.042, -.03), (-.046, .0)]
        shaft = turn([(-.036, .02), (-.040, .13), (.040, .13), (.036, .02)], an, tilt)
        parts.append(("boot_" + s, [turn(boot, an, toe)[2:], shaft]))

    def arm(s):
        el, ha = p["elbow_" + s], p["hand_" + s]
        parts.append(("arm_" + s, [limb(p["shoulder"], el, .047 * k, .033 * k, .006),
                                   limb(el, ha, .034 * k, .022 * k, .007)]))
        parts.append(("hand_" + s, [disc(ha, .028)]))

    def sword():
        ha, t = p["hand_f"], p["blade"]
        parts.append(("blade", [turn([(.035, .017), (blade * .82, .012), (blade, 0),
                                      (blade * .82, -.012), (.035, -.017)], ha, t)]))
        parts.append(("hilt", [turn([(.025, .075), (.043, .075), (.043, -.075), (.025, -.075)],
                                    ha, t),
                               turn([(-.07, .011), (.03, .011), (.03, -.011), (-.07, -.011)],
                                    ha, t), disc(ha - .075 * np.array(
                                        (math.cos(math.radians(t)), math.sin(math.radians(t)))),
                                        .018, 10)]))

    neck, hip = p["neck"], p["hip"]
    if cloak:
        a, b = neck - fwd * .02, neck - fwd * .075 - up * .02
        foot = hip - fwd * (.13 + .5 * wind) + np.array((-.02, -cloak + hip[1] * 0))
        foot[1] = max(foot[1], .05)
        far = foot - np.array((.12 + .16 * wind, -.03 - .1 * wind))
        mid = (b + far) / 2 - fwd * .03 + np.array((0, .04 * wind))
        fold = (foot + far) / 2 + np.array((.0, .035))
        parts.append(("cloak", [np.array([a + fwd * .06, a + up * .03, b, mid, far, fold, foot,
                                          hip - fwd * .02])]))
    arm("b")
    leg("b")
    leg("f")
    if sash:
        a = hip - fwd * .06 + up * .06
        pts = [a + np.array((0, .018))]
        low = []
        for i in range(1, 7):
            s = i / 6
            c = a + np.array((-sash * s, -.12 * s * (1 - wind) + .03 * math.sin(s * 6)))
            w = .018 + .012 * s
            pts.append(c + np.array((0, w)))
            low.append(c - np.array((0, w)))
        parts.append(("sash", [np.array(pts + low[::-1] + [a - np.array((0, .018))])]))
    if coat:
        kf, kb = p["knee_f"] - hip, p["knee_b"] - hip
        hem_f = hip + kf / np.hypot(*kf) * coat * 1.12 + np.array((flare * .55, 0))
        hem_b = hip + kb / np.hypot(*kb) * coat * 1.12 - np.array((flare * (.6 + wind), 0))
        mid = (hem_f + hem_b) / 2 - np.array((0, .012))
        parts.append(("coat", [np.array([hip + fwd * .062 * k + up * .07, hip + fwd * .07 * k,
                                         hem_f, mid, hem_b, hip - fwd * .075 * k,
                                         hip - fwd * .062 * k + up * .07])]))
    chest = [neck + fwd * .035, neck + fwd * .078 * k - up * .07, neck + fwd * .082 * k - up * .13,
             hip + fwd * .060 * k + up * .07, hip + fwd * .068 * k, hip - fwd * .068 * k,
             hip - fwd * .060 * k + up * .07, neck - fwd * .078 * k - up * .11,
             neck - fwd * .075 * k - up * .04, neck - fwd * .035 + up * .005]
    parts.append(("torso", [np.array(chest)]))
    parts.append(("belt", [np.array([hip + fwd * .066 * k + up * .075, hip + fwd * .069 * k + up * .045,
                                     hip - fwd * .068 * k + up * .045,
                                     hip - fwd * .066 * k + up * .075])]))
    head, r = p["head"], .058
    tilt = math.degrees(math.atan2(up[1], up[0])) - 90
    tilt *= .6
    parts.append(("neck", [limb(neck - up * .01, head - up * .03, .030, .026)]))
    face_line = [(-.85, .75), (0, 1.08), (.75, .75), (.88, .35), (.86, .12), (1.12, -.18),
                 (.88, -.3), (.86, -.62), (.66, -1.08), (.2, -1.12), (-.45, -.72), (-.92, -.1)]
    parts.append(("head", [turn(np.array(face_line) * r, head, tilt)]))
    if hat:
        parts.append(("hat", [turn(np.array(HATS[hat]) * r, head, tilt)]))
    sword()
    arm("f")
    out = []
    for name, polys in parts:
        moved = []
        for q in polys:
            q = np.asarray(q, float)
            moved.append(np.stack([at[0] + face * q[:, 0] * size, at[1] - q[:, 1] * size], 1))
        out.append((name, moved))
    return out


def smooth(points, n=6, closed=True):
    """A Catmull-Rom curve through `points`."""
    p = np.asarray(points, float)
    if closed:
        p = np.vstack([p[-1:], p, p[:2]])
    else:
        p = np.vstack([p[:1], p, p[-1:]])
    out = []
    t = np.linspace(0, 1, n, endpoint=False)[:, None]
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2
                         + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed:
        out.append(p[-1:])
    return np.vstack(out)


def fill(polys, scale=1, size=(W, H)):
    """The union of `polys` as a boolean picture `scale` times as large."""
    m = Image.new("L", (int(size[0] * scale), int(size[1] * scale)), 0)
    d = ImageDraw.Draw(m)
    for q in polys:
        d.polygon([(float(x) * scale, float(y) * scale) for x, y in q], fill=255)
    return np.asarray(m) > 127


def stroke(points, width, scale=1, size=(W, H), closed=False):
    """A line with round joints as a boolean picture."""
    m = Image.new("L", (int(size[0] * scale), int(size[1] * scale)), 0)
    d = ImageDraw.Draw(m)
    q = [(float(x) * scale, float(y) * scale) for x, y in points]
    if closed:
        q.append(q[0])
    line(d, q, width * scale, 255)
    return np.asarray(m) > 127


def line(d, q, width, colour):
    w = max(1, int(round(width)))
    d.line(q, fill=colour, width=w, joint="curve")
    r = width / 2
    if w > 2:
        for x, y in (q[0], q[-1]):
            d.ellipse((x - r, y - r, x + r, y + r), fill=colour)


def blur(a, radius):
    """A soft copy of a float picture (gaussian, by Fourier; edges are held, not wrapped)."""
    a = np.asarray(a, float)
    if a.ndim == 3:
        return np.stack([blur(a[..., i], radius) for i in range(a.shape[2])], 2)
    pad = int(radius * 3) + 1
    b = np.pad(a, pad, mode="edge")
    fy, fx = np.fft.fftfreq(b.shape[0])[:, None], np.fft.rfftfreq(b.shape[1])[None]
    g = np.exp(-2 * (math.pi * radius) ** 2 * (fx * fx + fy * fy))
    return np.fft.irfft2(np.fft.rfft2(b) * g, b.shape)[pad:-pad, pad:-pad]


def around(mask, pad):
    """The part of a picture that `mask` touches and `pad` pixels more, as two slices."""
    ys, xs = np.flatnonzero(mask.any(1)), np.flatnonzero(mask.any(0))
    if not len(ys):
        return slice(0, 1), slice(0, 1)
    return (slice(max(0, ys[0] - pad), ys[-1] + pad + 1), slice(max(0, xs[0] - pad), xs[-1] + pad + 1))


def rgb(code):
    return np.array([int(code[i:i + 2], 16) for i in (0, 2, 4)], float)


def shrink(a, scale):
    """A picture `scale` times too large, averaged down."""
    h, w = a.shape[0] // scale, a.shape[1] // scale
    return a[:h * scale, :w * scale].reshape(h, scale, w, scale, -1).mean((1, 3)).squeeze()


def save_small(picture, path):
    """Save with 256 colours, for a sheet of few hues whose texture packs badly."""
    if not isinstance(picture, Image.Image):
        picture = Image.fromarray(np.clip(picture, 0, 255).astype(np.uint8))
    picture.convert("RGB").quantize(256, Image.MEDIANCUT, 2, dither=Image.FLOYDSTEINBERG).save(path, optimize=True)


if __name__ == "__main__":
    # Every pose side by side, to look at when one is changed.
    import sys
    sheet = Image.new("RGB", (1500, 760), "white")
    pen = ImageDraw.Draw(sheet)
    tones = dict(blade="silver", head="#c98", hand_f="#c98", hand_b="#a76", hat="#335", belt="gold",
                 torso="#c33", coat="#b22", arm_f="#e55", arm_b="#811", cloak="#457", sash="orange")
    hats = list(HATS)
    for i, name in enumerate(POSES):
        spot = (130 + 250 * (i % 6), 340 + 370 * (i // 6))
        for part, outlines in fighter(name, spot, 290, hat=hats[i % len(hats)], cloak=.4 * (i % 2),
                                      sash=.3 * (i % 3 == 0)):
            for q in outlines:
                pen.polygon([tuple(v) for v in q], fill=tones.get(part, "#544"))
    sheet.save(sys.argv[1])
