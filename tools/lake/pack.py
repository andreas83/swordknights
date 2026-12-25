#!/usr/bin/env python3
"""Packs what the Lake was filmed as into the pictures its level loads.

    tools/lake/pack.py figures --poses poses.json --red DIR --blue DIR --ppu 8
    tools/lake/pack.py ground --chunks DIR --ppu 5
    tools/lake/pack.py rest --panorama FILE --props DIR
    tools/lake/pack.py film --name opening --frames DIR

What it reads is made by the scenes described in docs/world-lake.md, which are too large for
the repository; what it writes, to themes/lake/, is what the game needs and nothing else:
trimmed, on as few sheets as they fit, WebP. Beside every sheet is a table of where on it
each picture lies, in the game's units, and for a figure the points of the rig it was posed
from, which is what LakeFilm looks a picture up by.

The ground's table also keeps a fingerprint of the level it was photographed from, because
a stone moved in the level afterwards would be a stone nobody can see
(tests/unit/test_world_lake.gd).
"""

import argparse
import hashlib
import json
import math
import subprocess
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "themes" / "lake"
LEVEL = ROOT / "levels" / "world_lake.txt"
RIG = ["hand_front", "hand_back", "foot_front", "foot_back", "hip", "shoulder", "head"]
CELL = (60, 50, 13)  # units: width, height, and how much of that is below the feet
CHUNK = 368  # units of ground in one picture
TILE = 16
EARTH = (24, 20, 17, 255)
CRACK = 9  # pixels: a little wider than the widest there is
SHEET = 2048
GAP = 2
REST = 1.0  # units over a whole rig: this near to standing still is standing still
STEPS = ("walk", "run", "guard_walk", "guard_run")
LEVEL_OUT = 0.12  # of a whole step, over which a head may rise and fall
SAME = 0.1  # and this near to any other pose is that pose
RIM = (255, 226, 190)  # the low sun, behind them
# The sword as it came is flat to the light. From its upper edge to its lower one:
BEVEL = [1.05, 1.05, 0.72, 0.46, 0.34, 0.30]
GRIP = (22, 34)  # of its handle, the pixels left out: it was made for two hands
HILT = 36  # where the blade begins, after that


def level_print(path: Path = LEVEL) -> str:
    """The solid cells of the level and nothing else of it, as one short word."""
    rows = [r for r in path.read_text().split("\n") if not r.startswith(";")]
    cells = "\n".join("".join(c if c in "#=NX" else " " for c in r).rstrip() for r in rows)
    return hashlib.sha256(cells.rstrip().encode()).hexdigest()[:16]


def shelves(sizes: list[tuple[int, int]]) -> tuple[list[tuple[int, int]], int]:
    """Where each box goes on a sheet SHEET wide, tallest first, and how tall it gets."""
    at = [(0, 0)] * len(sizes)
    x = y = tall = 0
    for i in sorted(range(len(sizes)), key=lambda k: -sizes[k][1]):
        w, h = sizes[i]
        if x + w > SHEET:
            x, y, tall = 0, y + tall + GAP, 0
        at[i] = (x, y)
        x += w + GAP
        tall = max(tall, h)
    return at, y + tall


def trimmed(image: Image.Image) -> tuple[Image.Image, int, int]:
    box = image.getchannel("A").point(lambda a: 255 if a > 6 else 0).getbbox()
    return image.crop(box), box[0], box[1]


