# How the Lake is made

The Lake (`scripts/worlds/lake/`, `levels/world_lake.txt`) is the one world whose pictures are
not drawn by the game. The forest, the mountain, the water and the two figures were built as
solid things in Blender, lit by one low sun, and filmed with a path tracer. The level shows
what was filmed. This page says why it is done that way, how a picture finds its pose, how to
make the pictures again, and where every borrowed part comes from.

## Why it is filmed beforehand

The game is seen from the side, 180 units tall, and a phone draws it with the Compatibility
renderer. Two ways lead from a film still to that:

| | Filmed beforehand | Computed on the phone |
| --- | --- | --- |
| Light | whatever a path tracer can do: a sun through needles, mist with depth, cloth in its own shade | one shadowed sun and baked rest; no bounced light, no soft shade in a fold |
| Trees | photographs of trees with every needle | cards, and few |
| Cloth | simulated once, for every pose | bones, or a simulation the phone has no time for |
| Cost of a frame | four or five textured layers and one copy of the screen | a scene of its own, beside the game |
| What it cannot do | show a pose nobody filmed, or light that changes | look like a film |

The view never turns and the light never moves, so what the first way cannot do is not missed.

## The layers

`LakePlace` lays them, from back to front: a panorama (sky, mountains, far shore, lake); mist;
the ground with the wood behind it, one picture for every 368 units; the game's own figures;
the near water, a shader that turns the screen upside down below the waterline; thin mist;
and a lens, which is a darker edge and grain.

**The ground is photographed from the level file.** The camera stands square to it, so a stone
in the picture is where the tile is. `themes/lake/ground.json` keeps a fingerprint of the tiles
it was made from, and `tests/unit/test_world_lake.gd` fails when the level has been changed
since.

**The water costs no second drawing** of anything: the fighters, the ice and the trees are
mirrored because they are already on the screen.

## How a picture finds its pose

`PlayerArt` and `PatrolArt` go on posing a rig of a dozen points, exactly as everywhere else.

1. `tools/lake/pose_dump.gd` walks both through every state and all thirteen strokes and writes
   down the rig.
2. `tools/lake/studio/film.py` puts a body into each of those poses, lets the cloth fall, and
   takes the picture from the side.
3. In the game `LakeFilm.nearest()` shows the picture whose rig is nearest to the one just
   posed. There is no list of which state plays which clip. A blend between two poses gets
   something between them, and a new state gets the nearest thing that was ever filmed.

A flip turns the picture. A pirouette was filmed, because a man seen from behind is no picture
turned. The sword is not in the picture: it is laid into the hand, at the pose's own angle and
length, and the glove is drawn once more over the grip. So every sword of the armoury works and
a cut is where the game says it is. A hand that passes his side is filmed outside the coat.

`pack.py` leaves out a pose that is on the sheet already. A roll ends in the very pose he stands
in, with the coat still in the air, and the level could not tell which of the two it means. It
also gives the figures the sun along their upper edges: in the studio's own light that edge is a
third of a pixel wide.

## What it costs

| | |
| --- | --- |
| In the app | 6 MB, of the 20 that `journey.md` allows |
| Picture memory | 90 MB while the level is loaded, uncompressed: 64 of it the ground |
| A frame | the panorama, the ground, two sheets of mist, the lens, and the water with its one copy of the screen |
| Finding a picture | 0.08 ms a figure on a desktop, in GDScript |

None of this has been measured on a phone. If it is too much there, the ground can be loaded a
picture at a time, and the lens is the first layer to go.

## The ice

The mechanism is chapter III's crumbling stone and nothing about it is changed: the fuse, the
chain and the proof are `CrumblingStone`'s. `LakeIce` shows it as a sheet that cracks on the
frame a foot lights it, tips and goes in. It is laid in runs of three, as China's bridges are,
because a run falls as one for the proof.

## Making the pictures again

What the studio is built from runs to gigabytes and is not in the repository. Put it under one
directory, as `tools/lake/studio/where.py` describes, and set `LAKE_WORK` to it.

```bash
godot --headless --path . --script tools/lake/pose_dump.gd -- --out $LAKE_WORK/src/poses.json
alias studio='blender -b -Y --factory-startup --python'
studio tools/lake/studio/film.py  -- red  $LAKE_WORK/renders/red
studio tools/lake/studio/film.py  -- blue $LAKE_WORK/renders/blue
studio tools/lake/studio/strip.py -- $LAKE_WORK/renders/ground 36
studio tools/lake/studio/scene.py -- $LAKE_WORK/renders/panorama.png 80 100 pan
studio tools/lake/studio/props.py --
python3 tools/lake/pack.py figures --poses $LAKE_WORK/src/poses.json \
  --red $LAKE_WORK/renders/red --blue $LAKE_WORK/renders/blue --ppu 8
python3 tools/lake/pack.py ground --chunks $LAKE_WORK/renders/ground --ppu 5
python3 tools/lake/pack.py rest --panorama $LAKE_WORK/renders/panorama.png \
  --props $LAKE_WORK/renders/props
```

`pack.py` needs Pillow. The studio was run with Blender 5.2.6 on a processor alone.

The key picture, `docs/worlds/4_lake.png`, is `scene.py` without `pan`, after `figure.py` has
made both figures, and then `grade.py`, which is what a film does last: glow, cold shadows, a
darker edge and grain. The panorama goes through it too, with `flat`.

## Where everything comes from

All of it is CC0 1.0, which allows it to be changed and given away inside a GPL game without
naming anybody. It is named here anyway. Nothing was taken from a film, a game or a painting,
and no face is anybody's: both are MakeHuman's body shaped by numbers, under a hood and a helmet.

**Poly Haven** (<https://polyhaven.com>, CC0, <https://polyhaven.com/license>):

- Models: `fir_tree_01`, `fir_sapling`, `fir_sapling_medium`, `fern_02`, `grass_medium_01`,
  `dead_tree_trunk`, `dry_branches_medium_01`, `tree_stump_01`, `mountainside`, `boulder_01`,
  `rock_07`, `rock_09`, `rock_moss_set_01`, `rock_moss_set_02`, `ornate_mirror_01`,
  `wooden_lantern_01`.
- Textures: `ganges_river_pebbles`, `brown_mud_rocks_01`, `brown_mud_leaves_01`,
  `forest_leaves_03`, `aerial_rocks_02`, `rock_face_03`, `snow_field_aerial`,
  `wood_planks_grey`, `caban`, `poly_wool_herringbone`, `brown_leather`.
- Sky: `winter_lake_01`.

**MakeHuman** (<https://www.makehumancommunity.org>), the body, its shapes, skeleton and
weights, from the data directory of MPFB (<https://github.com/makehumancommunity/mpfb2>), which
its `LICENSE.ASSETS.md` places under CC0. MPFB's code is GPL-3.0; none of it is used or run. From
the community's CC0 packs, each with CC0 in the file's own header:

- `toigo_wool_pants`, `culturalibre_male_boots`, `toigo_gloves_medium`, and the skin
  `middleage_caucasian_male`.
- *Some files in those packs say AGPL in their header, whatever the pack is called.* None of
  them is used. Read the header before taking another.

**Made here**: the coat, hood, cloak, mail, belt, helmet and sword; the mountains, the lake, the
ice, the boathouse and the mist.

**Blender** (<https://www.blender.org>, GPL) is the tool and is not distributed with the game.
