# Art direction

One idea, held consistently. Everything below is in service of it.

## The idea: a low sun

It is late afternoon in a stone city and the sun is nearly on the horizon.
Every surface is either **lit gold** or **lost in crimson shadow**, and the
line between them is hard. There is no third value, no gradient, no haze
softening the edge.

That is the whole look. It is not a palette choice — it is a *lighting*
choice, and the palette follows from it.

### What this means in practice

- **One sun, fixed in the world.** It rakes in low from the left. It does not
  rotate with the camera and it does not follow the player. When the
  character turns around, the shadow edge down their body does not move.
- **Shadows are cast, not painted.** A balustrade throws a hard black diagonal
  across a gold floor. An arch cuts a shape of light onto the wall behind it.
  A ledge drops a band of shade on the stone below. If a shadow in a frame
  could not be traced back to the thing casting it, it is decoration and it is
  wrong.
- **Hard edges only.** No soft shadows, no bloom, no blur, no post-processing
  that muddies the boundary. The engine is on the GL compatibility renderer
  and the game must hold 60 fps on a phone; the restraint is both an art
  decision and a performance one.
- **Long shadows.** The sun is low, so shadows are long enough to become
  composition — often longer than the thing casting them.

## The second idea: architecture is the subject

The reference is not a platform game's blocks. It is a *city*: horseshoe
arches, balustrades, stepped terraces, onion domes, colonnades, planters,
fountains, carved wall reliefs, awnings, stairs that go somewhere.

A wall that is a rectangle with a joint line painted on it is a placeholder.
A wall should have an arch cut into it, a cornice along its top, a niche with
something in it. The player should run *under* arches, *behind* railings,
*past* columns.

## Depth: three planes, always

| Plane | What lives there | How it reads |
| --- | --- | --- |
| Background | the parallax city, domes, the sun | desaturated, hazed toward the horizon colour, never crisp |
| Mid-ground | everything the player touches | full contrast, hardest edges, where the eye goes |
| Foreground | railings, column bases, arch soffits, hanging cloth | darker than the mid-ground, often near-silhouette, occludes the player |

Foreground occlusion is the cheapest depth there is and we currently have
none. The player passing *behind* a balustrade is worth more than any number
of particles.

## Colour discipline

The duotone is the rule; accents are the exception and they are rationed:

- **Teal** — water, and player two. Nothing else.
- **Green** — living things only: palms, planters, moss in a cistern.
- **Steel** — blades and spikes. Cold against everything else, which is why a
  sword reads instantly.
- **Paper white** — reserved for the brightest specular and for text. If
  white appears anywhere else it steals the eye.
- **Blood red** — blood, and nothing else. See below.

### The fifth accent: blood

Blood was the cloth crimson, which is the architecture's crimson: it read on
a gold floor and went out against every wall, arcade and shaded floor it was
spilled on. The owner approved a dedicated blood colour as a deliberate
exception to the two-tone rule, and it is rationed like the other four:
**the blood ramp is drawn by `scripts/duel/gore.gd` and
`scripts/world/bloodshed.gd` and by nothing else.** A banner, a sky or a HUD
mark that borrowed it would make a death harder to read everywhere it hung.
`tests/unit/test_blood_ramp.gd` scans the project for the names and the hex
values and fails on any other file.

| Tone | Hex | OKLab L | Chroma | Hue | Used for |
| --- | --- | --- | --- | --- | --- |
| `Palette.blood` | `c80810` | 0.526 | 0.212 | 28.1° | a drop in the air, a fresh splat, a wet pool, the blob where a drop hits a wall |
| `Palette.blood_dried` | `3a0406` | 0.226 | 0.083 | 25.0° | a dried pool, a pool's heart, a smear's lower row, a wall run |
| `Palette.blood_wet` | `ff6a55` | 0.707 | 0.186 | 30.4° | the glint: the sunward pixel of a drop, the sunward end of a wet pool. Never a fill |

**What sets it apart is chroma.** The world spends the whole red ramp, from
`INK` to `SHADOW_WARM`, so any red sits near some stone tone in lightness.
What no stone tone has is `BLOOD`'s saturation (0.212, against 0.188 for the
most saturated stone) at the hue of red rather than crimson's pink (13 to 19°
of hue from `SHADOW`, `SHADOW_DEEP` and `SHADOW_PIT`; the cloth crimson it
replaces was 1.5 to 4°). That is why it reads as blood and not as more wall.

**Two tones in every mark.** `BLOOD` alone is weakest on the mid crimson
`SHADOW` (OKLab distance 6.0), and `BLOOD_DRIED` alone on the darkest stone
(`INK` 4.2, `SHADOW_PIT` 5.6). Each is far from what the other is near, so no
mark is one tone: a drop has its glint, a smear is fresh over dried, a wall
hit is a fresh blob over a dried run, a wet pool has a dried heart and a
glint. Measured in OKLab distance × 100 (about 2 is just noticeable, 10
plainly different, 20 a glance) and WCAG luminance contrast ratio:

