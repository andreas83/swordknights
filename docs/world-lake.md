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

In play the view never turns and the light never moves, so what the first way cannot do is not
missed. Where it does turn, it is a film of its own and the game stands still behind it.

## The layers

`LakePlace` lays them, from back to front: a panorama (sky, mountains, far shore, lake); mist;
the ground with the wood behind it, one picture for every 368 units; the game's own figures;
the near water, a shader that turns the screen upside down below the waterline; thin mist;
branches an arm's length away and out of focus, in the wood and never over a fight; and a lens, which is a darker edge and grain.

**The ground is photographed from the level file.** The camera stands square to it, so a stone
in the picture is where the tile is. `themes/lake/ground.json` keeps a fingerprint of the tiles
it was made from, and `tests/unit/test_world_lake.gd` fails when the level has been changed
since.

**The water costs no second drawing** of anything: the fighters, the ice and the trees are
mirrored because they are already on the screen.

## How the camera moves

`LakeLook` places it, on the simulation's clock, from where people stand. Nothing is marked in
the level.

| When | What it does | Zoom |
| --- | --- | --- |
| on his way | stands where every world's camera stands | 1.5 |
| a fight | comes near and low, on the middle of the two, so that both are in the picture on every screen | up to 2.0 |
| the last man down | nearer still, for a moment | 2.25 |
| far out on the ice | goes a long way back, level with the water, so that the picture is the same upside down | 1.0 |

The mountains go less than half of the way with the zoom: he becomes small and they do not. It
never turns or tips in play, because a jump is judged by eye and a warning has to be seen.

A camera has weight. `LakeLook.glide()` lets it start slowly and stop slowly, and here it has no
dead zone: it goes with him from his first step instead of catching up.

## How it sounds

Everything at the Lake is heard across water (`WorldScore.ROOMS`): the sharp edges taken off the
sounds, and a hall behind them, while the world stands and no longer. Slow chords under it, his
tread soft, and heard when a foot comes down (`PlayerAudio.footfall`) and not by the clock. It
was made by somebody who cannot hear it.

### Round him

On four stretches of the way the camera goes round him, 20 to 27 degrees and back
(`LakeLook.SWINGS`), and once round the last man down. The pictures are flat, so this is what a
flat thing does when somebody walks round it: the mountains go one way (`LakePlace`), and the
picture of the place gets a near end and a far one (`swing.gdshader`). Further round, and one
would see that there is no side to a man.

It follows from where he stands, so it goes as he goes. It is always from behind him, where the
whole of the way ahead stays in the picture, and it is square again before anybody reaches him.
Nothing in the simulation knows of it.

## The opening

A chapter begun from its first step starts with five and a half seconds of film
(`LakeReel`, `tools/lake/studio/flight.py`): mountains, until a drop falls and they were only
the lake's mirror; the camera rolls over, goes low over the water through banks of mist, and
finds him on the shore from behind. The mist closes, and opens on the game.

The game stands still behind it. Any press ends it, and it is not shown at a torch, after a
death or when the chapter is started over.

## The three other films

| Film | When | What |
| --- | --- | --- |
| `ice` | on the shore before the first ice, or on the rock before the long one (`BEFORE_THE_ICE`) | his steps from under the ice, until it cracks |
| `shoulder` | where he comes off the last ice (`AFTER_THE_ICE`) and the two are waiting | past his shoulder to them |
| `glass` | when he has reached the way out | the lake was a mirror's; it ripples, and he is no longer in it |

They cut in hard and end in the mist. Each is shown once in a run, only with his feet on the
ground, and never while anybody is within a fight's reach or was a moment ago
(`LakeDesign.film_due()`): whoever runs past everybody with them at his
heels does not see the ice from below. A press in the first moments is a thumb that was on its way already;
any later one ends the film.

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

## How he moves

He is a monk with a sword: a brown habit to the shins, a cowl, wide sleeves and a cord.

**The step is his own.** The game's walk swings both legs on one sine, forward and back by the
same way; on a drawn figure that is a rhythm, on a filmed one it is a man skating. `LakeGait`
puts the foot down, leaves it there while the body goes over it, and brings it forward through
the air with the knee bent. Where he is in a step comes from the ground he has covered and not
from a clock, so the foot does stay. The guards march by the same file. It moves nothing but the
points a picture is looked up by: his speed, his jump and every hit are the game's.

**He glides.** At the length his legs would take by themselves he made six steps a second,
running, and pattered. `LakeGait.STRIDE` is half as long again, his arms hardly swing, and
`pack.py` keeps his head level (`gliding()`): in the studio he dropped by a tenth of his height
on every long step. From one move to another the pictures come up over each other (`LakeBlend`)
instead of being cut, in half the time where a button has to be answered.

**A cut comes from the hips.** `film.py` turns the shoulders back as the sword hand goes back and
through as it comes forward, the hips a little less, and the head stays on the enemy. Where a
stroke has both hands together, both hold the sword. In a long stance he goes down until both
feet reach the ground.

**Fourteen pictures to a stroke**, two of them on the way back to his guard, thirty to a run,
and some between moves that follow each other. A stroke lasts fourteen frames.

Sparks are hot threads along their own way (`Costume.draw_grain()`), and dust is soft.

## What it costs

| | |
| --- | --- |
| In the app | 14.4 MB, 7.8 of it the four films, of the 20 that `journey.md` allows |
| Picture memory | 90 MB while the level is loaded, uncompressed: 64 of it the ground |
| A frame | the panorama, the ground, two sheets of mist, the lens, and the water with its one copy of the screen |
| Finding a picture | 0.09 ms a figure on a desktop, in GDScript |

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
studio tools/lake/studio/figure.py -- red $LAKE_WORK/src/red_wait.blend wait
studio tools/lake/studio/scene.py -- $LAKE_WORK/renders/flight.png 22 50 flight
python3 tools/lake/pack.py figures --poses $LAKE_WORK/src/poses.json \
  --red $LAKE_WORK/renders/red --blue $LAKE_WORK/renders/blue --ppu 8
python3 tools/lake/pack.py ground --chunks $LAKE_WORK/renders/ground --ppu 5
python3 tools/lake/pack.py rest --panorama $LAKE_WORK/renders/panorama.png \
  --props $LAKE_WORK/renders/props
python3 tools/lake/pack.py film --name opening --frames $LAKE_WORK/renders/flight
studio tools/lake/studio/figure.py -- blue $LAKE_WORK/src/blue_wait.blend wait
FROM=262 STOP=292 BAKE=$LAKE_WORK/src/red_walk.blend \
  studio tools/lake/studio/film.py -- red $LAKE_WORK/renders/bake
studio tools/lake/studio/ice.py -- $LAKE_WORK/renders/under 40 50
studio tools/lake/studio/scene.py -- $LAKE_WORK/renders/shoulder.png 22 50 flight shoulder
studio tools/lake/studio/scene.py -- $LAKE_WORK/renders/glass.png 22 50 flight glass
```

The flight is 132 pictures of about a minute each, and needs 15 GB of memory: run one at a
time. Started again it goes on with what is missing (delete an empty picture first), and
`FRAMES=0:132:4` films every fourth.

`FROM` and `STOP` are the rows of `poses.json` about his walk. Each film is packed as the
opening is, under its own name (`ice`, `shoulder`, `glass`).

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

**Made here**: the habit, cowl, cord, cloak, mail, belt, helmet and sword; the mountains, the lake, the
ice, the boathouse and the mist.

**Blender** (<https://www.blender.org>, GPL) is the tool and is not distributed with the game.
