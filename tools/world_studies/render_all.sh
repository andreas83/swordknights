#!/usr/bin/env bash
# All seven studies into docs/worlds/. Needs python3 with numpy and Pillow, and gcc; the Moon
# and the Lake take a few minutes each.
#   PYTHON=/path/to/python3 tools/world_studies/render_all.sh
set -euo pipefail
cd "$(dirname "$0")"
out=../../docs/worlds
mkdir -p "$out"
"${PYTHON:-python3}" comic.py "$out/1_comic.png"
"${PYTHON:-python3}" china.py "$out/2_china.png"
"${PYTHON:-python3}" egypt.py "$out/3_egypt.png"
"${PYTHON:-python3}" lake.py "$out/4_lake.png" 6
"${PYTHON:-python3}" city.py "$out/5_city_night.png"
"${PYTHON:-python3}" sea.py "$out/6_underwater.png"
"${PYTHON:-python3}" moon.py "$out/7_moon.png"
