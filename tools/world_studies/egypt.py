"""World 3, Egypt, as a game of 1992: 320 by 180, sixteen colours, a score on top."""
import random
import sys

from PIL import Image, ImageDraw

from common import H, W, figure, limbs, save

w, h = 320, 180
C = dict(black=(12, 8, 16), night=(44, 28, 52), brown=(96, 52, 28), clay=(156, 84, 40),
         ochre=(204, 136, 60), sand=(236, 188, 104), pale=(252, 232, 172), white=(252, 252, 244),
         blue=(28, 72, 152), sky=(64, 156, 204), green=(24, 120, 84), mint=(108, 196, 132),
         red=(212, 20, 32), dark=(116, 8, 24), gold=(252, 204, 36), grey=(148, 148, 164))
FONT = {
    "A": "0E111F1111", "C": "0F1010100F", "D": "1E1111111E", "E": "1F101E101F", "G": "0F1013110F",
    "I": "0E0404040E", "K": "1112141213", "L": "101010101F", "M": "111B151111", "N": "1119151311",
    "O": "0E1111110E", "R": "1E111E1211", "S": "0F100E011E", "T": "1F04040404", "V": "1111110A04",
    "X": "110A040A11", "Y": "110A040404", "P": "1E111E1010", "H": "11111F1111", "U": "111111110E",
    "0": "0E1315190E", "1": "040C04040E", "2": "1E010E101F", "3": "1E010E011E", "4": "12121F0202",
    "7": "1F02040808", "8": "0E110E110E", "9": "0E110F010E", " ": "0000000000", "!": "0404040004",
}
rnd = random.Random(7)


def text(d, words, x, y, colour, shadow="black"):
    for ink, off in ((shadow, 1), (colour, 0)):
        cx = x + off
        for letter in words:
            rows = FONT[letter]
            for r in range(5):
                bits = int(rows[r * 2:r * 2 + 2], 16)
                for c in range(5):
                    if bits >> (4 - c) & 1:
                        d.point((cx + c, y + off + r), fill=C[ink])
            cx += 6


def sign(d, x, y, kind, ink):
    """One of ten signs of its own making, nine by nine: rows of them read as writing."""
    c = C[ink]
    if kind == 0:
        d.ellipse((x + 1, y + 1, x + 7, y + 7), outline=c)
        d.point((x + 4, y + 4), c)
    elif kind == 1:
        d.line((x, y + 3, x + 2, y + 1, x + 4, y + 3, x + 6, y + 1, x + 8, y + 3), c)
        d.line((x, y + 6, x + 2, y + 4, x + 4, y + 6, x + 6, y + 4, x + 8, y + 6), c)
    elif kind == 2:
        d.line((x + 1, y + 3, x + 4, y + 1, x + 8, y + 3, x + 4, y + 5, x + 1, y + 3), c)
        d.point((x + 4, y + 3), c)
        d.line((x + 4, y + 5, x + 3, y + 8), c)
    elif kind == 3:
        d.polygon((x + 1, y + 8, x + 4, y, x + 7, y + 8), outline=c)
    elif kind == 4:
        d.line((x + 1, y + 8, x + 3, y + 8, x + 3, y + 4, x + 7, y + 4, x + 7, y + 8), c)
        d.line((x + 3, y + 4, x + 2, y + 1, x, y + 1), c)
    elif kind == 5:
        d.rectangle((x + 1, y + 2, x + 7, y + 7), outline=c)
        d.line((x + 4, y + 2, x + 4, y + 7), c)
    elif kind == 6:
        d.line((x + 4, y, x + 4, y + 8), c)
        d.ellipse((x + 2, y, x + 6, y + 3), outline=c)
        d.line((x + 2, y + 5, x + 6, y + 5), c)
    elif kind == 7:
        d.arc((x, y + 2, x + 8, y + 10), 180, 360, c)
        d.line((x, y + 6, x + 8, y + 6), c)
    elif kind == 8:
        for k in (1, 4, 7):
            d.line((x + k, y + 1, x + k, y + 7), c)
    else:
        d.polygon((x, y + 5, x + 5, y + 2, x + 8, y + 2, x + 6, y + 6, x + 2, y + 7), outline=c)
        d.line((x + 4, y + 7, x + 4, y + 9), c)