def one_body(image: Image.Image) -> Image.Image:
    """The picture without what does not hang together with its largest piece: the cloth
    solver leaves a few specks beside the first pose of a run."""
    step = 4
    small = image.getchannel("A").resize((image.width // step, image.height // step), Image.BOX)
    solid = {(x, y) for y in range(small.height) for x in range(small.width)
             if small.getpixel((x, y)) > 2}
    largest: set[tuple[int, int]] = set()
    while solid:
        edge = [solid.pop()]
        piece = set(edge)
        while edge:
            x, y = edge.pop()
            for near in [(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)]:
                if near in solid:
                    solid.remove(near)
                    piece.add(near)
                    edge.append(near)
        if len(piece) > len(largest):
            largest = piece
    keep = Image.new("L", small.size)
    for spot in largest:
        keep.putpixel(spot, 255)
    out = Image.new("RGBA", image.size)
    out.paste(image, mask=keep.resize(image.size, Image.NEAREST))
    return out


def lit_from_behind(image: Image.Image) -> Image.Image:
    """The figure as the key picture has it: darker than the mist it stands in, and with the
    sun along its upper edges. The studio's own rim is a third of a pixel at this size."""
    alpha = image.getchannel("A")
    deep = image.convert("RGB").point([round(255 * (v / 255) ** 1.18 * 0.94) for v in range(256)] * 3)
    under = ImageChops.offset(alpha, 0, 2)
    under.paste(0, (0, 0, alpha.width, 2))
    top = ImageChops.subtract(alpha, under)
    sides = ImageChops.subtract(alpha, alpha.filter(ImageFilter.MinFilter(3)))
    rim = ImageChops.lighter(top.point(lambda v: round(v * 0.62)), sides.point(lambda v: round(v * 0.26)))
    rim = ImageChops.multiply(rim.filter(ImageFilter.GaussianBlur(0.4)), alpha)
    deep.paste(RIM, mask=rim)
    deep.putalpha(alpha)
    return deep


def forged(sword: Image.Image) -> Image.Image:
    """The sword with a handle for one hand and a blade with two sides to it."""
    out = Image.new("RGBA", (sword.width - GRIP[1] + GRIP[0], sword.height))
    out.paste(sword.crop((0, 0, GRIP[0], sword.height)), (0, 0))
    out.paste(sword.crop((GRIP[1], 0, *sword.size)), (GRIP[0], 0))
    middle = out.height / 2
    for x in range(HILT + 1, out.width):
        for y in range(out.height):
            r, g, b, a = out.getpixel((x, y))
            if a == 0:
                continue
            by = BEVEL[min(5, max(0, int(y - middle + 3)))]
            out.putpixel((x, y), (*(min(255, round(v * by)) for v in (r, g, b)), a))
    return out


def save(image: Image.Image, name: str, quality: int = 92) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    image.save(OUT / name, "WEBP", quality=quality, method=6, exact=False)
    print(f"{name}: {image.width}x{image.height}, {(OUT / name).stat().st_size // 1024} KB")


def twin(rows: list[dict], row: dict) -> bool:
    """Whether a pose is on the sheet already. A roll ends standing, with the coat still in the
    air: two pictures of one pose, and the level could not tell which it means. The calm ones
    come first in the list and stay."""
    for i, other in enumerate(rows):
        near = REST if i == 0 and row["clip"] != "walk" else SAME
        if other["yaw"] == row["yaw"] and math.dist(other["rig"], row["rig"]) < near:
            return True
    return False


def hanging(row: dict) -> bool:
    return row["clip"] in ("hang", "ladder", "mantle") or max(
        row["foot_front"][1], row["foot_back"][1]) > 0.5


def gliding(rows: list[dict]) -> None:
    """His head level while he walks and runs. In the studio he goes down until both feet reach
    the ground, all at once on the two frames of a long step on which they are far apart, and
    twenty of those in a row are a man on a pogo stick. The picture is moved, not the pose: for
    those two frames his foot is just above the moss instead."""
    for clip in STEPS:
        step = [r for r in rows if r["clip"] == clip]
        many = len(step)
        heads = [r["head"][1] for r in step]
        for i, row in enumerate(step):
            share = [math.exp(-0.5 * (min(abs(i - k), many - abs(i - k)) / many / LEVEL_OUT) ** 2)
                     for k in range(many)]
            level = sum(s * h for s, h in zip(share, heads)) / sum(share)
            for point in ("at", "hand", "head", "waist"):
                row[point] = [row[point][0], round(row[point][1] + level - heads[i], 3)]


def figures(args: argparse.Namespace) -> None:
    poses = json.loads(Path(args.poses).read_text())
    table: dict = {"ppu": args.ppu}
    for who, folder in (("red", args.red), ("blue", args.blue)):
        meta = json.loads((Path(folder) / "meta.json").read_text())
        cut, rows, dropped = [], [], []
        for i, row in enumerate(poses[who]):
            hand, head = meta[str(i)]["hand"], meta[str(i)]["head"]
            rig = [round(v, 2) for key in RIG for v in row[key]]
            yaw = round(row.get("yaw", 0.0), 3)
            if twin(rows, {"clip": row["clip"], "yaw": yaw, "rig": rig}):
                dropped.append(f"{row['clip']} {i}")
                continue
            image = Image.open(Path(folder) / f"{i:03d}.png").convert("RGBA")
            image = one_body(image)
            if max(row["foot_front"][1], row["foot_back"][1]) > -0.05 and not hanging(row):
                # a hem that swung through the floor: there is none in the studio
                floor = round((CELL[1] - CELL[2] + 0.7) * args.ppu)
                image.paste((0, 0, 0, 0), (0, floor, image.width, image.height))
            image, dx, dy = trimmed(lit_from_behind(image))
            cut.append(image)
            rows.append({
                "clip": row["clip"],
                "at": [round(dx / args.ppu - CELL[0] / 2, 3),
                       round(dy / args.ppu - (CELL[1] - CELL[2]), 3)],
                "hand": hand, "head": head, "waist": [round(v, 2) for v in row["waist"]],
                "yaw": yaw, "rig": rig,
            })
        if who == "red":
            gliding(rows)
        at, tall = shelves([c.size for c in cut])
        sheet = Image.new("RGBA", (SHEET, tall))
        for image, spot, row in zip(cut, at, rows):
            sheet.paste(image, spot)
            row["cut"] = [*spot, *image.size]
        save(sheet, f"{who}.webp")
        print(f"  {len(rows)} poses; there already: {', '.join(dropped)}")
        table[who] = rows
    (OUT / "figures.json").write_text(json.dumps(table, separators=(",", ":")))


def backed(image: Image.Image, left: int, ppu: float) -> Image.Image:
    """The picture with something behind it wherever there is stone on every side: two faces of
    rock that do not quite meet are a crack with daylight in it. The rock beside the crack goes
    on behind it, and behind that is dark earth."""
    rows = [r for r in LEVEL.read_text().split("\n") if not r.startswith(";")]

    def stone(x: int, y: int) -> bool:
        return y >= len(rows) or 0 <= y and (x < 0 or rows[y][x:x + 1] == "#")

    under = Image.new("RGBA", image.size)
    for y in range(len(rows)):
        for x in range(left // TILE, (left + CHUNK) // TILE + 1):
            if all(stone(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)):
                spot = [round((x * TILE - left) * ppu), round(y * TILE * ppu)]
                under.paste(EARTH, (*spot, *(round(v + TILE * ppu) for v in spot)))
    mask = under.getchannel("A")
    for aside in (-CRACK, CRACK):
        beside = ImageChops.offset(image, aside, CRACK)
        beside.putalpha(ImageChops.multiply(beside.getchannel("A"), mask))
        under = Image.alpha_composite(under, beside)
    return Image.alpha_composite(under, image)


def ground(args: argparse.Namespace) -> None:
    table: dict = {"ppu": args.ppu, "level": level_print(), "chunks": []}
    for i, path in enumerate(sorted(Path(args.chunks).glob("[0-9][0-9].png"))):
        image = backed(Image.open(path).convert("RGBA"), i * CHUNK, args.ppu)
        image, dx, dy = trimmed(image)
        save(image, f"ground_{i}.webp", 88)
        table["chunks"].append([round(i * CHUNK + dx / args.ppu, 3), round(dy / args.ppu, 3)])
    (OUT / "ground.json").write_text(json.dumps(table, separators=(",", ":")))


def without_glass(image: Image.Image) -> Image.Image:
    """The gilded frame alone: whatever has no colour in it is the glass it came with."""
    grey = image.convert("RGB").convert("HSV").getchannel("S").point(lambda s: 0 if s < 60 else 255)
    out = Image.new("RGBA", image.size)
    out.paste(image, mask=grey)
    return out


def rest(args: argparse.Namespace) -> None:
    save(Image.open(args.panorama).convert("RGB"), "panorama.webp", 90)
    props = Path(args.props)
    for name in ("sword", "lantern0", "lantern1", "amber", "mirror", "ice0", "ice1"):
        image = Image.open(props / f"{name}.png").convert("RGBA")
        if name == "mirror":
            image = without_glass(image)
        elif name == "sword":
            image = forged(image)
        save(image, f"{name}.webp", 94)
    save(out_of_focus(Image.open(props / "front.png").convert("RGBA")), "front.webp", 90)


def out_of_focus(tree: Image.Image) -> Image.Image:
    """Branches an arm's length from the lens, hanging in from above: no needle of them is
    sharp, they are nearly black, and downwards they thin out to nothing."""
    tree = tree.crop((0, 0, tree.width, tree.height * 3 // 5))
    thin = Image.linear_gradient("L").rotate(180).resize(tree.size).point(
        lambda v: min(255, v * 3))
    tree.putalpha(ImageChops.multiply(tree.getchannel("A"), thin))
    wide = Image.new("RGBA", (tree.width + 48, tree.height), (22, 28, 24, 0))
    dark = Image.new("RGBA", tree.size, (22, 28, 24, 255))
    dark = Image.blend(tree, dark, 0.55)
    dark.putalpha(tree.getchannel("A"))
    wide.paste(dark, (24, 0))
    # Averaged with its alpha multiplied in, or the empty parts would bleed into the edge.
    return wide.convert("RGBa").filter(ImageFilter.GaussianBlur(5)).convert("RGBA").resize(
        (wide.width // 2, wide.height // 2), Image.LANCZOS)


def film(args: argparse.Namespace) -> None:
    """A film's pictures as the one kind of film the engine plays by itself. What grade.py
    does to a still, as far as a filter can; the edge and the grain are the game's lens."""
    look = ("eq=contrast=1.10:saturation=1.12,"
            "colorbalance=rs=-.02:bs=.03:rh=.02:bh=-.02,format=yuv420p")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "24", "-i",
                    str(Path(args.frames) / "%03d.png"), "-vf", f"scale=960:540,{look}",
                    "-c:v", "libtheora", "-q:v", "9", "-g", "24", str(OUT / f"{args.name}.ogv")],
                   check=True)
    print(f"{args.name}.ogv: {(OUT / f'{args.name}.ogv').stat().st_size // 1024} KB")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = parser.add_subparsers(required=True)
    p = sub.add_parser("figures")
    p.add_argument("--poses", required=True)
    p.add_argument("--red", required=True)
    p.add_argument("--blue", required=True)
    p.add_argument("--ppu", type=float, default=8)
    p.set_defaults(run=figures)
    p = sub.add_parser("ground")
    p.add_argument("--chunks", required=True)
    p.add_argument("--ppu", type=float, default=5)
    p.set_defaults(run=ground)
    p = sub.add_parser("rest")
    p.add_argument("--panorama", required=True)
    p.add_argument("--props", required=True)
    p.set_defaults(run=rest)
    p = sub.add_parser("film")
    p.add_argument("--frames", required=True)
    p.add_argument("--name", required=True)
    p.set_defaults(run=film)
    args = parser.parse_args()
    args.run(args)


if __name__ == "__main__":
    main()
