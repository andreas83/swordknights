"""The palette's tones, for the tools that paint in Python.

The tile atlas and the app icon are drawn here, not in the engine, and each
used to open with its own copy of the ramp under "Mirrors
scripts/core/palette.gd". A copy is a second source: nothing failed when the
two disagreed, and the atlas had grown three tones the palette had never
heard of. This module is the one way a Python tool learns a colour.

    reference()        the ramp the game was drawn in, read out of palette.gd
    load(path)         a theme's ramp, from its JSON file (tone -> "rrggbb")

A theme's ramp names exactly the tones the reference names -- the rule
Palette.apply() holds at runtime, for the reason given there: half a theme is
a look nobody designed. So a file both languages read is refused by both for
the same fault.
"""
from __future__ import annotations

import json
import pathlib
import re

PALETTE = pathlib.Path(__file__).resolve().parent.parent / "scripts" / "core" / "palette.gd"

# A tone is declared exactly so, and nothing else in the file is.
_TONE = re.compile(r'^static var ([a-z][a-z0-9_]*) := Color\("([0-9a-fA-F]{6})"\)', re.M)

Tone = tuple[int, int, int, int]


def _rgba(hex6: str) -> Tone:
    return (int(hex6[0:2], 16), int(hex6[2:4], 16), int(hex6[4:6], 16), 255)


def reference() -> dict[str, Tone]:
    """The tones as palette.gd declares them."""
    tones = {name: _rgba(value) for name, value in _TONE.findall(PALETTE.read_text("utf-8"))}
    if not tones:
        raise SystemExit("no tones found in %s: has their declaration changed shape?" % PALETTE)
    return tones


def load(path: str | pathlib.Path | None) -> dict[str, Tone]:
    """A theme's ramp from its file, or the reference when there is no file."""
    want = reference()
    if path is None:
        return want
    raw = json.loads(pathlib.Path(path).read_text("utf-8"))
    if not isinstance(raw, dict):
        raise SystemExit("%s: a ramp file is one JSON object, tone name to \"rrggbb\"" % path)
    missing = sorted(set(want) - set(raw))
    unknown = sorted(set(raw) - set(want))
    if missing or unknown:
        raise SystemExit(
            "%s is not a whole ramp: missing %s; not tones of this palette: %s"
            % (path, ", ".join(missing) or "none", ", ".join(unknown) or "none")
        )
    tones = {}
    for name, value in raw.items():
        if not isinstance(value, str) or not re.fullmatch(r"#?[0-9a-fA-F]{6}", value):
            raise SystemExit("%s: '%s' is not a colour (\"rrggbb\")" % (path, name))
        tones[name] = _rgba(value.lstrip("#"))
    return tones
