# Feel

Everything around the character. The character itself is `docs/character.md`;
this is the camera that frames it, the frames that freeze when something
connects, the transitions between scenes, and the half-second between dying
and trying again.

![Three beats, every frame](feel-frames.png)

The strip above is rendered from the running game, not drawn. A gold rule
under a frame means it is **identical to the frame before it** — which is what
a held frame looks like, and the only honest way to put timing on paper. Three
of them in the middle row is the hitstop; the long one in the bottom row is
the covered frame a respawn happens behind.

Rebuild it with:

```bash
xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 \
  --script tests/feel_frames.gd -- --out /tmp/feel
python3 tests/feel_frames.py /tmp/feel docs/feel-frames.png
```

---

## The one rule

> If a player notices the camera, it is too much.

`docs/art-direction.md` has a section called Restraint and it applies here
with full force. The failure mode of this work is juice for its own sake: a
camera that lurches, a hitstop on everything, a wipe you sit through twice a
minute. Every number below is small on purpose, and the section at the bottom
lists what was built and then removed.

---

## The camera

`scripts/render/game_camera.gd`.

The resting behaviour is unchanged: a dead zone (Godot's drag margins) so a
hop or a turn-around does not shove the screen about, and a vertical anchor on
the last grounded height so jumping does not pan the view. What is new is that
five beats bend it.

| Beat | What the frame does | Budget |
| --- | --- | --- |
| **idle** | stops leading entirely; comes to rest on the character | no lead |
| **running** | drifts ahead in the direction of travel | `look_ahead`, 34 px |
| **a long fall** | follows down, and leads the fall so the ground arrives before the player does | `FALL_LEAD_MAX`, 30 px |
| **a ledge grab** | stops leading, lifts onto the ledge being taken | `GRAB_LIFT`, 10 px |
| **a hard landing** | settles with the weight of it, then recovers | `SETTLE_MAX`, 4 px |
| **a backstep** | holds the lead where it was; dips one pixel | 0.3 of `SETTLE_MAX` |

All the vertical reframing added together is 44 px of the 120 px of world
the camera shows (below), and `tests/feel_camera_test.gd` fails if that grows
past 40% of it.

### How each one is decided

The rules are **static, pure functions** on `GameCamera` — `lead_scale()`,
`fall_lead()`, `anchor_for()` — and `_physics_process` does nothing but
compose them and smooth the result. That is not a testing affectation: it is
the only way to argue about "what does the camera do when the character is
falling and hanging at the same time" without standing in front of a ledge.

The camera smooths on the physics step (`CAMERA2D_PROCESS_PHYSICS`), not the
display's, because the frame is a rule of play: a foe acts only while the
camera shows it (`CameraView`), and it reads the frame without the shake or
the settle (`GameCamera.frame_centre()`). Smoothed per rendered frame, the
frame -- and with it when a cat first saw the prince -- depended on the
display's rate (`tests/unit/test_camera_view.gd`).

- **Lead** scales with speed, not with facing: `|velocity.x| / RUN_SPEED`. A
  standstill leads by nothing, so the frame settles on the character instead
  of sitting permanently off to one side. Extending the lead uses
  `look_ahead_smoothing` (6.0) and retracting it uses `LOOK_BEHIND_SMOOTHING`
  (2.6) — stopping dead should let the frame drift back, not yank it.
- **Fall lead** opens up only past `Tuning.SOFT_LAND_SPEED * 0.5`, which is
  faster than the arc of a plain hop. Derived from the tuning rather than
  picked, so retuning the landings moves the camera's idea of "a real fall"
  with them.
- **The anchor** is the floor underfoot when grounded, the rung underfoot on
  a ladder, the ledge when hanging, and while falling it follows down with
  8 px of slack. It never climbs back up on its own — that is what jumping is,
  and it is the behaviour the camera always had. A ladder is the exception
  that was missing: the frame held still for a whole climb, so the top of the
  Sun Terrace's five-tile cistern ladder put the prince's head out of it.
- **Settle** is an impulse scaled by `Tuning.impact_weight()`, the same number
  the dust and the character art scale off, so the three cannot disagree about
  how hard a landing was. It decays; it does not overshoot.
- **Shake** is unchanged in spirit and still driven off impacts from
  `game.gd`. It is now rounded to whole pixels along with the settle, because
  the world is drawn with nearest filtering and half a pixel of shake is a
  shimmer rather than a movement.

### A fixed 1.5x, and no zoom beats

The camera stands at `GameCamera.ZOOM`, 1.5, in every scene that plays a level
— the Adventure, the campaign's chapters, Endless and the feel lab, which all
frame through `GameCamera` — and never moves off it. The owner's call: at 1:1
the 22-unit figure filled an eighth of the screen's height; at 1.5x it fills
nearly a fifth. The viewport is still 180 units tall, so the HUD, the touch
controls and the sky, which live on CanvasLayers, are drawn exactly as before:
only the world comes closer, and the camera shows 120 units of it (about 213
across on a 16:9 screen, 160 on 4:3).

This section used to argue for no zoom at all: at 320x180 with nearest
filtering, a non-integer zoom resamples the tilemap and puts a soft, uneven
edge on every shadow. That is true of a zoom against the texels, and 1.5 is
not one. The 2D is stretched with `canvas_items`/`keep_height`, so the tilemap
is already drawn at window_height / 180 screen pixels a unit, and the camera's
1.5 multiplies that: 720 → 6, 1080 → 9, 1440 → 12, whole numbers on the
common desktop heights. On a phone where window_height / 180 is already
fractional, it is no worse in kind than 1:1 was.

What still holds is the rest: widening on a fall and tightening on a grab are
the obvious reach for `Camera2D.zoom`, and both are wrong, because a scale in
motion passes through every fraction on the way and the frame shimmers as it
breathes. Integer zoom steps are far too coarse to be subtle. So both beats
are framed with offsets instead, which turns out to be what the player
actually needed: seeing further down a drop is a question of where the frame
sits, not how wide it is. `tests/feel_camera_test.gd` reads the source and
fails on any write to `zoom` but the one, and
`tests/unit/test_adventure_zoom.gd` pins the scale on the scenes, the frame a
foe reads (`CameraView`), the HUD, and the duel's camera, which keeps its own.

Every beat in the table above is in world units and zooms with the world: the
lead, the lift, the fall lead, the settle and the shake are sized against the
body and the tile, and a closer camera shows the same film larger. None was
retuned. The look-ahead was checked on the narrowest screen the game runs on,
4:3 landscape: a full lead plus the dead zone puts the prince 48 units off
centre, 32 inside the trailing edge of a 160-unit frame.

What did change is how much of a room is in shot. Centred on the feet, the
frame shows 60 units above them and 60 below, where it showed 90 and 90: the
head at a full jump's apex (58 above the feet) is still in, but a four-tile
ledge's lip (64) is just out of shot from the floor below it, and the bottom
of a drop deeper than three tiles is out of frame at take-off. A static frame
cannot hold both inside 120 units, and does not need to: a player only needs
the one in front of them. So two beats look where the jump goes, reading the
level's real tiles up to two steps ahead of the feet, and only while the feet
are on the floor:

| Beat | What the frame does | Most |
| --- | --- | --- |
| at a lip | lowers until the bottom of the drop -- floor, one-way floor, spikes or water -- is in shot | 34 px, what leaves the head in shot; a five-tile drop needs 26 |
| under a ledge a jump can grab | rises until its lip is in shot | 10 px, for the four-tile ledge (`Tuning.grab_tiles()`) |

Both ease in on the simulation's clock and drop away the moment the feet
leave the floor, where the fall lead and the grab lift take over. They never
overlap with those, so the camera's budget is the largest beat plus a settle,
not the sum (`tests/feel_camera_test.gd`). `tests/unit/test_camera_looks.gd`
plays them in a real Game: from the lip of a five-tile drop its floor is in
shot, under a four-tile ledge its lip is, and on open floor the frame rests
on the feet. That test's first draft passed with the beats switched off,
because its levels were so short that the world's edge held the frame where
the drop was visible anyway; its levels now stand in open air over deep rock.

Because the frame decides what a foe sees (`CameraView`), looking down a lip
also shows the foes at the bottom of it a moment sooner -- which is what
"no blind jumps" means for a guard standing on the landing.

Because a foe acts only while the camera shows it, a smaller frame is a
change of play, and three places felt it. Chapter III's frozen clear run takes
a step past the torch before it waits for the deck cat, which is off the
frame from the torch itself. The Glassbearer asked an estimate of the frame
(half the viewport round the prince, less the look-ahead), which at 1.5x left
him 62 units of reach and closed Chapter IV's R5 encounter for good; he now
asks `CameraView` like the owl and the blades, and needs all of himself in
the frame. And Chapter V's first owl, perched 120 units over the scythe's
door, is never in the frame from the door, so the twist that draws its stoop
through the blade does not happen: an open item, pinned in
`tests/unit/test_sun_well.gd` so that it shows the day the owl is back in
shot.

### The duel's camera breathes, and why that is not a contradiction

The duel's camera (`scripts/duel/match_camera.gd`, `match_framing.gd`) does
zoom, and is not covered by the rule above, because its problem is the other
way round: two fighters who must both be on screen, at a scale the owner,
playing on a phone, found too small. It comes in to the adventure's scale as
they close and goes out to the old fixed framing as they part.

What keeps it inside this page's rules:

- **At rest it is never fractional.** Every level is a whole number of screen
  pixels per texel, and the view is snapped to the pixel grid. Only the
  frames of an ease between levels are fractional — smoothstepped, 0.6 s in,
  0.3 s out — and a scale that is moving reads as a camera move, where one that
  rests reads as a shimmer. That was judged on frames rendered mid-ease.
- **It is not noticed.** It moves a level at a time, needs 48 px of
  hysteresis, 0.6 s of dwell and 1.2 s since the last step out before it comes
  in, so a fencing exchange at the edge of a threshold does not pump it.
- **It never fights a beat.** On a kill it holds for 0.8 s at the scale the
  kill happened, body in frame, and only then stands back.
- **It is presentation.** It runs in `_process`, reads the match and writes
  nothing; it is the same camera online and against the computer, and a match
  framed every frame steps to the same bytes as one never framed.

`docs/duel-match.md`, *The camera*, has the curve and its numbers.

---

## Hitstop

`Flow.hitstop()` in `scripts/core/flow.gd`, spent by `scripts/core/game.gd`.

A handful of frames where the simulation does not advance. It is the cheapest
weight in the game and the easiest to overspend, so it has a budget:

| Event | Frames | Why |
| --- | --- | --- |
| sword connects (ground swing or air slash) | `HIT_FRAMES` = 4 | enough to register, short enough to swing again |
| stomp | `STOMP_FRAMES` = 5 | heavier: the whole body is behind it |
| plunge into a guard | `PLUNGE_FRAMES` = 6 | the ceiling: the whole fall is behind it, and the sword |
| parry | `PARRY_FRAMES` = 5 | the clang is the moment the player reads that it worked; short of the plunge, because the riposte wants the frame back |
| player takes a hit | `HURT_FRAMES` = 3 | the player needs control back, not a lesson |
| death | 0 | death has its own beat, below |

Two rules keep it from compounding:

- **`MAX_HITSTOP` is 6 frames** and stops are taken with `max()`, never
  summed. Three things connecting in one frame cannot stack into a stutter.
- **`IMPACT_COOLDOWN` is 0.16 s** in `game.gd`. The attack rect stays live for
  about eight frames and the interaction pass runs on every one of them, so
  without a cooldown a single swing spends the budget two or three times over
  and the frame appears to freeze for a fifth of a second. The filmstrip
  caught exactly that before the cooldown existed.
- **One swing wounds a guard once.** The cooldown only rationed the
  *hitstop*; the wound itself was still dealt on every live frame, so one
  swing took both of a guard's hearts. `Game` now remembers which guards the
  current swing has hit and forgets on the next `attacked`
  (`tests/unit/test_one_swing.gd`).

While a hitstop holds, `Game` stops stepping the player and the entities,
`GameCamera` holds its position and does not re-roll the shake, and `PlayerFx`
holds its particles and the sword trail. All four have to agree or the freeze
reads as a dropped frame instead of as weight.

A hitstop belongs to the scene it was struck in. `Flow` outlives scenes, so
`Flow.enter()` puts out any hitstop still running when a scene comes in: a
kill on the frame before a door used to freeze the next chapter's first
frames (`tests/unit/test_hitstop_scene.gd`).

### The specials' beats

The two special moves (`docs/character.md`) each get one beat, built from the
same four parts as every other impact so they cannot disagree with each other:
held frames, camera, sparks through `PlayerFx.sword_hit()`, and sound through
`GameAudio.cue()`.

| Moment | Held | Camera | Sparks | Sound |
| --- | --- | --- | --- | --- |
| plunge finds a guard | 6 | shake 2.8, settle at full weight | at his helm, full weight | `guard_hit` at 0.8 under `land_hard` at −6 dB |
| plunge meets stone | 0 | shake 2.2, on top of the hard landing's own | at the point, 0.45 | `sword_hit` at 0.62 under the landing's thump |
| parry turns a cut | 5 | shake 0.8, settle 0.35 | where the blades meet, 0.7 | `sword_hit` at 1.35: a bright clang, not the dull wound |

| backstep pushes off | 0 | no shake; settle 0.3 (one pixel); the lead is held | none: five motes of grit thrown forward from the front foot | `cloth` at −2 dB with `sword` at 0.7, −10 dB under it: a whoosh, not a swing |
| backstep lets a cut by | 0 | nothing | none | nothing beyond the guard's own `sword` |
| roll | 0 | nothing: the lead follows it, since it faces the way it goes | none | `cloth` at −2 dB, the duel's roll |
| roll goes under a blow | 0 | nothing | none | nothing beyond the foe's own |
| dive kick leaves | 0 | nothing | none | `jump` at 0.85, −2 dB, the duel's dive kick |
| dive kick or sweep rocks a foe | 3 | shake 1.4, settle 0.25 | at his head, 0.5 | `guard_hit` at 0.85, −2 dB: the duel's knock-down, a body hit and not a blade in it |
| dive kick off a shield or the King | 3 | the block's beat | the block's | the block's clang |
| sword leaves the hand | 0 | nothing | none | `sword` at 0.7, −2 dB, the duel's throw |
| thrown sword finds a foe | the swing's | the swing's | the swing's | the swing's: it is the same blade |
| sword back in the hand | 0 | nothing | none | `catch` (the duel's palm slap) at 1.3, −4 dB |

The plunge into stone holds no frames on purpose. Hitstop is for something
that resists you, and the floor was simply there — the same reason a landing
does not hold any (below). The parry's camera is nearly still on purpose too:
a parry is the prince standing his ground, and a frame that lurches says the
opposite.

The backstep is the quietest beat of all, because nothing connects. Its feel
is the push-off — the grit, the cloth, the low whoosh of the blade drawn back,
and the frame giving one pixel as the weight goes onto the rear foot
(`Game.BACKSTEP_SETTLE`). A cut it lets by has no beat of its own: no hitstop,
since nothing resisted, and no spark or clang, since nothing met. The guard's
cut is already heard, and the hit that did not land is the read.

One camera rule had to change for it. The lead is scaled by speed and aimed by
facing, and the backstep is the one move that is fast while facing against its
own motion: left alone, it threw the frame most of a full lead *toward* the
guard and drifted it back over a second — a lurch on every dodge. While
`Player.is_backstepping()`, `GameCamera` holds the lead where it was, and the
dead zone takes the 23 px step. `tests/unit/test_backstep_costs.gd` fails if
the lead moves.

### The duel's moves' beats

The duel's moves (`docs/character.md`, "The duel's moves in the adventure")
borrow the duel's voices so a player who has heard them there hears the same
move here, and their beats from the table above. A kick that rocks a foe is
the stagger's beat -- held frames, because the foe resisted, but the lightest
held beat in the game, three frames, since nothing was cut -- and a kick off
a shield is the block's. The thrown sword finding a foe is a swing's beat
exactly, because it is the swing's blade. The roll, like the backstep, is felt
in its going and not in what it avoids: a blow it goes under has no beat,
and the missing hit is the read. The blade lying on the floor flashes every
half second, so a sword that has to be found is found by the eye before it is
looked for, and it is lifted out of the grade like the prince.

### Hitstop and the duel — read this before changing anything

Hitstop here is a **real freeze of the simulation**, not a presentational
trick. That is only sound because of where it is driven from.

A duel steps in `_physics_process` and both peers must reach the same state
from the same inputs on the same frame (`docs/netplay.md`). A frozen frame
would have to be a decision both of them made identically — and a sword
landing is detected locally, on a client that is predicting ahead of the
host's authoritative state. One peer freezing is one peer diverging.

What keeps that from happening:

- `Flow` is **not an autoload**. It is a self-installing node, and the only
  thing that installs it is `Game._ready()`. The duel scenes do not run
  `Game`, so in a duel there is no `Flow` and `is_hitstopped()` is constantly
  false.
- `Flow.hitstop()` has exactly **one caller**, `scripts/core/game.gd`.
- `tests/feel_flow_test.gd` scans the source and fails if anything under
  `scripts/duel/` or `scripts/net/` so much as mentions `Flow` or `hitstop`,
  and fails if a second caller of `Flow.hitstop()` appears anywhere.

*Reading* the flag is harmless and `PlayerFx` does it — a duellist's dust
holds still in a held frame, in the single-player modes where frames are ever
held, and the branch is simply never taken in a duel.

If a duel ever wants impact, it must be **presentational only**: shake, a
flash, a camera settle. Nothing that changes how many times `DuelMatch.step()`
runs, and nothing that changes what it is given. `docs/duel-spec.md` draws the
same line from the other side — "gore, dust and camera do not [go in the
snapshot]" — and notes that one field hiding outside the snapshot is what
caused the only desync the project has had.

---

## Transitions

`scripts/core/flow.gd`. Every scene change in the game goes through it, so
none of them is a hard cut.

### The look

A hard-edged shadow sweeping across the frame, left to right, at the same low
rake as the sun: a two-pixel lit rim at the leading edge, a step of crimson
behind it, then ink. Three flat values, no gradient anywhere. It is a cast
shadow passing over the scene — a crossfade would mean a frame with no hard
edges in it, which the look cannot have.

The caller's work happens at **full cover**, so a respawn, a rebuild or a
scene swap is never seen.

### The API

```gdscript
Flow.enter(self)                              # reveal: call from a scene's _ready()
Flow.wipe(self, _restart)                     # cover, do the work, uncover
Flow.change_scene(self, MENU_SCENE)           # the only wrapper around change_scene_to_file
Flow.wipe(self, _restart, Flow.Pace.FAST)     # the same, at retry speed
Flow.busy()                                   # true while a transition owns the screen
```

| Stage | Normal | Fast (`Pace.FAST`, 0.55×) |
| --- | --- | --- |
| cover | 160 ms | 88 ms |
| hold | 70 ms | 39 ms |
| uncover | 200 ms | 110 ms |
| **total** | **430 ms** | **237 ms** |

The hold exists because `change_scene_to_file` is deferred: without it the
shadow would start to lift off a scene that is still being built.

The whole state machine runs in `_physics_process`, not `_process`. A wipe
looks like pure presentation — `MatchCamera` reaches the opposite conclusion
for that reason — but this one fires the caller's work at full cover, and that
work is a respawn or a scene change. A retry landing on frame 23 at 60 fps and
frame 11 at 30 fps is gameplay depending on the display, which `CLAUDE.md`
rules out. The reason `MatchCamera` avoids the physics clock — a reconciling
client may step it twice in one frame — cannot reach `Flow`, because a duel
never runs `Game` and so never installs one.

`Flow.enter()` is a no-op while a transition is already running, which makes
it safe to call unconditionally from `_ready()`. That is what gives an
incoming wipe even when the *outgoing* half came from somewhere that still
calls `change_scene_to_file` directly — the menu, today.

> **For whoever owns `scripts/ui/menu.gd`:** one line gets the outgoing half
> too. Replace `get_tree().change_scene_to_file(scene)` with
> `Flow.change_scene(self, scene)`. The same applies to
> `scripts/core/boot.gd`, though boot → menu is the one cut nobody sees.

### Where it is used

| From | To | Pace |
| --- | --- | --- |
| any scene | itself, on load | reveal only |
| pause → menu | `menu.tscn` | normal |
| complete → replay | same level, rebuilt behind the cover | normal |
| complete → descend (Endless) | the next ruin, generated behind the cover | normal |
| complete → menu | `menu.tscn` | normal |
| death → respawn | the last torch, behind the cover | **fast** |

---

## Death, retry and completion

`scripts/core/game.gd`, all of it marked `--- feel/flow (additive) ---`.

Dying used to hold for 1.1 s and then hard-cut to a respawned level. It now
costs about half a second, and the half second is *readable*:

| From death | What happens |
| --- | --- |
| 0 ms | the hit lands: dust burst, camera shake, the body goes down |
| 0–300 ms | `DEATH_HOLD`. The beat. You can see what killed you |
| from 100 ms | `DEATH_SKIP_DELAY` has passed — **jump skips the rest** |
| 300–388 ms | the shadow sweeps in, fast pace |
| **388 ms** | full cover. The character is respawned at the last torch **here** |
| 388–427 ms | the hold: one covered frame, and nobody saw the teleport |
| 427–537 ms | the shadow lifts off a character who has been playable since 388 ms |

The two numbers that matter are 300 ms of beat and the fact that the
restart happens *behind* the cover rather than after it. The player is in
control again while the shadow is still clearing, which is the thing that
makes a retry feel instant rather than merely short.

### A fall of ten tiles

The owner's rule (`docs/campaign.md`, "Decided by the owner"): a fall of ten
tiles or more kills. It is twice the deepest drop a level may ask for, so it
only ever ends a mistake, and it has to be as readable as a cut — one cause,
on screen, told by the landing itself.

**It is measured as a height, from the apex.** `Tuning.FATAL_FALL_TILES` is
10; `Tuning.is_fatal_fall()` is the one comparison the player dies by and the
proof prunes by. A landing speed cannot carry it: a fall from rest reaches
`MAX_FALL_SPEED` five tiles down (`Tuning.terminal_fall_height()`, 80 px at
60 Hz), so the deepest intended drop and a fatal one land at the same
360 px/s. What tells them apart is how far the feet came down from where the
body last stopped going up — so a full jump off a ledge counts its own rise:
a walk off nine tiles is survived, a jump off eight is not
(`Tuning.safe_jump_drop_tiles()` is 7).

| Resets the fall | Why |
| --- | --- |
| the floor, and a lift on it | held up: an eleven-tile ride down on a lift's slab is no fall; only the drop after leaving it counts |
| a ladder, climbed down or caught | the rungs hold him: a long ladder is no fall, and a fall caught on one is two short ones |
| a ledge grab | the hands stop him; letting go starts a new fall from the hang |
| going up | a bounce off a guard, stomped or plunged, is a new arc — a guard at the foot of a drop breaks the fall |

**The plunge is a fall.** It drops at the hardest speed the game has, and
exempting it would make down + SWORD a way to cancel any fall: the rule would
kill only players who had not found the trick. **Water and spikes** need no
exception — each kills on contact, a frame or more before the feet can reach
the bed, so a fall into them is a death by them, with that one cause.

The beat is the landing, made the death (`Player._fall_to_death()`):

| Part | A hard landing (5–9 tiles) | A fatal fall (10+) |
| --- | --- | --- |
| body | `LAND`, squashed, 11 frames of recovery | `DEAD` on the frame it hits: folded at the knees, then face down in a fifth of a second, arms out ahead, the blade knocked flat beyond them — the wound's death goes over *backwards* off a knockback hop, this one goes down *forwards* where it landed, with no hop |
| sound | `land_hard` at 0.92 | `land_hard` a fifth lower at +2 dB, stone under it, then `die` |
| camera | shake 1.6, settle at full weight | the same landing, then the death's shake 3.0 |
| dust, haptics | full-weight dust and buzz | the same, then the death's burst and buzz |

After that it is the ordinary death: `died`, the 300 ms hold, the fast wipe,
the respawn at the last torch. No hitstop, for the same reason a landing
holds none. `tests/unit/test_fatal_fall.gd` plays all of it in the real
scene, each death announced to the death watch.

### Checkpoints: the torches

Half a second of retry is worth nothing if the retry starts at the spawn. A
missed jump near the end of the Sun Terrace used to cost the whole level; on
a 170-column Endless ruin, two minutes of walking back. So **every torch is a
checkpoint**, claimed by reaching it on your feet — the flame flares once, a
low chime plays, and the next death comes back there.

| Rule | Why |
| --- | --- |
| A torch counts only if `LevelReachability.verify_from()` routes from it to the exit | a torch in a dead-end pit would make every death a return to the same pit |
| Forward only, measured toward the exit door | walking back past an earlier torch cannot cost you progress |
| `;! checkpoints route` measures "toward" along the proved route instead | a tower's climb zig-zags away from the door's column and back, and by the column its higher torch would be refused |
| Relics stay picked up; guards you killed stay dead | the level remembers what you did |
| Guards still standing go back to their posts | a respawn is never into the fight that killed you |
| 0.9 s of grace (`INVULNERABLE_TIME`) after the respawn | a torch can stand on a guard's beat |
| The clock keeps running | a death costs the seconds since the torch, and nothing more |

With `;! checkpoints route`, "further on" is the length of the shortest
route the proof knows from the torch to the door, in tiles
(`scripts/levels/reach_route.gd`): one flood from the spawn over the proof's
own states, then one walk back from the door. Each move costs the tiles it
crosses; counting moves instead would make a torch at the far end of its
ledge as far on as one at the near end. `tests/unit/test_route_checkpoints.gd`
climbs a zig-zag tower whose higher torch the door's column refuses. A level
that does not ask keeps the column, which every shipping level was proved
with.

`Game.checkpoint_cells()` proves the torches once per level, from the door
backwards: each torch only has to reach one already proved, so ten torches
cost about what one full-level search does. Jump-to-replay on the complete
screen is still a full restart — clock, relics, guards and checkpoint.

**The last torch outlives the session, in the campaign.** Progress was
saved only on a clear, and CONTINUE started the chapter over, so a chapter
left for a phone call was replayed from its first stone. Now the moment a
torch is taken in a chapter (`Game.checkpoint_taken`), `CampaignGame` saves
its cell, the wires latched then and the clock to `user://progress.cfg`
(`CampaignProgress.set_torch()`), and CONTINUE puts the prince back on it
through `Game.resume_at()`: a respawn there on a freshly built level.

| Rule | Why |
| --- | --- |
| Only CONTINUE resumes; the chapter's own row starts it over | the row is how a player asks for a fresh run, CONTINUE how they ask to carry on |
| The chapter's row, RESTART CHAPTER and a clear each forget the torch | each ends the run the torch belonged to |
| The latched wires come back with it, and only ones the level declares | the torch was proved from the masks the prince can stand on it under; a gate he latched open behind him has to stay open, or the respawn could be a soft lock |
| A cell the level no longer proves a checkpoint is refused, and forgotten | a level edited since the save must not put him in a wall |
| The clock comes back as it was at the torch | a best time from a resumed run is the whole run's, give or take the stretch since the torch |
| Foes, relics, secrets and the Eclipse's won phases do not | a fresh load is the level as authored; foes standing and relics in place are a state the proof covers, and are only more to do |

`tests/unit/test_campaign_torch.gd` holds each of those.

Completing a level is unchanged in substance — the overlay, the relic count,
the time — except that jump-to-replay and sword-to-menu now wipe instead of
cutting, and both are gated on `Flow.busy()` so a mashed button cannot queue a
second transition behind the first.

---

## Haptics

`Flow.haptic(strength)`, called from `scripts/player/player_fx.gd`.

A buzz scaled 0..1, 12–45 ms, off `Input.vibrate_handheld()`. It fires on
landings above `Tuning.impact_weight()` 0.35 (a landing lighter than that is a
touchdown, not an impact), on sword and stomp connections, on taking a hit and
on dying — all scaled by the same weight the dust and the camera use.

The setting lives in `user://feel.cfg` under `[feel] haptics`, and
`Flow.set_haptics_enabled()` writes it. **It defaults to on where there is
something to vibrate — `OS.has_feature("mobile")` — and off everywhere else**,
so a desktop or web build never pays for it and a phone gets it without a
trip to the settings page. The page's **HAPTICS** row switches it, and buzzes
once when it is switched on, so the switch is felt as well as read.

Android also has to be asked: `permissions/vibrate` in `export_presets.cfg`.
Without it every buzz is refused in silence.

---

## Blood

A guard cut down used to make the wound's sound and fall over, which read as
a stagger that did not get up. A kill now reads as a kill
(`scripts/world/bloodshed.gd`):

| Part | What | Why |
| --- | --- | --- |
| the sound | `kill`, on top of the wound: the blow, the death figure's first two notes, the body on stone | the same opening as the prince's own `die`, so a death sounds like a death in both directions (docs/audio.md) |
| the burst | 24 drops from the middle of the body the blade reached, thrown away from the prince: the first quarter fast and flat (the spurt that says which way the blade went), the rest climbing and falling, one in five back over the shoulder | directed by the blow, and a burst rather than a jet |
| the stains | a drop that meets stone stays: a smear along a floor (fresh over dried), a blob and a run down a wall | the floor is a record of the fight, as in the duel |
| the pool | 16 to 24 pixels wide under the body: it spreads for 1.5 s, is wet for 4 s (the glint on its sunward end, a dried heart), dries from the rim in over 6 s, and stays | a kill leaves a mark you can find again from across the room |
| the prince | four drops when he is cut; when he dies, fourteen and a pool of his own, 10 to 14 wide, that the respawn leaves on the floor | still smaller than a kill: the burst is the reward for a blow landed, and his own blood should not compete with it |

**Art direction.** The blood ramp — `Palette.blood`, `BLOOD_DRIED` and the
`BLOOD_WET` glint, the fifth rationed accent (docs/art-direction.md, "The
fifth accent: blood") — opaque, one to three pixels, snapped to the grid every
frame. No glow, no alpha, no fade. Every mark is two tones, because the fresh
red is weakest on the mid crimson and the dried tone on the darkest stone,
and each is strong where the other is weak. It is graded like the stone: a
chapter's hour lands on the blood through the canvas and on the stone through
the world shader's tint, the same multiply, so a kill at night is as dark as
the stone it lies on and no darker.

**Phones.** At most 128 drops in the air, 600 stains and 48 pools in a level,
in fixed arrays drawn as rects in one pass; past a cap the oldest goes. The
field redraws every frame only while a drop is in the air or a pool is
drying.

**What comes off.** At BRUTAL a killed foe loses something: its head to a
plunge or a stomp, and to a sword the next thing it has to lose, so three
guards in a row do not die alike. The guard has a head, his upper half and an
arm; every other foe a head, and the King his crown. The part is drawn by the
art that drew it attached (`FoeArt.loose()`), so a new foe needs only to be
drawn by a `FoeArt` to lose its head. Pieces bounce, roll, stay for the life of
the level like the stains, and are held by `Remains`.

**The foe contract.** Nothing names a kind of foe. Bloodshed watches the
level's entity node and hears `defeated` on every Foe that enters it — placed,
put back at a respawn, summoned, or a kind added after this was written.
`Game` has three additive lines: the field, `Bloodshed.install()` and a
`blood.clear()` in `_restart()`.

**What a death and a restart do.** A checkpoint respawn keeps every stain:
the level remembers what you did, and a guard you cut down stays down beside
his blood. A restart clears it. The node is a child of `Game`, so the next
level — which is a new `Game` — starts clean.

`tests/unit/test_bloodshed.gd` kills every foe kind in the entity registry
(read at run time, so a new kind is covered the day it is registered) and a
toy foe of its own, and checks the burst, the stains, the kill's sound, the
direction, the caps, the respawn and the restart.

## What was deliberately left out

Each of these was considered, and some were built and then taken out again.

- **Camera zoom** on falls and ledge grabs. Argued above: a scale in motion
  shimmers every edge in the frame, so the Adventure's 1.5x is fixed. (The
  duel's two-fighter framing does zoom, in whole pixels per texel at rest; see
  *The duel's camera breathes*.)
- **Hitstop on relic pickup, on landing, and on the exit door.** Hitstop is
  for things that resist you. A relic that stops time is a relic that feels
  like a mistake.
- **Any hitstop at all in the duel.** Not a scoping decision — a correctness
  one. See above.
- **A rotational kick on impact.** `ignore_rotation` stays on. A tilted frame
  on a pixel grid is a resampled frame.
- **Spring overshoot on the landing settle.** The frame dips and returns. An
  overshoot is a bounce, and the character already has a landing animation
  that does that job inside the silhouette.
- **A death animation or a "you died" card.** The dust burst and 300 ms is
  the whole ceremony. Anything more is something the player reads once and
  then waits through four hundred times.
- **A slow-motion ramp out of a death.** `Engine.time_scale` would be the
  obvious tool and it also scales the physics step — the exact thing that must
  not vary.
- **Transition variety.** One wipe, one direction, two speeds. A game with
  four transitions has no transition.
- **Screen flash on impact.** `PlayerArt` already burns the character's own
  planes white; a full-screen flash would be the second time the same frame
  says the same thing.

---

## Tests

```bash
godot --headless --script tests/feel_flow_test.gd     # transitions, budget, the duel guard
godot --headless --script tests/feel_camera_test.gd   # the framing rules and the held frame
```

Both are standalone `SceneTree` scripts named `*_test.gd`, which is the suffix
`.github/scripts/run_tests.sh` discovers. `tests/feel_frames.gd` is *not*
named that way on purpose: it is the rendering harness, not a test.
