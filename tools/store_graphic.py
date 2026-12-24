#!/usr/bin/env python3
"""The feature graphic of the Google Play listing: five worlds, cut by one stroke each.

    tools/store_graphic.py SHOTS OUT.png

SHOTS is the directory tools/store_pictures.sh has filled, a folder to a world. The game's
whole claim is that no two of its worlds look alike, so the graphic is nothing but that:
five frames of play side by side, leaning as a blade leans, with whoever fights there in the
middle of each. Drawn at twice the size and halved; the store shows it at the size of a stamp.
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import wordmark  # noqa: E402  (the title's own pixels)

SIZE = (2048, 1000)
LEAN = 150
GAP = 14
INK = (16, 12, 20)
PAPER = (255, 241, 214)
CRIMSON = (178, 34, 62)
# World: what its strip is centred on, in the shot, how many of its pixels are as high as
# the graphic, and how far down the graphic that point sits.
WORLDS = [
    ("light", 1800, 900, 1000, 0.66),
    ("comic", 2300, 1250, 1300, 0.66),
    ("lake", 1760, 1210, 1560, 0.66),
    ("china", 2250, 990, 1560, 0.66),
    ("moon", 2130, 1290, 1420, 0.66),
]


def strip(picture, x, y, high, down):
    """The whole graphic filled from the shot, so that its point lies at (0, down)."""
    scale = SIZE[1] / high
    wide = SIZE[0] / scale
    left, top = x - wide / 2, y - high * down
    return picture.transform(SIZE, Image.AFFINE,
                             (1 / scale, 0, left, 0, 1 / scale, top), Image.BICUBIC)


def title(on):
    lit = wordmark.lit_pixels("SWORDKNIGHTS")[0]
    left, top = min(x for x, _ in lit), min(y for _, y in lit)
    wide = max(x for x, _ in lit) - left + 1
    px = 1640 // wide
    at = ((SIZE[0] - wide * px) // 2, 84)
    pen = ImageDraw.Draw(on)

    def lay(dx, dy, grow, tone):
        for x, y in lit:
            a, b = at[0] + (x - left) * px + dx, at[1] + (y - top) * px + dy
            pen.rectangle((a - grow, b - grow, a + px - 1 + grow, b + px - 1 + grow), fill=tone)

    lay(px // 2, px // 2, px, INK)
    lay(0, 0, px, INK)
    for step in range(px, 0, -2):
        lay(step * 3 // 4, step, 0, CRIMSON)
    lay(0, 0, 0, PAPER)


def main():
    shots, out = Path(sys.argv[1]), sys.argv[2]
    graphic = Image.new("RGB", SIZE, INK)
    each = (SIZE[0] + LEAN) / len(WORLDS)
    for i, (name, x, y, high, down) in enumerate(WORLDS):
        picture = Image.open(shots / name / "00.png").convert("RGB")
        middle = (i + 0.5) * each - LEAN / 2 + LEAN * (0.5 - down)
        filled = strip(picture, x - (middle - SIZE[0] / 2) * high / SIZE[1], y, high, down)
        left, right = i * each + GAP / 2, (i + 1) * each - GAP / 2
        if i == 0:
            left -= LEAN
        if i == len(WORLDS) - 1:
            right += LEAN
        mask = Image.new("L", SIZE, 0)
        ImageDraw.Draw(mask).polygon(
            [(left, 0), (right, 0), (right - LEAN, SIZE[1]), (left - LEAN, SIZE[1])], fill=255)
        graphic.paste(filled, (0, 0), mask)
    title(graphic)
    graphic.resize((SIZE[0] // 2, SIZE[1] // 2), Image.LANCZOS).save(out, optimize=True)


if __name__ == "__main__":
    main()
