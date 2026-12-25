#!/usr/bin/env bash
# The pictures the navigation hangs (scripts/ui/menu_pictures.gd), taken again.
#
#   tools/menu_pictures.sh                 all of them
#   tools/menu_pictures.sh moon strip_tug  only these
#
# Every one is a frame of the game itself: the chapter, the world, the strip or the ruin
# is played by the test suite's runner, or by the computer, and one moment is kept. Run
# this when a place has come to look different, then look at every picture before
# committing it. The moments below were picked by eye: nobody dying, nothing written
# across it, and the prince where a narrow slice still finds him (MenuPictures.FOCUS,
# to be moved with the moment).
#
# --bare hides the HUD and --bloodless the blood, because a page is read by a player of
# any age. Places drawn in the player's theme are taken once for each theme. The two
# worlds not built yet have the crop of their concept picture that has no HUD in it.
#
# Needs a display (xvfb-run -a), godot (GODOT_BIN), and Python with Pillow.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
godot="${GODOT_BIN:-godot}"
python="${PYTHON:-python3}"
out="$root/assets/menu"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export SWORDKNIGHTS_USER_DATA="$work/user"
mkdir -p "$out" "$SWORDKNIGHTS_USER_DATA"
themes="city_night alcazar"
only=" $* "

wanted() { [[ "$only" == "  " || "$only" == *" $1 "* ]]; }

# keep NAME PICTURE [LEFT TOP RIGHT BOTTOM]: as the game loads it, 1280x720.
keep() {
	"$python" - "$out/$1.webp" "${@:2}" <<'PY'
import sys
from PIL import Image

picture = Image.open(sys.argv[2]).convert("RGB")
if len(sys.argv) > 3:
    picture = picture.crop([int(edge) for edge in sys.argv[3:7]])
picture.resize((1280, 720), Image.LANCZOS).save(sys.argv[1], quality=84, method=6)
PY
	echo "kept $1"
}

# take NAME SECONDS ARGUMENTS...; `part`, where set, is the part of the frame to keep
part=""
take() {
	"$godot" --path "$root" --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 60 \
		--resolution 1280x720 --script tools/screenshot.gd -- --bare --bloodless \
		--out "$work/$1" --shots "$2" "${@:3}" > "$work/$1.log" 2>&1 \
		|| { cat "$work/$1.log"; exit 1; }
	# shellcheck disable=SC2086 # four numbers or none
	keep "$1" "$work/$1/00.png" $part
}

chapter() { # NAME NUMBER SECONDS
	wanted "$1" || return 0
	for theme in $themes; do
		take "$1_$theme" "$3" --theme "$theme" --journey last_light --chapter "$2" \
			--drive res://tests/world_runner.gd
	done
}

world() { # NAME NUMBER SECONDS
	wanted "$1" || return 0
	take "$1" "$3" --journey long_way --chapter "$2" --drive res://tests/world_runner.gd
}

part_of() { # WORLD PART SECONDS, the part counted from 1
	wanted "$1_$2" || return 0
	take "$1_$2" "$3" --journey "$1" --chapter "$(($2 - 1))" --drive res://tests/world_runner.gd
}

strip() { # NAME SECONDS
	wanted "strip_$1" || return 0
	for theme in $themes; do
		take "strip_$1_$theme" "$2" --theme "$theme" --scene res://scenes/duel_match.tscn \
			--demo "--strip=$1"
	done
}

concept() { # NAME PICTURE LEFT TOP RIGHT BOTTOM
	wanted "$1" || return 0
	keep "$1" "$root/docs/worlds/$2" "${@:3}"
}

chapter sun_terrace 0 0.6
chapter long_arcade 1 1.0
chapter aqueduct 2 1.5
chapter mirror_tower 3 1.0
chapter sun_well 4 1.5
chapter eclipse 5 4.0

# Above the caption that is lettered on its ground.
part="110 0 1177 600" world comic 1 12.0
part_of comic 2 2.0
part_of comic 3 2.0
part_of comic 4 4.0
part_of comic 5 24.5
part_of comic 6 27.5
world china 2 5.0
part_of china 2 6.0
part_of china 3 12.0
part_of china 4 30.0
part_of china 5 14.8
part_of china 6 36.2
world lake 4 28.7
world moon 6 22.0
part_of moon 2 8.4
part_of moon 3 3.6
part_of moon 4 37.6
part_of moon 5 28.6
part_of moon 6 79.9
# Clear of the HUD they were drawn with, and of what lies beside the fight.
concept egypt 3_egypt.png 400 412 947 720
concept city_night_2000 5_city_night.png 0 125 690 513

strip tug 1.8
strip well 1.7
strip floodgates 1.9
strip aqueduct 1.9
strip roofs 1.8

if wanted endless; then
	for theme in $themes; do
		take "endless_$theme" 1.0 --theme "$theme" --scene res://scenes/generated_game.tscn \
			--hold move_right
	done
fi
