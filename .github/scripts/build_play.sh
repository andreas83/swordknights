#!/usr/bin/env bash
#
# Build the signed app bundle that is uploaded to Google Play.
#
# Usage, from the repository root:
#   .github/scripts/build_play.sh v1.2.3 [OUT_DIR]
#
# OUT_DIR defaults to build/play. Needs, in the environment:
#   ANDROID_HOME   an SDK with the platform and build-tools this engine names
#   JAVA_HOME      a JDK 17
#   GODOT_BIN      the engine, unless `godot` is on PATH; its export templates
#                  must be installed
#   GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD   the upload key
#
# The build happens in a scratch copy of the tree -- what git would commit,
# committed or not -- because it stamps the version into two files, installs a
# few hundred megabytes of Gradle template under android/, and writes the SDK's
# place into the editor's settings. None of that belongs in a working tree or
# in the settings of the person running it.
#
# Every upload needs a higher version than the last: the code Google compares is
# worked out from it (stamp_version.sh).

set -euo pipefail

TAG="${1:?usage: build_play.sh vMAJOR.MINOR.PATCH [OUT_DIR]}"
OUT="$(realpath -m "${2:-build/play}")"
GODOT="$(command -v "${GODOT_BIN:-godot}")" || { echo "error: no godot" >&2; exit 127; }
PRESET="Google Play"

: "${ANDROID_HOME:?the Android SDK}" "${JAVA_HOME:?a JDK 17}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?the upload keystore}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?its alias}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?its password}"
[[ -f export_presets.cfg ]] || { echo "error: run this from the repository root" >&2; exit 1; }

work="$(mktemp -d -t swordknights-play.XXXXXX)"
trap 'rm -rf "$work"' EXIT
tree="$work/tree"
mkdir -p "$tree" "$OUT"
# A deleted file is still listed until the deletion is staged; tar skips it.
# The agent tooling is untracked here and is not the game.
git ls-files -z --cached --others --exclude-standard \
	':!legacy' ':!.agents' ':!.claude' ':!skills-lock.json' |
	tar -c --null --ignore-failed-read -T - 2>/dev/null | tar -x -C "$tree"
sha="$(git rev-parse HEAD)"
[[ -z "$(git status --porcelain --untracked-files=no)" ]] ||
	echo "warning: uncommitted changes are in this build" >&2

# The engine's own config and data, seeded with nothing but the templates.
export XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data"
templates="$HOME/.local/share/godot/export_templates"
mkdir -p "$XDG_DATA_HOME/godot" "$XDG_CONFIG_HOME/godot"
ln -s "$templates" "$XDG_DATA_HOME/godot/export_templates"

cd "$tree"
GITHUB_SHA="$sha" GITHUB_OUTPUT="" .github/scripts/stamp_version.sh "$TAG"
"$GODOT" --headless --path . --import

minor="$("$GODOT" --version | grep -oE '^[0-9]+\.[0-9]+')"
settings="$XDG_CONFIG_HOME/godot/editor_settings-${minor}.tres"
[[ -f "$settings" ]] || { echo "error: the engine wrote no $settings" >&2; exit 1; }
sed -i '/^export\/android\/\(android\|java\)_sdk_path/d' "$settings"
printf 'export/android/android_sdk_path = "%s"\nexport/android/java_sdk_path = "%s"\n' \
	"$ANDROID_HOME" "$JAVA_HOME" >>"$settings"

aab="$OUT/swordknights-${TAG}.aab"
rm -f "$aab"
"$GODOT" --headless --path . --install-android-build-template \
	--export-release "$PRESET" "$aab"

# What the store would refuse, or a player would find, before either does.
[[ -s "$aab" ]] || { echo "error: no bundle was written" >&2; exit 1; }
"$JAVA_HOME/bin/jarsigner" -verify "$aab" | grep -q '^jar verified' ||
	{ echo "error: the bundle is not signed" >&2; exit 1; }
unzip -l "$aab" >"$work/contents"
for file in levels/*.txt themes/*/ramp.json; do
	grep -qF "assets/$file" "$work/contents" ||
		{ echo "error: $file is not in the bundle" >&2; exit 1; }
done
ls -l "$aab"
