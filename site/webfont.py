#!/usr/bin/env python3
"""Turn a cut of the game's own typeface into a web font, for the site.

    python3 site/webfont.py display site/public/font/alcazar-display.woff2
    python3 site/webfont.py text site/public/font/alcazar-text.woff2

The page's headings should be set in the letters the game is set in, not in a
pixel font standing in for them. Alcazar exists only as bitmap atlases
(tools/generate_font.py draws them), so this reads a cut's BMFont pair out of
assets/ and traces the outline of every glyph's lit pixels. It is a font and
not a picture of words, so headings stay text: they wrap, they can be selected
and they are read aloud.

The em is the cut's line height, one unit block per pixel: DISPLAY set at a
multiple of 18 px, and TEXT at a multiple of 10 px, lands every pixel of the
design on whole pixels of the screen.

Outlines are traced around each connected shape rather than stacked from
rectangles, because two rectangles that merely touch show a hairline between
them at any size that is not a whole multiple.

Needs Pillow, fontTools and brotli.
"""

import re
import sys
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
UNIT = 100

Point = tuple[int, int]


def read_cut(cut: str) -> tuple[dict[str, int], list[dict[str, int]], list[dict[str, int]]]:
    common: dict[str, int] = {}
    glyphs, kernings = [], []
    for line in (ROOT / "assets" / f"font_alcazar_{cut}.fnt").read_text().splitlines():
        fields = {k: int(v) for k, v in re.findall(r"(\w+)=(-?\d+)", line)}
        if line.startswith("common "):
            common = fields
        elif line.startswith("char "):
            glyphs.append(fields)
        elif line.startswith("kerning "):
            kernings.append(fields)
    return common, glyphs, kernings


def outlines(lit: set[Point]) -> list[list[Point]]:
    """Closed loops around the lit pixels, y down, ink on the right of travel."""
    edges: dict[Point, list[Point]] = {}
    for x, y in lit:
        for beside, start, end in (
            ((x, y - 1), (x, y), (x + 1, y)),
            ((x + 1, y), (x + 1, y), (x + 1, y + 1)),
            ((x, y + 1), (x + 1, y + 1), (x, y + 1)),
            ((x - 1, y), (x, y + 1), (x, y)),
        ):
            if beside not in lit:
                edges.setdefault(start, []).append(end)
    loops = []
    while edges:
        start = at = next(iter(edges))
        heading = (0, 0)
        loop = []
        while True:
            ways = edges[at]
            # Where two pixels meet only at a corner, turn right: each keeps an
            # outline of its own instead of the two crossing over.
            right = (at[0] - heading[1], at[1] + heading[0])
            to = right if right in ways else ways[0]
            ways.remove(to)
            if not ways:
                del edges[at]
            step = (to[0] - at[0], to[1] - at[1])
            if step != heading:
                loop.append(at)
            at, heading = to, step
            if at == start:
                break
        loops.append(loop)
    return loops


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit("usage: site/webfont.py display|text OUT.woff2")
    cut, out = sys.argv[1], Path(sys.argv[2])
    common, chars, kernings = read_cut(cut)
    atlas = Image.open(ROOT / "assets" / f"font_alcazar_{cut}.png").convert("RGBA")
    base = common["base"]

    order, shapes, metrics, cmap = [".notdef"], {}, {}, {}
    shapes[".notdef"] = TTGlyphPen(None).glyph()
    metrics[".notdef"] = (chars[0]["xadvance"] * UNIT, 0)
    for g in chars:
        name = f"uni{g['id']:04X}"
        lit = set()
        for y in range(g["height"]):
            for x in range(g["width"]):
                r, _g, _b, a = atlas.getpixel((g["x"] + x, g["y"] + y))
                if a > 127 and r > 127:
                    lit.add((g["xoffset"] + x, g["yoffset"] + y))
        pen = TTGlyphPen(None)
        for loop in outlines(lit):
            points = [(x * UNIT, (base - y) * UNIT) for x, y in loop]
            pen.moveTo(points[0])
            for point in points[1:]:
                pen.lineTo(point)
            pen.closePath()
        order.append(name)
        cmap[g["id"]] = name
        shapes[name] = pen.glyph()
        left = min((x for x, _y in lit), default=0)
        metrics[name] = (g["xadvance"] * UNIT, left * UNIT)
    if ord("A") not in cmap or not shapes[cmap[ord("A")]].numberOfContours:
        sys.exit(f"webfont: the {cut} cut has no A; is the atlas still white on clear?")

    em = common["lineHeight"] * UNIT
    ascent, descent = base * UNIT, (base - common["lineHeight"]) * UNIT
    font = FontBuilder(em, isTTF=True)
    font.setupGlyphOrder(order)
    font.setupCharacterMap(cmap)
    font.setupGlyf(shapes)
    font.setupHorizontalMetrics(metrics)
    font.setupHorizontalHeader(ascent=ascent, descent=descent)
    font.setupNameTable({"familyName": f"Alcazar {cut.title()}", "styleName": "Regular"})
    font.setupOS2(sTypoAscender=ascent, sTypoDescender=descent, sTypoLineGap=0,
                  usWinAscent=ascent, usWinDescent=-descent)
    font.setupPost()
    pairs = [k for k in kernings if k["first"] in cmap and k["second"] in cmap and k["amount"]]
    if pairs:
        rules = "\n".join(
            f"pos {cmap[k['first']]} {cmap[k['second']]} {k['amount'] * UNIT};" for k in pairs
        )
        font.addOpenTypeFeatures(f"feature kern {{\n{rules}\n}} kern;")
    font.font.flavor = "woff2"
    out.parent.mkdir(parents=True, exist_ok=True)
    font.save(out)
    print(f"{out}: {len(cmap)} glyphs, {len(pairs)} kerning pairs, {out.stat().st_size} bytes")


if __name__ == "__main__":
    main()
