#!/usr/bin/env bash
# The pictures of the Google Play listing, taken again: store/google-play/screenshots, and
# the feature graphic with the worlds side by side (tools/store_graphic.py).
#
#   tools/store_pictures.sh              all of them
#   tools/store_pictures.sh graphic 03   only these
#
# Every one is a frame of the game, played by the test suite's runner or by the computer.
# --bare hides the HUD and --bloodless the blood: a store page is seen by anybody. The
# moments were picked by eye; look at every picture before it goes to the store.
#
# Needs a display of 3840x2160 (xvfb-run -a -s "-screen 0 3840x2160x24"), godot (GODOT_BIN)
# and Python with Pillow (PYTHON).
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
godot="${GODOT_BIN:-godot}"
python="${PYTHON:-python3}"
out="$root/store/google-play"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export SWORDKNIGHTS_USER_DATA="$work/user"
mkdir -p "$out/screenshots" "$SWORDKNIGHTS_USER_DATA"
only=" $* "
runner="--drive res://tests/world_runner.gd"

wanted() { [[ "$only" == "  " || "$only" == *" $1 "* ]]; }

take() { # NAME SIZE SECONDS ARGUMENTS...
	"$godot" --path "$root" --audio-driver Dummy --rendering-driver opengl3 --fixed-fps 60 \
		--resolution "$2" --script tools/screenshot.gd -- --bare --bloodless \
		--out "$work/$1" --shots "$3" "${@:4}" > "$work/$1.log" 2>&1 \
		|| { cat "$work/$1.log"; exit 1; }
}

shot() { # NUMBER SECONDS ARGUMENTS...
	wanted "$1" || return 0
	take "$1" 1920x1080 "${@:2}"
	"$python" -c 'import sys; from PIL import Image
Image.open(sys.argv[1]).convert("RGB").save(sys.argv[2], optimize=True)' \
		"$work/$1/00.png" "$out/screenshots/$1.png"
	echo "took $1"
}

# shellcheck disable=SC2086 # the runner is two words
{
	shot 01 28.7 --journey long_way --chapter 4 $runner
	shot 02 12.0 --journey comic --chapter 0 $runner
	shot 03 6.0 --journey china --chapter 1 $runner
	shot 04 1.8 --theme city_night --scene res://scenes/duel_match.tscn --demo --strip=tug
	shot 05 22.0 --journey long_way --chapter 6 $runner
	shot 06 1.0 --theme alcazar --journey last_light --chapter 1 $runner
	shot 07 24.5 --journey comic --chapter 4 $runner
	shot 08 30.0 --journey china --chapter 3 $runner

	if wanted graphic; then
		take light 3840x2160 1.0 --theme alcazar --journey last_light --chapter 1 $runner
		take comic 3840x2160 12.0 --journey comic --chapter 0 $runner
		take lake 3840x2160 28.7 --journey long_way --chapter 4 $runner
		take china 3840x2160 6.0 --journey china --chapter 1 $runner
		take moon 3840x2160 22.0 --journey long_way --chapter 6 $runner
		"$python" "$root/tools/store_graphic.py" "$work" "$out/feature-graphic.png"
		echo "took graphic"
	fi
}