| Surface | Hex | `BLOOD` ΔE | `BLOOD` CR | `BLOOD_DRIED` ΔE | `BLOOD_DRIED` CR | `BLOOD_WET` ΔE | better of the two |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `INK` | `2b0a14` | 35.9 | 3.03 | 4.2 | 1.04 | 52.0 | 35.9 |
| `SHADOW_PIT` | `4a0d1e` | 28.1 | 2.56 | 5.6 | 1.14 | 44.4 | 28.1 |
| `SHADOW_DEEP` | `7a1230` | 17.1 | 1.79 | 16.6 | 1.63 | 33.4 | 17.1 |
| `SHADOW` | `b32142` | 6.0 | 1.09 | 29.4 | 2.68 | 21.0 | 29.4 |
| `SHADOW_WARM` | `d8452c` | 7.6 | 1.37 | 38.6 | 4.01 | 11.0 | 38.6 |
| `MID` | `e8702a` | 16.9 | 1.94 | 46.2 | 5.65 | 6.1 | 46.2 |
| `LIGHT_WARM` | `f2a829` | 30.1 | 2.98 | 57.1 | 8.67 | 15.3 | 57.1 |
| `LIGHT` | `f7ce2e` | 39.5 | 3.95 | 65.6 | 11.52 | 24.1 | 65.6 |
| `LIGHT_SOFT` | `ffe873` | 45.3 | 4.87 | 71.5 | 14.20 | 28.8 | 71.5 |

Over the stone and every stone tone under every hour's multiply (the duel's
dusk, golden, sunset, night) the worst case for the better of the two tones
is 17.0, against `SHADOW` under the dusk. The old pair, cloth crimson over
`SHADOW_PIT`, was 9.0 at its worst. The test holds these floors: the better
tone at least 15 from every surface, `BLOOD`'s chroma 0.02 above the stone's
most, 12° of hue from the crimson stone, and the glint 15 from `SHADOW` and
`SHADOW_DEEP`, which is where `BLOOD` is weakest.

**Lit like the stone it lies on.** The stone is drawn by an unshaded shader,
which no canvas multiply reaches. In the duel the dusk never touches it, so
the duel's field joins `MatchDusk.LIT` and a kill in the last room is as red
as one at noon. In the adventure the chapter's hour is laid on the stone by
hand, through the shader's tint (`WorldGrade`), so blood on the canvas takes
the same multiply as the stone under it and needs nothing of its own: graded
alike, the better of its two tones still stands off every stone at every hour,
scaled by the light the hour leaves (`tests/unit/test_blood_ramp.gd`).

**Not cartoonish.** The rest of the art direction still holds: opaque, hard
edged, one to three pixels, on the grid. The glint is a single pixel and is
never a fill. A pool dries from the rim inward as a hard edge moving, not a
fade, and ends a near-black red, which is what old blood is.

Everything is drawn from `scripts/core/palette.gd`. There are no image assets
in this project and there will not be: the tile atlas is generated from the
palette, the skyline from a seed, the character from polygons. Re-lighting the
world for night or interior must stay a palette edit plus a re-run.

## Composition

- **Negative space is not empty space.** A wide lit floor with one figure and
  one long shadow is the reference's strongest frame. Resist filling it.
- **Lead the eye with light.** The lit path should be the path. Where the
  player is meant to go, put the gold. The converse is the rule that bites:
  **a band of gold across the top of something is a promise that it holds
  you up.** Terrain caps, platforms, lifts and plates make it; decoration
  never does. A balustrade with a lit rail hanging over a terrace is a ledge
  to anyone holding a phone, and a frieze of slots between two gold rails is
  a ladder lying on its side -- both were jumped at by a player. So a
  railing is dark and stands on the floor behind the prince, shorter than
  he is; a frieze is blind arches in the wall's own shade; a capital, a rim
  or a kerb is lit on its west edge and never across its top. And the same
  holds for shape: nothing at the prince's feet may read as a hole a tile
  high unless it is one he can crawl through. `docs/world.md`, *Lit caps are
  a promise*, has the table and the test.
- **Silhouette first.** At 22 px the character is a shape before it is
  anything else; the same goes for every hazard and every ledge. If a frame
  does not read in two tones, no amount of detail will save it.

## Restraint

The failure mode for a game that looks like this is *clutter*: too many
particles, too much decoration, a shader on everything. The reference images
are striking because they are almost bare. Three well-placed arches and one
long shadow beat a screen full of ornament.

When in doubt, remove something.

## The icon

The icon is this page in one frame: a horseshoe arch, the low sun on the
horizon inside it, and the prince against the sun with his sword up, throwing
a long shadow down the floor towards you. Backlit, he is a silhouette, and a
silhouette against gold is the strongest two-tone read the palette has — the
only thing that survives at 48 px on a home screen. The blade is the one cold
colour in it.

