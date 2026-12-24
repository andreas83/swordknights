#!/usr/bin/env bash
# The eight drafts of docs/world-drafts.md into docs/worlds/drafts/. Needs python3 with numpy
# and Pillow, and gcc. Ten minutes on a quiet machine, most of them for the clay.
#   PYTHON=/path/to/python3 tools/world_studies/render_drafts.sh [glass clay ...]
set -euo pipefail
cd "$(dirname "$0")"
out=../../docs/worlds/drafts
mkdir -p "$out"
names=(1_window 2_paper_theatre 3_great_swell 4_machine 5_tapestry 6_cold_watch 7_clay 8_four_counts)
studies=(glass paper woodblock blueprint tapestry thermal clay bauhaus)
all=()
for i in "${!names[@]}"; do
	file="$out/${names[$i]}.png"
	all+=("$file")
	if [[ $# -eq 0 || " $* " == *" ${studies[$i]} "* ]]; then
		"${PYTHON:-python3}" "draft_${studies[$i]}.py" "$file"
	fi
done
"${PYTHON:-python3}" draft_sheet.py "$out/all_eight.png" "${all[@]}"