def sprite(img, pose, at, size, face, cloth, skin, hat="round", headless=False, outline="black"):
    """A figure on the pixel grid: ink one pixel round it, no smoothing anywhere."""
    j = figure(pose, at, size, face)
    j = {k: (round(x), round(y)) for k, (x, y) in j.items()}
    m = Image.new("L", img.size, 0)
    md = ImageDraw.Draw(m)
    md.line([j["hand_f"], j["tip"]], fill=90, width=1)
    for name, p, t in limbs(j):
        shade = {"body": 60, "leg_b": 50, "leg_f": 60, "arm_b": 40, "arm_f": 70}[name]
        md.line(p, fill=shade, width=5 if name == "body" else 3)
    hx, hy = j["hip"]
    md.polygon([(hx - 4, hy - 3), (hx + 4, hy - 3), (hx + 6, hy + 5), (hx - 6, hy + 5)], fill=100)
    x, y = j["head"]
    if not headless:
        md.rectangle((x - 2, y - 3, x + 2, y + 2), fill=70)
        md.point((x + 2 * face, y - 1), fill=10)
        if hat == "cloth":
            md.rectangle((x - 3, y - 4, x + 2, y - 2), fill=110)
            md.line((x - 3 * face, y - 3, x - 4 * face, y + 4), fill=110, width=2)
        elif hat == "jackal":
            md.rectangle((x - 3, y - 3, x + 3, y + 1), fill=10)
            md.line((x + 3 * face, y, x + 6 * face, y), fill=10, width=2)
            md.line((x - 2, y - 4, x - 2, y - 7), fill=10)
            md.line((x + 1, y - 4, x + 1, y - 7), fill=10)
    colours = {90: "white", 60: skin, 50: skin, 40: skin, 70: skin, 100: cloth, 110: cloth, 10: "black"}
    px, mp = img.load(), m.load()
    for yy in range(1, img.height - 1):
        for xx in range(1, img.width - 1):
            if mp[xx, yy] == 0 and any(mp[xx + a, yy + b] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[xx, yy] = C[outline]
    for yy in range(img.height):
        for xx in range(img.width):
            if mp[xx, yy]:
                px[xx, yy] = C[colours[mp[xx, yy]]]
    return j


def painted(d, x, y, face, ink, act="walk", headless=False):
    """A figure of the wall: flat, in profile, shoulders to the front."""
    c = C[ink]
    d.polygon((x - 4, y - 22, x + 4, y - 22, x + 2, y - 13, x - 2, y - 13), fill=c)
    d.polygon((x - 3, y - 13, x + 3, y - 13, x + 5, y - 7, x - 4, y - 7), fill=C["white"])
    d.line((x - 2, y - 7, x - 4, y), fill=c, width=2)
    d.line((x + 2, y - 7, x + 4 * face, y), fill=c, width=2)
    if not headless:
        d.rectangle((x - 2, y - 28, x + 2, y - 23), fill=c)
        d.line((x - 3 * face, y - 28, x - 3 * face, y - 21), fill=C["blue"], width=2)
        d.point((x + 1 * face, y - 26), C["white"])
    if act == "strike":
        d.line((x + 4 * face, y - 21, x + 10 * face, y - 26), fill=c, width=2)
        d.line((x + 10 * face, y - 26, x + 20 * face, y - 23), fill=C["gold"])
    else:
        d.line((x + 4 * face, y - 21, x + 9 * face, y - 15), fill=c, width=2)


def main(out):
    img = Image.new("RGB", (w, h), C["black"])
    d = ImageDraw.Draw(img)
    top, floor = 14, 148
    d.rectangle((0, top, w, floor), fill=C["ochre"])
    for y in range(top, floor, 12):  # the courses of the wall, hardly there
        for x in range(-((y // 12) % 2) * 14, w, 28):
            d.point([(x + k, y) for k in range(0, 28, 3)], fill=C["clay"])
            d.point([(x, y + k) for k in range(0, 12, 3)], fill=C["clay"])
    # Two rows of signs, and between them the painted story of the last kill.
    for y in (20, 86):
        d.rectangle((0, y, w, y + 13), fill=C["pale"])
        d.line((0, y - 1, w, y - 1), C["blue"])
        d.line((0, y + 14, w, y + 14), C["blue"])
        for x in range(2, w, 11):
            sign(d, x, y + 2, rnd.randrange(10), rnd.choice(["blue", "clay", "green", "black"]))
    d.rectangle((0, 36, w, 83), fill=C["sand"])
    for x in range(0, w, 8):
        d.rectangle((x, 36, x + 3, 38), fill=C["sky"])
        d.rectangle((x + 4, 36, x + 7, 38), fill=C["red"] if x % 16 else C["green"])
    d.line((0, 80, w, 80), C["clay"])
    painted(d, 104, 79, 1, "clay", "strike")
    painted(d, 137, 79, -1, "clay", headless=True)
    d.rectangle((146, 74, 150, 79), fill=C["clay"])
    for k in range(5):
        d.point((136 + k, 53 - k % 3), C["dark"])
    for x, f in ((196, 1), (214, 1)):
        painted(d, x, 79, f, "clay")
    painted(d, 40, 79, 1, "clay")
    d.polygon((58, 79, 68, 58, 78, 79), outline=C["blue"])

    # Lotus columns, flat, without a shadow: nothing here throws one.
    for x in (20, 166, 292):
        d.rectangle((x - 7, 36, x + 7, floor), fill=C["pale"], outline=C["brown"])
        for y in range(52, floor, 16):
            d.rectangle((x - 6, y, x + 6, y + 3), fill=C["blue"])
            d.rectangle((x - 6, y + 4, x + 6, y + 5), fill=C["red"])
            d.rectangle((x - 6, y + 8, x + 6, y + 9), fill=C["green"])
        d.polygon((x - 13, 28, x + 13, 28, x + 7, 42, x - 7, 42), fill=C["mint"], outline=C["brown"])
        for k in (-8, -3, 3, 8):
            d.line((x + k, 29, x + k // 2, 41), C["green"])

    # Sand from the ceiling. It fills the chamber and lifts whoever stands in it.
    d.rectangle((238, 14, 254, 19), fill=C["black"])
    for y in range(20, 128):
        half = 2 + y // 40
        for x in range(246 - half, 247 + half):
            d.point((x, y), C["pale"] if rnd.random() < .5 else C["gold"])
    for x in range(196, 300):
        heap = floor - max(0, 24 - abs(x - 246) // 2 + rnd.randrange(2))
        d.line((x, heap, x, floor), C["gold"])
        for y in range(heap, floor):
            if (x + y) % 2 and y > heap + 5 or rnd.random() < .08:
                d.point((x, y), C["ochre"])
        d.point((x, heap), C["white"] if x % 3 else C["pale"])

    # The floor, a pit of spikes, one-way stone.
    for x in range(0, w, 16):
        for y in range(floor, h, 16):
            if 64 <= x < 96 and y < 164:
                continue
            d.rectangle((x, y, x + 15, y + 15), fill=C["clay"], outline=C["brown"])
            d.line((x, y, x + 14, y), C["sand"])
            d.line((x, y, x, y + 14), C["ochre"])
            if (x * 7 + y) % 5 == 0:
                sign(d, x + 3, y + 4, (x + y) % 10, "brown")
    d.rectangle((64, floor, 95, 163), fill=C["night"])
    for x in range(64, 96, 8):
        d.polygon((x, 163, x + 3, 152, x + 7, 163), fill=C["grey"], outline=C["black"])
        d.line((x + 3, 153, x + 2, 162), C["white"])

    # The guard steps out of the wall: half of him is still paint.
    j = sprite(img, "guard", (190, floor - 1), 36, -1, "blue", "clay", "jackal")
    keep = img.copy()
    d.rectangle((188, 106, 206, floor - 1), fill=C["ochre"])
    for x in range(188, 206, 3):
        d.point((x, 110), C["clay"])
        d.point((x, 122), C["clay"])
        d.point((x, 134), C["clay"])
    flat = {C["blue"]: C["sky"], C["black"]: C["brown"], C["clay"]: C["clay"], C["white"]: C["pale"]}
    px, kp = img.load(), keep.load()
    for y in range(104, floor):
        for x in range(188, 206):
            if kp[x, y] in flat and kp[x, y] != C["ochre"] and (kp[x, y] != C["clay"] or True):
                if kp[x, y] in (C["blue"], C["black"], C["clay"]) and (x + y) % 2 == 0 \
                        or kp[x, y] == C["black"]:
                    px[x, y] = flat[kp[x, y]]
    d.line((187, 104, 187, floor - 1), C["white"])
    for k in range(9):
        d.point((183 + rnd.randrange(12), 104 + rnd.randrange(42)), C["pale"])

    sprite(img, "lunge", (132, floor - 1), 36, 1, "red", "sand", "none")
    d.rectangle((156, 117, 158, 119), fill=C["white"])  # the spark of the parry
    for a, b in ((-3, 0), (3, 0), (0, -3), (0, 3)):
        d.point((157 + a, 118 + b), C["gold"])
    for k in range(16):
        d.point((44 + rnd.randrange(18), 143 + rnd.randrange(5)), C["red"])
    d.line((36, 147, 62, 147), C["red"])
    d.line((40, 146, 54, 146), C["dark"])
    d.rectangle((50, 141, 55, 146), fill=C["clay"], outline=C["black"])  # somebody's head
    d.point((54, 143), C["white"])

    # The display.
    d.rectangle((0, 0, w, 13), fill=C["black"])
    d.line((0, 13, w, 13), C["gold"])
    text(d, "SCORE 004200", 4, 4, "white", "dark")
    text(d, "HI 019870", 92, 4, "gold", "dark")
    text(d, "ROOM 07", 162, 4, "mint", "green")
    text(d, "LIVES", 220, 4, "white", "dark")
    for k in range(3):
        x = 254 + k * 10
        d.rectangle((x, 3, x + 6, 6), fill=C["red"])
        d.polygon((x, 7, x + 6, 7, x + 3, 10), fill=C["red"])
        d.point((x + 3, 3), C["black"])
        d.point((x + 1, 4), C["white"])
    d.rectangle((32, 84, 118, 102), fill=C["black"], outline=C["gold"])
    d.rectangle((34, 86, 116, 100), outline=C["red"])
    text(d, "GET READY!", 46, 91, "white", "dark")
    save(img.resize((W, H), Image.NEAREST), out)


main(sys.argv[1])