It is generated like everything else, by `tools/generate_icon.py`, which
rasterises the same shapes **at each output's own pixel grid** (48 for the
favicon, 108 for Android's adaptive layers) with hard edges, rather than
shrinking one large image and smearing it. Sky and sun are the adaptive
icon's back layer; arch, floor and figure are the front, so a launcher's
parallax slides the sun behind the arch. `tests/unit/test_app_icon.gd` reads
the files back and fails if a preset names a missing file, a layer has lost its
alpha, or a colour has crept in from outside `Palette`.

```bash
python3 tools/generate_icon.py
godot --headless --path . --import
```

## The seven worlds of the second journey

Proposals, one picture each, for the owner to say yes, no or change. Nothing here is built.
What happens in each world is in [`journey.md`](journey.md). The pictures are computed by
`tools/world_studies/render_all.sh` (the Lake by `tools/lake/studio/`) and are stills, not the
game: they settle line, light, colour, figures and display. A world may break the Alcázar's
rules above, not its own.

Held for all seven: the prince is the one in red, blood is the reddest thing in the frame,
and both blades can be found at once. In grey and at phone size no two can be mistaken for
each other.

### The Comic, 2006

![The Comic](worlds/1_comic.png)

- **Line:** ink of one thickness round everything, thicker than a finger is wide.
- **Light:** one flat colour and one flat shade, no third. Skies are printed dots.
- **Ground:** the lower border of a panel. The white between two panels is the pit; a panel
  that has tipped over is the bridge; the word for the kill is a block to stand on.
- **Display:** a combo counter in a star, captions, balloons.
- **Never:** a soft edge, a small sound, a word without a side to stand on.

### China, 2014

![China](worlds/2_china.png)

- **Line:** a brush, dark where it was pressed and dry where it ran out.
- **Light:** none. Near is dark, far is pale, and mist does the rest. Two thirds of the paper
  stay empty.
- **Colour:** grey, and blood. The prince is not red here, the one exception to the rule
  above; his robe is the darkest thing on the bridge.
- **Display:** nothing at all.
- **Never:** a second colour, a close-up, a line drawn with a ruler.
- **To solve:** fighters this small are hard to play on a phone. The camera has to come
  closer for a fight and go back after it.

### Egypt, 1992

![Egypt](worlds/3_egypt.png)

- **Grid:** 320 by 180 and sixteen colours, enlarged with hard corners.
- **Light:** none, and nothing throws a shadow.
- **People:** in profile. The painted ones tell the last kill; the guard is flat for as long
  as he is still in the wall.
- **Display:** score, record, room and lives in a black bar; a boxed GET READY.
- **Never:** a half pixel, a seventeenth colour, a smooth scroll.

### The Lake, 2026

![The Lake](worlds/4_lake.png)

- **Made of:** solids and materials with the light worked out, through a lens, on film.
- **Light:** a low sun behind mist, cold from the sky and warm from the side.
- **People:** volume in wool, leather and steel, under a hood or a helmet; no face.
- **Display:** none.
- **Never:** a hard black shadow, a clean surface, a colour out of a tube.
- **To solve:** the coat falls a little too smoothly, and at arm's length that is what gives
  the figures away before the wood or the water does. How the level is made of the same
  things is in [`world-lake.md`](world-lake.md).

### City Night, 2000

![City Night](worlds/5_city_night.png)

- **Made of:** few triangles, 32-pixel textures that slide, corners that snap, five bits a
  colour with a dither over it.
- **Light:** at the corners only; fog eats whatever is far. The wet floor is the scene once
  more, upside down.
- **Display:** a bevelled panel with a face and a bar of blocks, the train's clock, a tip.
- **Never:** a smooth curve, a real reflection, a hand with fingers.
- **To solve:** the camera at a slant is the look of the year, and distances for a fight are
  read from the side. It may only swing where nobody fights.

### Underwater, 2010 (dropped on 2026-12-24)

![Underwater](worlds/6_underwater.png)

- **Light:** everything that lives glows, and everything that glows blooms. Shafts from
  above, dust in all of them.
- **Depth:** the city in layers, each nearer one darker.
- **Blood:** a cloud that stays, and the edge of the screen in place of hearts.
- **Display:** thin capitals, OBJECTIVE UPDATED.
- **Never:** an empty patch of water, a hard shadow, daylight.

### The Moon, 3000

![The Moon](worlds/7_moon.png)

- **Colour:** white and black. No grey: dust is white with black grains.
- **Light:** a thing is lit or it is not there. A fighter keeps a line round him all the
  same, or half of him would be nowhere.
- **Ground:** things build themselves as you come near, out of cubes that are still arriving.
- **Blood:** round drops that do not fall, and not red.
- **Display:** none. A voice says how many hearts are left, and little else.
- **Never:** a grey, a menu, a curve that is not a ball.
