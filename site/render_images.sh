#!/usr/bin/env bash
#
# Re-render every image on the site from the game itself, and the two web fonts
# from its bitmap typeface -- and with them docs/city-night.png, the README's
# picture of the second theme.
#
# The page can be lit as either of the game's places, so every picture on it
# exists once per theme, from the same spot: <name>-<theme>[-<width>].webp.
#
# Usage, from the repository root:
#   site/render_images.sh
#
# Needs godot 4.8, xvfb-run and Python with Pillow, fontTools and brotli. Run
# `godot --headless --path . --import` once first on a fresh clone.
#
# The screenshots are committed rather than rendered in the Pages workflow on
# purpose: each one is looked at before it goes on the page, and a frame that
# a gameplay change has quietly broken (a title card over the hero, a duellist
# already dead at the moment of capture) should be caught by a person, not
# published by a robot. So this is the reproducible recipe, and the output is
# reviewed in the diff like any other change.
#
# A frame is 180 world units tall, so at 1920x1080 a unit is six screen pixels,
# and the duel's stills, at 5120x2160, have twelve. Every picture is cut and
# halved on whole units, so the pixel art stays hard-edged at every size.

set -euo pipefail

cd "$(dirname "$0")/.."
GODOT="${GODOT_BIN:-godot}"
OUT=site/public/img
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
# Saves of its own, so what the person running this has chosen or unlocked is
# not on the page.
export SWORDKNIGHTS_USER_DATA="$work/user"

shoot() {
	local name="$1" scene="$2" at="$3"
	shift 3
	xvfb-run -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --fixed-fps 60 \
		--rendering-driver opengl3 --resolution 1920x1080 --script tools/screenshot.gd -- \
		--scene "$scene" --out "$work/$name" --shots "$at" "$@" >"$work/$name.log" 2>&1 ||
		{ cat "$work/$name.log"; exit 1; }
	test -s "$work/$name/00.png" || { echo "no frame for $name" >&2; exit 1; }
	mv "$work/$name/00.png" "$work/$name.png"
}

# One posed moment of a duel (tools/duel_stills.gd), wide enough that the hero
# still fills a very wide screen.
still() {
	local moment="$1" theme="$2"
	xvfb-run -a -s "-screen 0 5120x2160x24" "$GODOT" --path . --fixed-fps 60 \
		--rendering-driver opengl3 --resolution 5120x2160 --script tools/duel_stills.gd -- \
		--demo --moment "$moment" --theme "$theme" --out "$work/$moment-$theme.png" \
		>"$work/$moment-$theme.log" 2>&1 || { cat "$work/$moment-$theme.log"; exit 1; }
	test -s "$work/$moment-$theme.png" || { echo "no still of $moment" >&2; exit 1; }
}

for theme in city_night alcazar; do
	for moment in guard clash kill disarm; do
		still "$moment" "$theme"
	done
	# Level one's first terrace, after its title card has faded, before any
	# input; and the title screen as an exported build shows it.
	shoot "terrace-$theme" res://scenes/game.tscn 6.0 --bare --theme "$theme"
	shoot "menu-$theme" res://scenes/menu.tscn 2.5 --as-exported --theme "$theme"
done
# The README's two: the duel, and the rooftops level.
shoot city-duel res://scenes/duel_match.tscn 2.0 --demo --theme city_night
shoot city-roofs res://scenes/game.tscn 3.5 --theme city_night \
	--level res://levels/roofs_01.txt --hold move_right

