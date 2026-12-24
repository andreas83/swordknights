#!/usr/bin/env bash
#
# Put the duel relay where its service runs it from, or a newer one in its place.
#
# Usage, as root, from the repository root:
#   GODOT_BIN=/path/to/godot tools/server/install.sh [COMMIT]
#
# Lays COMMIT (HEAD by default) under /opt/swordknights-relay and starts the service.
# The web server and the certificate are set up once, by hand: docs/server.md. An update
# ends the duels that are running.

set -euo pipefail

GODOT="$(command -v "${GODOT_BIN:-godot}")" || { echo "error: no godot" >&2; exit 127; }
COMMIT="$(git rev-parse --verify "${1:-HEAD}^{commit}")"
HOME_DIR=/opt/swordknights-relay
new="$HOME_DIR/game.new"

install -d -m 755 "$HOME_DIR"
rm -rf "$new"
install -d -m 755 "$new"
git archive "$COMMIT" project.godot scripts scenes themes assets levels addons |
	tar -x -C "$new"
install -m 755 "$GODOT" "$HOME_DIR/godot.new"
HOME="$(mktemp -d)" "$HOME_DIR/godot.new" --headless --path "$new" --import >/dev/null 2>&1 || true
test -s "$new/.godot/global_script_class_cache.cfg" || { echo "error: import failed" >&2; exit 1; }
printf '%s\n' "$COMMIT" >"$new/COMMIT"
chmod -R a+rX,go-w "$new"

rm -rf "$HOME_DIR/game.old"
[[ -d "$HOME_DIR/game" ]] && mv "$HOME_DIR/game" "$HOME_DIR/game.old"
mv "$new" "$HOME_DIR/game"
mv "$HOME_DIR/godot.new" "$HOME_DIR/godot"
install -m 644 tools/server/swordknights-relay.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable swordknights-relay
systemctl restart swordknights-relay
sleep 3
systemctl --no-pager --lines 5 status swordknights-relay