# Worlds of the Adventure, by their place in its list (Campaign), from the middle of a run: the machine player of
# tests/world_runner.gd plays each, and these are the seconds worth stopping at.
world() {
	local name="$1" chapter="$2" at="$3"
	xvfb-run -a -s "-screen 0 2520x1080x24" "$GODOT" --path . --fixed-fps 60 \
		--rendering-driver opengl3 --resolution 2520x1080 --script tools/screenshot.gd -- \
		--journey long_way --chapter "$chapter" --drive res://tests/world_runner.gd \
		--out "$work/$name" --shots "$at" >"$work/$name.log" 2>&1 ||
		{ cat "$work/$name.log"; exit 1; }
	test -s "$work/$name/00.png" || { echo "no frame for $name" >&2; exit 1; }
	mv "$work/$name/00.png" "$work/world-$name.png"
}
world comic 1 36.0
world china 2 23.0
world moon 6 21.0

mkdir -p "$OUT"
python3 - "$work" "$OUT" <<'PY'
import sys
from pathlib import Path

from PIL import Image

work, out = Path(sys.argv[1]), Path(sys.argv[2])


def save(image: Image.Image, name: str) -> None:
    image.save(out / f"{name}.webp", lossless=True, method=6)


# Where tools/duel_stills.gd's fight stands in its frame, in world units.
UNIT = 12
FEET_X, FLOOR_Y = 346, 132

for theme in ("city_night", "alcazar"):
    # The hero: the whole width, from above the moon down to the lit lip of a
    # course of stone, whose face the page then goes on as (style.css, .ground).
    wide = Image.open(work / f"guard-{theme}.png").convert("RGB")
    wide = wide.crop((0, 12 * UNIT, wide.width, (FLOOR_Y + 33) * UNIT))
    save(wide, f"hero-{theme}-5120")
    save(wide.reduce(2), f"hero-{theme}-2560")

    for moment in ("clash", "kill", "disarm"):
        close = Image.open(work / f"{moment}-{theme}.png").convert("RGB")
        left, top = FEET_X - 36, FLOOR_Y - 44
        save(close.crop((left * UNIT, top * UNIT, (left + 72) * UNIT, (top + 54) * UNIT)),
             f"{moment}-{theme}")

    for name in ("terrace", "menu"):
        frame = Image.open(work / f"{name}-{theme}.png").convert("RGB")
        save(frame, f"{name}-{theme}-1920")
        save(frame.reduce(2), f"{name}-{theme}-960")

for name in ("comic", "china", "moon"):
    frame = Image.open(work / f"world-{name}.png").convert("RGB")
    small = frame.reduce(2)
    small.save(f"docs/worlds/in_game_{name}.png", optimize=True)
    if name == "comic":  # down to above its caption: the page puts one of its own there
        frame = frame.crop((0, 0, 2520, 150 * 6))
        small = frame.reduce(2)
    for size, image in ((2520, frame), (1260, small)):
        if name == "china":  # a wash, not flat colour: lossless would be six times as big
            image.save(out / f"world-{name}-{size}.webp", quality=86, method=6)
        else:
            save(image, f"world-{name}-{size}")

half = {
    name: Image.open(work / f"{name}.png").convert("RGB").reduce(2)
    for name in ("city-duel", "city-roofs")
}

# The README's picture of the second theme: both modes side by side, each at
# half the render, which is still a whole number of screen pixels a unit.
city = Image.new("RGB", (1920, 540))
for i, name in enumerate(("city-duel", "city-roofs")):
    city.paste(half[name], (i * 960, 0))
city.save("docs/city-night.png", optimize=True)

# Link previews in chat apps want a PNG at roughly 1.91:1. The two of the hero
# before anything has happened: a preview turns up in front of people who did
# not ask for blood.
card = Image.open(work / "guard-city_night.png").convert("RGB")
left, top = (FEET_X - 75) * UNIT, (FLOOR_Y - 62) * UNIT
card = card.crop((left, top, left + 1800, top + 942)).resize((1200, 628), Image.BOX)
card.quantize(colors=128, method=Image.Quantize.MEDIANCUT).save(out / "card.png", optimize=True)
PY

for cut in display text; do
	python3 site/webfont.py "$cut" "site/public/font/alcazar-$cut.woff2"
done

ls -l "$OUT"
