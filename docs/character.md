# The character

How the figure is drawn, how it is posed, and what the tuning numbers behind
it are for.

There is one figure: a stick, a round head on a body of lines. The character
is still **the prince** -- in the Adventure's story, in this document and in
the code (`prince_table()`, `prince_moves.gd`) -- but the hooded, robed figure
that first had the name is retired, and so is the heroine who shared its
skeleton. What is left of them, and why some pose fields are still named for
a hood and a cloak, is under [History](#history-the-robed-figures).

![every state](character-states.png)

## The constraint

The figure is 22 px tall on a 180 px viewport. On a phone that is roughly a
fingernail. Everything in `scripts/player/player_art.gd` follows from that:

- **Silhouette first.** A pose that only reads from its interior does not read.
  Every state below is distinguishable with the colours thrown away.
- **Lit, shade, ink.** Every stroke is a core of colour inside an ink casing,
  because a line one pixel wide vanishes against terrain that is itself red
  and gold: the near limbs in the lit cloth, the far limbs in the shade cloth,
  ink round all of it. That is the entire value structure, and the casing is
  what makes a red figure legible on a red wall.
- **Flat planes, hard edges, no gradients.** The concept art's language, and
  conveniently also the cheapest thing to draw.
- **No image assets.** Everything comes out of `Palette` through
  `draw_colored_polygon`, `draw_rect` and friends. That is deliberate: the
  whole look re-lights from one table.

The light is fixed in the **world**, not on the character: it comes from the
left, the same direction `AsciiLevel.atlas_for()` lights the terrain from. So
the head is lit on its world-left half whichever way the character faces,
with the hard shadow edge down its middle. A line has no left half, so the
limbs are told apart by depth instead: the near ones lit, the far ones in
shade.

## The pose vocabulary

`_posture()` turns `(state, state_time)` into a **pose**: a flat dictionary of
named quantities. A pose contains no coordinates. `_rig()` turns a pose into
points, applying squash, lean, sink and the mirror for `facing` exactly once,
and the costume strokes the rig and knows nothing about state.

Poses are written in **forward space**: `+x` is the way the character faces,
and `_rig()` mirrors it. Angles are radians, `0` straight forward, positive
downward. `_pose()` lists every field with the value it takes when a state
does not care:

| Field | What it moves |
| --- | --- |
| `squash` | vertical scale; width compensates, so volume roughly holds |
| `sink` | folds the body down **without** shrinking the head — a crouch, a dead hang |
| `bob` | whole-body vertical offset, for the run's footfall |
| `lean` | forward offset at the shoulders, tapering to nothing at the feet |
| `tilt` | rotation about the feet — only HURT and DEAD use it |
| `dangle` | how far **below** the origin the feet hang |
| `head_push` / `face` | the head: `head_push` slides it along forward, `face` is which way the eye looks and may go negative to look backwards |
| `glint` | the eye: a dot while it is above 0, a closed slit at 0 |
| `stride` / `stance` / `knee` | the legs |
| `arm_a` / `arm_b` (+ `_len`) | front and back arm |
| `blade` / `blade_len` / `blade_hot` | the sword; `INF` hides it |
| `spin` | a turn of the whole body about the waist: the flips (`Acrobatics`, below) |
| `yaw` | a turn of the whole body about its own height, seen from the side: a pirouette |
| `hips` | the weight: hips ahead of the feet in a lunge, behind them in a wind-up |
| `skim` | above zero, a blade that would go through the floor is drawn along it |
| `shadow_spread` | how much wider the contact shadow lies under a pose that plants itself wide: a crouch, a turn, a landing |

### What each state is supposed to read as

| State | The read |
| --- | --- |
| `IDLE` | a standing line under a round head, the blade low behind; it breathes -- a fifth of a pixel of bob -- and is never quite still |
| `WALK` | a short stride, upright |
| `RUN` | deep stride, 3 px of forward lean |
| `TURN` | the heel digs in and the body is thrown back against the way it was going, blade trailing; the eye is already round to the new way while the body is still travelling the old one |
| `CROUCH` | folded to `CROUCH_HEIGHT` by `sink`, not by scale: the head keeps its size over the bent knees |
| `JUMP` | stretched, an arm thrown up; from a run it turns over in a front flip (Flips, below) |
| `FALL` | arms up and reaching — the ledge-grab probe fires from here, so the pose has to look like it is asking for a ledge |
| `LAND` | squashed, knees out, dust |
| `HANG` | two hands on the lip above one straight hanging line. Nothing else in the game has that shape |
| `CLIMB_UP` | a knee driven onto the ledge, then standing up over it, interpolated by the climb's own progress |
| `LADDER` | both arms up the rails, hands and feet alternating; JUMP leaves it as a `JUMP` |
| `ATTACK` | one of ten strokes ([The strokes](#the-strokes)): wound up behind him, across the front, spent; whichever it is, the blade crosses `Player.attack_rect()` while that is live |
| `AIR_SLASH` | one of three, knees drawn up off the floor instead of planted wide: the somersault at a run, the two-handed cleave from a standing jump, the rising cut at somebody overhead |
| `PLUNGE` | the only vertical line in the moveset: both hands at the hip, point straight down past the tucked feet |
| `PLUNGE_LAND` | down on one knee over a blade bitten into the stone, drawn short because the buried part is not there to see, then dragged free |
| `PARRY` | the high guard: weight on the back foot, both hands over the head and the blade across above it, where the sentinel's cut comes down; the edge gleams only while the parry can still turn a cut |
| `BACKSTEP` | the parry's opposite: leaning *away*, the blade upright in front of the face rather than level over the head, the free arm flung back for balance, feet off the floor for the middle of the slide -- which the stick spends in a backflip (Flips, below) -- then the knees taking the weight; the edge gleams only while a cut from the front would miss |
| `ROLL` | pitched forward over the knees, head tucked, inside the 9 px the tuck is to a foe, and turned once over while it is (Flips, below); then up off a crouch with the head last. Pitched, not folded: the head keeps its size, so folding sinks the hips through the floor (the duel's roll found that first) |
| `DIVE_KICK` | heel first and leading, the body laid back behind the line, the sword held back out of it: the one attack the blade takes no part in |
| `KICK_LAND` | a wide crouch on both feet, hands to the floor: planted |
| `THROW` | drawn back over the shoulder, flung forward; the blade leaves the drawing on the release frame, as it leaves the hand |
| `SWEEP` | the duel's sweep: half down, one leg scything along the floor exactly in its live window |
| `PICKUP` | a stoop onto the front knee, hand to the floor, up with the blade |
| *unarmed* | any pose with an empty hand: no blade, the sword hand opened a little forward -- reaching, not holding (`MovePoses.unarmed()`) |
| `FEIGN` | `DEAD`, the backwards one, on purpose: anything that gave it away to the player would give it away to the guard |
| `HURT` | thrown back and tilted, head knocked away, whole figure burned white for 0.14 s |
| `DEAD` | toppled, full length on the floor. Over *backwards* off a wound's knockback, head and blade behind; from a fatal fall (`Player.is_fallen()`), folded at the knees on the frame it lands and then *face down* in a fifth of a second, arms flung ahead and the blade knocked flat beyond them, with no hop — so a fall never shares a silhouette with a cut |

## The strokes

The owner: "The sword movements should be more elegant, versatile. At the moment it
feels always like one move." It was one move. `ATTACK` was a formula with two curves in
it, drawn alike for every press: and on its first frames the blade went to its wind-up
*through the front*, because an angle was eased as a number and not the short way round,
so each cut was a wave, a cut, and a drift back up to where the wave began.

![the strokes, one after another](strokes.png)

Now a press is one of thirteen strokes. `PrinceStrokes` says which, `StrokePoses` holds
them as keys on a timeline, and **the fight does not know**: `ATTACK_TIME`, the live
window, the rect, the reach and the wound are the same for all of them, and nothing in
the state machine reads the kind (`tests/unit/test_strokes.gd` holds the table to it).

| When | The stroke |
| --- | --- |
| standing, first press | by turns the **cut**, from over the shoulder down, and the **thrust**, a lunge off the rear foot |
| pressed again within `CHAIN` (0.4 s) of the end | the next in the phrase, from where the blade is: the **backhand** back up on a passing step, the **turn**, once round into a long stance, and on |
| out of a run | the **pass**: the blade trailing, flat by the front, up |
| crouching | **low** along the floor, and **back** over it. The body stays down, as the hitbox always did |
| after a parry that turned a cut | the **riposte**: the hand stays high and the point drops |
| out of a roll, or at somebody overhead | the **rise**, both hands, from the knees |
| at somebody small | the **chop**, both hands, straight down |
| out of a backstep | the thrust |
| in the air | the **wheel** at a run (the somersault), the **cleave** from a standing jump, the **rise** at somebody above; a second press alternates |

After the last one he holds the fencer's guard for about half a second and lowers the
blade. That is drawing over `IDLE`, and over `WALK` and `RUN` for the arms alone: he can
already do anything.

**The trail is the arc.** `PlayerArt._draw_swoosh()` poses the last 75 ms of the stroke
again, twenty times, and joins the blades; joined from the frames it was a slab with two
corners, since a cut is over in four of them. What it is made of is the world's: a
white shape with a line round it in the Comic, a brush that runs dry in China, an outline
on the Moon (`FigureStyle.Trail`).

`tools/stroke_strip.gd` films any list of keys a frame at a time, which is how a stroke is
judged: a pose sheet cannot show whether the end of one is the start of the next.

## The sword in the air

A sword press in a jump or a fall used to sit in the buffer until the feet
came down. It now slashes there and then: `AIR_SLASH`, the ground swing's
timing (`ATTACK_TIME`, the same live window) on a steeper arc whose band runs
from the chest to 4 px below the feet (`AIR_SLASH_HEIGHT`), so a tapped hop
cuts a guard standing in front of it. It wounds through exactly the code a
ground swing does — `Player.attack_rect()` feeds `GameReferee.resolve_foe()`, and
the `attacked` signal that clears the one-swing-one-heart memory fires once
per slash. A slash that lands soft finishes on the feet as `ATTACK` at the
same phase without re-firing `attacked`, so it is still one swing; a landing
heavy enough to cost recovery takes over, as it does for every state.

**It does not touch momentum,** and that is a decision rather than an
omission. The slash is steered by the same `_steer()` as `JUMP` and `FALL`,
keeps gravity and the jump cut, and so a jump with a slash in it traces the
same arc, frame for frame, as the same jump without
(`tests/unit/test_air_slash.gd` compares them). A slash that hung at the apex
or carried the prince forward would stretch every gap past `Tuning.gap_tiles()`
— a second derivation of the grammar hiding in the moveset — and one that
braked would drop a swing thrown half way across a gap into the pit, on a
phone where SWORD sits next to JUMP. The one thing it costs is a ledge: a
slashing prince is holding a sword, so the grab probe is off until it ends.

## The two specials

Two moves on top of the swing, each made of the stick and SWORD, because a
phone has two buttons and the brief was not to add a third. Up and down are
the only directions a thumb can add to SWORD without changing where the prince
is going, and each points at where its move happens: the parry goes up to meet
an overhead cut, the plunge goes down. Both are built against the sentinel's
three beats — the 27-frame raise, the 9-frame cut and the 33-frame opening —
and `tests/unit/test_specials.gd` pins each risk and reward against
`Patrol`'s numbers the way `test_patrol.gd` pins the plain swing.

| | **Plunge** | **Parry** |
| --- | --- | --- |
| Touch | stick **down** + **SWORD**, in a jump or a fall -- or standing on a one-way floor, which it plunges through (`Player._plunge_through()`) | stick **up** + **SWORD**, on the ground |
| Keyboard / pad | down + sword in the air, or on a one-way floor | up + sword |
| What it does | gives up the run (`velocity.x` 0), drops at `MAX_FALL_SPEED` with the point `PLUNGE_REACH` (8 px) under the feet; no steering, no ledge | plants the feet and raises the blade for `PARRY_TIME` (24 frames); it turns a cut only in the first `PARRY_ACTIVE` (12) and only from the front |
| Reward | a heart from where the guard cannot answer: his cut stops at `CUT_HIGH` (18 px), below the top of his own helm, so a body coming down on him is out of it; then it springs back off him (`STOMP_BOUNCE`, as a stomp does) into a jump that can plunge again | no wound to the guard, but his sabre is thrown wide and he reels where he stands for `PARRIED_TIME` (54 frames) — longer than the 33 of a whiffed cut, with the prince already inside reach — and the riposte skips the parry's recovery |
| Risk | a plunge that meets stone bites it and holds the prince for `PLUNGE_RECOVER` (25 frames), jump or no jump; landed in front of a guard that raises on him, 25 frames plus the sword's lead is longer than the raise, so he eats the cut. Over a pit there is no grab to save it | thrown on sight, it is down again 15 frames before the cut lands and the recovery holds him there: the swing is the answer to a raise caught early, the parry to one caught late (after about frame 23, where a swing no longer lands first) |
| Feel | `PLUNGE_FRAMES` (6) hitstop, the ceiling; shake 2.8, a full-weight settle, sparks at the helm, a low `guard_hit` under a `land_hard` thump. Into stone: no hitstop, shake 2.2 on top of the landing, sparks at the point, a low `sword_hit` ring | `PARRY_FRAMES` (5) hitstop, sparks where the blades meet, almost no camera (shake 0.8), a bright `sword_hit` clang at pitch 1.35; the raise itself is a high, quiet `sword` |

Neither is grammar. The plunge only ever drops straight down, which no level
needs and every fall already covers, and the parry does not move the prince;
`LevelReachability` offers neither. The plunge is also the stomp with a sword
in it: the stomp still works without one, and it shares its bounce constant.

There is no in-game control hint in the adventure to update — the touch
buttons are lettered JUMP and SWORD and nothing else is written on screen
during play — so the combinations are documented in the README's controls
table, which is where the game tells a player what the buttons do.

## The backstep

The third move made of the stick and SWORD: **stick back + SWORD, on the
ground**. A slide of `backstep_distance()` — 22.75 px, about 1.4 tiles — away
from the way the prince faces, the blade raised across his body. For the
first `BACKSTEP_ACTIVE` (15 frames) a guard's cut **from the front** does not
land (`Player.evades()`, checked in `GameReferee.resolve_danger()` after the parry).
From behind — the blade he is stepping back into — or after the window, he is
hit as normal. The parry *wins* the exchange; the backstep *survives* it.

| | |
| --- | --- |
| Touch | stick **back** (away from the way he faces) + **SWORD**, on the ground |
| Keyboard / pad | back + sword |
| Slide | `BACKSTEP_SPEED` 210 px/s falling linearly to nothing over `BACKSTEP_SLIDE` (12 frames); `Tuning.backstep_speed()` is both what moves him and what `backstep_distance()` integrates |
| Whole move | `BACKSTEP_TIME` (27 frames): nothing comes out of it — no swing, no jump, no turn, no second backstep — until it is over |
| Window | `BACKSTEP_ACTIVE` (15 frames), from the front only |
| Rearm | `BACKSTEP_REARM` (12 frames) after the end before the stick and SWORD can make another |
| Feel | cloth at −2 dB and the `sword` voice low and soft (pitch 0.7, −10 dB) as a whoosh under it, both through `GameAudio.cue`; five motes of grit thrown forward from the front foot; the camera dips one pixel (`settle` 0.3) and holds its lead |

### How the stick is read, before the turn

Standing or walking, the stick going back turns the prince on the spot, on
that frame. A backstep that came out after that turn would step back facing
away from the blade, so `_reads_backstep()` reads the stick against the facing
he had *before* it:

- **Stick and button on the same frame:** the turn has not happened yet. It is
  a backstep if that turn would have been on the spot (`|velocity.x|` at or
  under `WALK_SPEED`).
- **Stick a few frames first:** within `BACKSTEP_READ` (6 frames, as long as a
  planted `TURN` lasts) of an on-the-spot turn, SWORD takes the turn back and
  backsteps. A thumb never lands the stick and the button together. A second
  turn inside that time is a wiggle and cancels the first, so back-forward-
  SWORD swings forward instead of stepping toward the blade.
- **At a run:** the stick behind plants a `TURN`, as it always has, and a
  SWORD press in it swings the new way when the turn is done. A running
  prince's weight is going forward; the backstep is a move from a stance.
- **Up wins over back:** up-and-back with SWORD is the parry. A diagonal is a
  thumb reaching for up past a stick that has drifted.
- **SWORD first, stick after:** a swing, as for the parry.
- **Inside the rearm:** the press is whatever it was before the backstep
  existed — a swing the way he faces.

### What it costs, against the guard's beats

`tests/unit/test_backstep.gd` pins each of these against `Patrol`'s 27-frame
raise, 9-frame cut and 33-frame opening, reads the stick and plays the window;
`tests/unit/test_backstep_costs.gd` plays the costs, the edges below, the one
swing and the feel beat. Each test was seen to fail with the thing it guards
broken on purpose.

- **The window outlasts a cut, not a raise.** 15 > 9, so with his back to a
  wall a timed backstep outlasts the whole cut; 15 < 27, so thrown on sight
  with nowhere to go it is over before the blade comes down.
- **No riposte, no reel.** `evades()` arms nothing, the guard goes into his
  plain `RECOVER` (33 frames) instead of the parried reel (54), and a SWORD
  press does not cut the backstep short.
- **Ground is lost.** From where a guard raises (`ENGAGE_GAP`), 22.75 px is
  four times the 5.3 px needed to step out of his cut. Take the latest
  backstep that *needed* its window — thrown two frames before the cut, too
  late to slide clear — and its 27 frames, the run back over the lost ground
  and the swing's lead come to 44 frames from the cut, against an opening that
  closes at 42 (the cut's 9 plus `RECOVER`'s 33). The test models the run with
  the real acceleration and the swing pressed on the run, sliding into reach.
  The parry thrown in the same frames gets its riposte in at once.
- **Blocked, it still answers later than the parry.** Against a wall or at a
  lip the backstep loses no ground, and then the guard's opening *is* his — 25
  frames after the cut, where the parry's riposte comes after the clang's 5
  held frames. A prince with his back to a drop has paid in position already.
- **It does not chain.** The hole between the windows of two backsteps as close
  as they can come is 12 + 12 frames, longer than a cut, and a chain retreats
  at 34 px/s, slower than a walk. A held stick and a mashed button make one.

### Edges and the grammar

**It stops at the lip, as a careful step does.** `Player._careful()` lets the
body end each frame only with the whole of it over floor (solid or one-way)
and none of it in spikes or water; otherwise it stops with the heel on the
edge of the last tile. The tests put a nine-tile drop, a one-tile gap and a
spike pit behind him. A backstep that starts already overhanging a lip goes
nowhere, and keeps its window.

**It is not grammar.** It is ground-only (back + SWORD in the air is the air
slash), no jump comes out of it (a jump out of the slide would carry its speed
into the air), and it crosses no gap of any width, so no level can come to
depend on it and `LevelReachability` offers it nowhere. `hop_tiles()`,
`platform_step_tiles()`, `grab_tiles()` and `gap_tiles()` are unchanged.

**It breaks no wall.** The raised blade is not a blow: `attack_rect()` stays
empty for the whole move, so it neither wounds a guard nor opens a cracked
wall, and it fires no `attacked`, so one swing still takes one heart. Its body
does open a false wall it slides into, exactly as walking into one does.

**Not idle.** `IdleArt.is_calm()` is true only in `IDLE`, so a backstep and
its recovery never start a fidget.

## The duel's moves in the adventure

The owner, after a phone session: "In adventure mode, rolls and other attacks
from the duel are missing." They were, and they are not copied over: the duel
is a fencing game between two equals who die to one touch, and the adventure
is a prince against foes that are not fencers. Each move is what the duel's
move becomes when it meets this bestiary. They run in
`scripts/player/prince_moves.gd`, the prince's sword as a thing in the world
is `scripts/player/prince_blade.gd`, their poses are
`scripts/player/move_poses.gd`, and every number is in `Tuning` under "The
duel's moves". The duel's own files are untouched.

| Move | Input | Numbers | It costs |
| --- | --- | --- | --- |
| Roll | down + JUMP, on stone, not at a run | 21-frame tuck at 115 px/s (40 px), 9 px tall to a foe; 12-frame rise | nothing comes out of the rise; 33 frames committed |
| Dive kick | down + JUMP in a jump or a fall | a straight line at (80, 360) px/s; heel 8 px past the body and below the feet | 24 frames planted if it meets stone |
| Throw | THROW, armed, standing or in the air | 12-frame throw, released at frame 4; 300 px/s level for 6 tiles, 14 px up | the sword, until it is picked up or flies home |
| Pick up | down, standing over the blade | 9-frame stoop | standing still over it |
| Sweep | SWORD with no sword | 16 frames, live 3 to 8, reach 15 px, 8 px band at the feet | it wounds nothing |

### Where each sits on the controls, and why

**The roll is down + JUMP wherever stone is under the feet, and not at a
run.** Down + JUMP is already the drop-through, and that is kept to the
frame: on a floor of one-way tiles -- a platform, a hatch -- the press drops,
exactly as it did. "Stone under the feet" is the exact complement of
`Player._on_one_way_floor()`, the test the drop-through and the hatch's
plunge-through use, so the same press can never mean two things. On
stone the press used to do nothing -- the crouch it came from cannot jump --
so the roll takes only a press that meant nothing. At a run, down + JUMP stays
the jump it always was: at a run a JUMP is nearly always a gap, and a thumb's
stick drifts down, so a roll there would stop at the lip and lose the jump.
From a stand, a walk or a crouch it rolls toward the stick, or the facing.

The alternative, down + JUMP *while moving*, was weighed and turned down: it
puts the roll exactly where the drifting stick is, at a run, and leaves the
standing press -- the one that does nothing -- still doing nothing.

**The dive kick is down + JUMP in the air**, the duel's pairing. A JUMP in
the air waited in the buffer and did nothing, so nothing is taken from it,
except in coyote time: a press just after running off a lip is still the late
jump, because that is what a thumb meant.

**THROW is the eighth input bit**, which the duel already carries and every
device already reads (`Q` / `L`, R1). On a phone it is a third button, placed
exactly as the duel's is -- up and to the left of JUMP, through the shared
safe-area helper -- and only the adventure's scene asks for it
(`TouchControls.throw_button`), so the menus have none and the duel never
draws two.

**Pick up is down, standing over the blade**, as in the duel.

Nothing that was there moved: down + SWORD still plunges, and on a one-way
floor -- a hatch -- still plunges through it, up + SWORD still parries, back +
SWORD still steps back, and the frozen clear runs of Chapter
II, the Aqueduct and the Eclipse play exactly as recorded
(`tests/unit/test_moves_input.gd` plays every pairing from both sides).

### The roll: through, where the backstep is back

The backstep survives in place, backwards, facing the blade, and a cut from
behind is the one it steps into. The roll goes **through**: while tucked, a
danger from either side that is `rollable` goes over him
(`FoeDanger.rollable`, true by default, as `evadable` is). What is rollable is
whatever is set against a standing man -- a sentinel's cut, a Bastion's
shield face and his shove. What is not: a body coming down on him (the
Caracal's claws, the King's slam -- the backstep stays their answer), and
anything in flight, which a roll passes only by being lower than it. A
sunbolt at chest height goes over the 9-px tuck as it goes over a crouch, so
the roll is how a prince closes on a Glassbearer under fire; the King's beam
is 16 px tall and reaches the tuck, so the finale is still the parry's.

So a sentinel rolled at on sight of his raise is passed: the prince comes up
behind him before the cut, and the cut goes into the air. Thrown late, into
the live cut, the window carries him through. Either way the guard's back is
there for his recovery. And the Bastion, whose front shut the two-tile
corridor in Chapter II on the owner's playtest: a roll goes under the face
and the shove and comes up behind him, and his back is open through the
whole 30-frame turn (`tests/unit/test_roll_foes.gd`). The 40 px are chosen for
both: through a guard from the gap he raises at, and up again with his back
inside a swing.

The rise is the price, and the stick may turn him in it, so a roll that came
up behind a foe can cut his back at once; without that, stick-back-and-SWORD
together read as a backstep.

**No new traversal.** The roll stops at every lip, as the backstep does
(`Player._careful()`), so it crosses no gap. It keeps the standing body's
collision shape: only the body a *foe* aims at is tucked
(`PrinceMoves.hurt_rect()`, which Game hands the foes); floors, ceilings,
spikes and water see the standing body, so a roll enters no space and passes
no hazard the proof's body does not. A one-tile slot stops it at the mouth,
still: the way through a slot is the crawl (*The crawl*, below), not the
roll. A roll under a one-tile gap would shorten every race the gates are
timed against, at 115 px/s under a closing gate. And it covers less floor a
second than a run (40 px in 33 frames), so chaining rolls shortens no race.

### The dive kick: the feet, not the blade

Where the plunge is a sword blow straight down that wounds, the kick is the
heel on a steep line forward that **never wounds**: it rocks what it reaches
and springs the prince back off it, up as a stomp springs and back the way
he came. That makes it the move that opens what a blade cannot:

| Foe | A dive kick | An unarmed sweep |
| --- | --- | --- |
| Sentinel | knocked back, reeling 42 frames (`Patrol.KICKED_TIME`): a raise is broken | the same |
| Bastion | the pavise knocked wide, from either side: `OPENED`, 54 frames, no wall and no shove, a blade from the front wounds | clangs off the shield from the front; rocks him from behind |
| Caracal | bowled into its skid, claws spent; knocked out of a pounce into a fall that ends in one | the same |
| Owl | knocked off its perch or out of its stoop into a pull-up, up and away, hittable all the way home | the same, at an owl perched on the floor |
| Eclipse | blocked: only each phase's lesson wounds him | blocked |

Never faster across than a run and as fast down as anything falls, it lands
nearer than the same jump left alone from any height, so it adds no reach.
A kick that meets stone plants him for 24 frames -- the plunge's price: with
the swing's lead it is longer than a guard's raise, so a kick that misses in
front of a guard cannot be swung out of. It holds no ledge, and it counts
toward a fatal fall as the plunge does. On crumbling stone its landing lights
the slab like any foot, and its 24 frames planted leave three to step off: a
kick that misses onto a slab is a fall.

Every registered foe is held to "the feet never wound"
(`tests/unit/test_foe_contract.gd`): the default `Foe.take_blow()` answers a
kick or a sweep with `knock()` and rings it off a foe that does not override
that, so a foe added later is kicked as a wall, never cut.

### The throw: a mirror blade, and the rule that it always comes back

THROW flings the blade level at chest height for six tiles -- half a
Glassbearer's aim, so a throw at one is a throw from inside his range -- and
the first foe it meets takes it as `Foe.Blow.THROWN` from the side it flew
in from. A sentinel is wounded; a Bastion's shield turns it and it drops at
his feet, inside his shove, and his back is wounded; a prowling Caracal is
lower than a man's chest and the blade goes over it, though a cat in the air
of a pounce is hit; the King blocks it, as he blocks everything but the
lesson. Its point going into a cracked wall opens the secret, as a swing
would: secrets are proved never-a-trap in every combination, so it opens no
route a proof has not walked. It passes sun mirrors and seals, which turn
light, not steel.

Then the prince is unarmed: no swing, no parry, no plunge, no air slash.
SWORD on the ground is the duel's sweep -- on a hatch too, which only a blade
can plunge through -- and the backstep, footwork, is still back + SWORD. Up +
SWORD is spent on nothing: a thumb reaching for the parry must not throw a
leg into a cut. In the air the press is spent on nothing as well, rather
than kept for a sweep on landing nobody aimed.

**It never soft-locks.** A blade left lying for four seconds flies back to the
hand by itself, through anything; one that is plainly lost -- in water, on
spikes, under or outside the level -- after half a second. Back at the last
checkpoint was the other remedy, and was turned down: the proof says a torch
reaches the door, not that the prince can reach the torch from where he is
now, so a drop already taken could strand him from it. Flying home needs no
proof of anything. A respawn always gives the sword back.

### Stance heights: not here

The duel's three heights are its whole game because blade meets blade at a
height: a matrix of high, mid and low. No foe in the adventure fences. Each
has one attack in one band, and the prince's answers are already read on the
stick: up for the parry, down in the air for the plunge, back for the
backstep. The one slot left, down + SWORD on the ground, would buy a low cut
with no target the swing does not already reach -- even the Caracal's 9-px
body is inside the swing's band. So there are no heights here.

### The crawl: through a gap one tile high

The owner, playing the Mirror Tower, tried to get through R5's west wall,
which comes down to one tile above the floor -- the slot the balcony
Glassbearer fires through -- and could not: the prince crouched only
standing still, and a crouch was all that fitted. Now he crawls.

**A crawl, not a roll that fits.** Down and then the stick: on hands and
knees in the crouch's 13 px, at `Tuning.CRAWL_SPEED` (22 px/s, a little over
half a walk). Of the two ways through a one-tile gap it is the one a thumb
finds -- down is where the stick already is when the prince is crouched at
the mouth, and the stick is how anything moves -- and the one that cannot
shorten anything: a roll at 115 px/s through a slot would be the fastest way
under a closing gate in the game, where a crawl at half a walk is the
slowest way anywhere. The roll keeps its rule; a slot stops it at the mouth.

**Chosen, never fallen into.** A crawl starts from a crouch or from standing
still with down held. A run or a walk with the stick drifted low -- which a
touch stick does, often -- stays upright (`PrinceCrawl.take()`). Under a
ceiling too low to stand in he stays down whatever the stick says: let go of
down halfway through and he keeps crawling, let go of everything and he
crouches there; out the far side, with room, he stands as a crouch does.

**What it costs.** The crawl is defenceless: under a one-tile ceiling no
sword comes out (the press waits in the buffer for room), no jump, no roll.
Out in the open, a crawl is the crouch's body moving, and the crouch's
answers are the crawl's.

**What can hit a crawling prince.** Whatever reaches the crouch: the body
every foe and every hazard sees is `body_rect()`, 13 px tall while he is
down. So a sunbolt at chest height goes over a crawl as it goes over a
crouch -- which is how the R5 slot is crawled under the balcony
Glassbearer's fire -- and a sentinel's cut, a cat's claws, the King's slam
and the beam all find it. Spikes in the floor of a passage are spikes; a
passage under spikes hung from its ceiling is passable, because the crouch
does not reach them, and the proof says the same (`ReachCrawl.is_passage()`).

**The proof.** `scripts/levels/reach_crawl.gd`, one call from the standing
expansion, offers the crawl flat from standing room to standing room
(*docs/level-generation.md*, "The search"). Built against every chapter, it
reaches nothing that was not already reached, shortens no race and keeps
every secret hidden (`tests/unit/test_crawl.gd`): the five one-tile cells
in the campaign are the Mirror Tower's slot, which joins two places already
joined, and four dead-end notches in Chapters II and V a crawl goes into and
backs out of.

**The pose** is `MovePoses.crawl()`, in the pose file so that whatever is
drawn on the rig crawls without a line of its own: pitched forward over the
leading hand, head low, hands reaching in turn and knees in counter-time, the sword
laid flat in the back hand along the floor -- no swing is coming, and the
pose says so.

### Playing dead: three seconds of keeping still

Hold down without moving for three seconds (`PrinceFeign.AFTER`) and the
prince lies down among the others. The guards walk past. The first to come to
him stops, bends over and prods him twice, and then walks past too; one prod to
a lie. It lasts as long as down is held.

**Down alone.** It was drawn as down + WALK, but a phone's stick says WALK only
together with a direction, so the pair cannot be made there. WALK may be held
with it and changes nothing.

**What it costs.** Three seconds is longer than any raise, so it cannot be begun
in a fight, and a cut already on its way still lands. Getting up is being seen:
under a prod it is answered with a raise, as long and as fair as any other.

**How the foes are told.** They are not. `GameReferee` gives a foe that
`is_fooled()` an empty `target_rect`, which is what a foe has when there is
nobody to fight, and a `lying_rect` until somebody has looked. The King is not
fooled. It moves the prince nowhere, so the proof has nothing to learn from it
(`tests/unit/test_play_dead.gd`).

### The assist

LONGER WARNINGS stretches foes' tells and the windows that stand between the
prince and a death, and never the prince. Nothing here adds a tell: the
roll's window and the kick's recovery are the prince's, the Bastion's
opening, the sentinel's reel and the cat's bowled skid are openings, and the
recall is not a death's window. So none of it reads `warn()`, by the rule in
`scripts/core/assist.gd`.

## Adding a state

1. Add the case to `_posture()` and write a `_my_state()` function returning
   `_pose({...})` with only the fields that matter. A pose with the sword in
   play goes in `scripts/player/sword_poses.gd` instead, as a static function
   returning just those fields, which `_posture()` passes to `_pose()`: every
   blade drawn there is a promise about a hitbox in `Player`, so those curves
   and those windows sit together. Give it a docstring that
   says what the pose is supposed to **read** as, not what the numbers are.
2. If the state needs a quantity no field expresses, add the field to
   `_pose()`'s defaults and consume it in `_rig()` or in a layer of the
   costume. Do not special-case a state inside a layer: the drawing must stay
   state-blind, or the next pose has to fight it.
3. Add a row to `prince_table()` in `scripts/ui/pose_catalogue.gd` — the
   table `tests/character_poses.gd` renders — and re-render the
   contact sheet (below). If it does not read at 1:1 in the
   inset, it does not read. A new state is in the table even without a
   row, as a default moment (`PoseCatalogue.prince()`); the row is what puts it
   on the sheet.
4. If the duel has the move too -- the roll, the dive kick and the jump are
   `MovePoses` and `Acrobatics` on both bodies -- look at it on the fighter
   (`tests/fighter_poses.gd`, below) with `--hitboxes`: there the picture is
   held to a hurtbox.

## Secondary motion

The pose is a pure function of `(state, state_time, velocity, facing)` — which
is what keeps a replay or a network peer drawing the same frames. What the
art node adds on top is not:

- **`_squash_impulse()`** is a damped ring kicked by the `landed` and `jumped`
  signals. A landing's depth is `Tuning.impact_weight(impact_speed)`, so the
  squash scales with the drop and then settles with a small overshoot instead
  of snapping back.
- **`_flash`** burns every stroke of the figure toward `Palette.paper` for
  0.14 s after a hit. It lives in the art rather than in the effects node so
  that the flash is exactly the character's own silhouette, not a rectangle
  laid over it.
- **Whether this jump flips.** One fact, kept from take-off: the jump left the
  floor at a run (`Acrobatics.FLIP_FROM`). The turn itself is then read from
  the vertical speed, not from a clock (Flips, below).
- **One pose eases into the next** over about four frames (`PoseBlend`), so
  a state change does not land the figure in its new pose in one. A hit and a
  death are left to snap: they have to read on their frame.

That is the only state this node keeps, all of it cosmetic, all of it
self-correcting within a few frames. There is no cloth lag, because there is
no cloth: nothing trails on purpose -- a line from the neck read as hair
(`StickCostume`).

## Effects

`scripts/player/player_fx.gd` draws landing dust, run scuffs, a ledge-grab
puff, the plunge's trail and hit sparks. It is driven entirely off `Player`'s
existing signals — `landed`, `grabbed_ledge`, `hurt`, `died` — plus the two
public fields `PlayerArt.blade_tip` / `blade_hot` for that trail, so it
cannot drift away from the sword it is following. A stroke's trail is the art's
own ([The strokes](#the-strokes)).

It **attaches itself**: `PlayerArt._ready()` calls `PlayerFx.attach()`, which
adds the node beside the art if it is not already there. Nothing has to be
wired into `scenes/player.tscn`, so every Player everywhere gets the effects
and the scene file stays a two-node file nobody has to merge.

Particles are a fixed-size `PackedFloat32Array` with a stride — no object per
particle, no timer, no tween, nothing allocated or freed while playing. The
node is `top_level`, so dust stays where it was kicked up instead of riding
along with the character.

## When nothing happens

Leave the prince alone and he gets bored, in steps.
`scripts/player/idle_art.gd` (`IdleArt`) is a child of the art, attached by
`PlayerArt._bind()` the way the effects are, and it does three things: keeps
a clock, lays a pose over `_idle()`, and draws a few props over the figure.

![every idle beat](idle-poses.png)

| Quiet for | What he does | How long |
| --- | --- | --- |
| 0–4 s | nothing new: the resting breath | — |
| 4 s, 8 s | a **fidget**: a glance over the shoulder, or two tugs at the waist (the sheet's SASH, from when there was one) | 1.6 s / 1.5 s |
| 12 s, then every 11 s | a **bit**, one of five, never the same twice running | 3.8–7 s |
| 8 s into each 11 s cycle | a fidget, after the longest bit has finished | as above |

The five bits:

- **Sit** — lays the sword on the floor, sits cross-legged, stretches into a
  yawn with both arms up, nods off for a moment, gets up and takes the sword.
- **Juggle** — flips the sword up and catches it, flips it higher, it glances
  off his fingers, he lunges and snatches it a hand above the floor, then
  turns to the camera: nobody saw that.
- **Swat** — a fly buzzes round his face; he swats, it darts behind his head;
  he swats backwards, it lands on top of his head (the sheet's ON HOOD); he looks up at it,
  slaps his own head, and it flies away.
- **Doze** — plants the sword and leans on the pommel; a "z" rises every
  0.8 s while he sags over it; he jolts awake, looks behind him, then at you.
- **Tap** — turns to the camera, hands on hips, taps his foot six times and
  sighs.

**Every pose is pose fields.** A bit is a table of keyframes over the same
fields as every other state, eased with smoothstep, every field a key leaves
out taken from the resting pose. So the rig draws it in whatever build and
colours the figure has: the ladder was written on the robed prince and the
stick idles through all of it without a change in `idle_art.gd`. The props —
the fly, a sword in the air or on the floor, the "z" — are drawn by `IdleArt`
in world colours (`Palette.ink`, `steel`, `paper`), because they are not part
of the figure.

**Purely a picture.** `IdleArt` reads the `Player` and never writes to it.
It runs in `_process`, which Godot runs after every physics step of a frame,
so the frame a button goes down is the frame `IdleArt.is_calm()` goes false
and the bit is dropped: no delay, no swallowed input, a press while seated
is a press while standing. Calm is narrow on purpose — state `IDLE` and every
input bit up — so every other state, the air slash, plunge and parry
included, is not calm without having to be listed.

**Small sounds**, through `GameAudio.cue` only: cloth for sitting, tugging
and swatting, a high, quiet `sword_hit` for the catch and the fumble, a
`step_walk` per tap, a soft thud for the bonk. There is no yawn: the voice
catalogue has none, and synthesising one is a separate piece of work.

**Not near a guard.** A live guard within `IdleArt.GUARD_NEAR` — 13 tiles
across, 6 up or down — or one raising, cutting or recovering anywhere, holds
the clock at zero, and one walking into range ends a bit on that frame. The
camera rests centred on a standing prince, and a 180-unit frame is at most
400 units wide on a 20:9 phone, so that box is "anywhere a guard could share
the screen with him". If the player can see a guard, so can the prince; and
a prince dozing beside one would teach that guards are harmless. Guards join
`Foe.GROUP`, every foe does, and the idle asks the tree for them and whether
one is `is_engaged()`.

**Not in the duel.** `FighterArt` overrides `_bind()`, so a duellist never
gets an `IdleArt`. That is a decision, not an accident: a duellist standing
still is in a stance, and the stance is the information. The fighter's sword
is drawn exactly where the simulation's blade rect is and the body is kept
inside the hurtbox, so a fighter who sat down or tossed his sword would be
drawn lying about both. And the two peers of an online duel would roll
different bits, since this clock is not in the snapshot.

```bash
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 3072x720 \
  --script tools/idle_poses.gd -- --out docs/idle-poses.png [--silhouette]
```

`tools/idle_poses.gd` pins one prince per cell with `IdleArt.pin()`, since a
live game reaches a given bit only after a roll and twelve quiet seconds.
`tests/unit/test_idle_art.gd` pins the ladder's timings, every button
cancelling on its own frame, every non-`IDLE` state being un-calm, the guard
radius and the raise, the duel, and that a hundred quiet seconds followed by
a run, a jump, a swing and a crouch trace the same simulation frame for frame
with the idle on as with it off. Each of those was seen to fail by breaking
the thing it guards.

## The tuning, and what changed

`scripts/core/tuning.gd` is the only place feel lives. The hard constraint on
any change is the traversal grammar:

```
Tuning.hop_tiles()            == 2
Tuning.platform_step_tiles()  == 3
Tuning.grab_tiles()           == 4
```

`tests/tuning_grammar_test.gd` pins those and must pass after every change.
Run `tests/tuning_feel_test.gd` and `tests/character_traversal_test.gd` too.

### What moved, and why

| Was | Now | Why |
| --- | --- | --- |
| `GROUND_ACCEL 520` | `900` | 0 → top speed took 10 frames. Deliberate is in the wind-up of a turn, not in a tenth of a second of nothing happening. Now 6 frames. |
| `GROUND_FRICTION 760` | `1100` | Stopping was slower than a human expects, so the character skated. It now plants. It also makes `TURN` (which runs friction × 1.4) actually stop rather than drift. |
| `AIR_ACCEL 340` | `480` | 0.26 s to steer to full speed mid-air was too slow to thread a gap you had already committed to. 0.18 s now — enough to adjust, not enough to fly. |
| `AIR_FRICTION 150` | `260` | Letting go in the air did almost nothing. Now it shortens a jump, which is a real choice. |
| `TURN_TIME 0.09` | `0.1` | Six frames. The turn pose has something to say now, and the stronger friction means those frames read as weight rather than as lag. |
| `SOFT_LAND_SPEED 190` | `265` | **The big one.** A jump from flat ground lands at exactly `JUMP_SPEED` = 252, so at 190 *every single jump* ended in a recovery lockout. Running and jumping felt like wading. Both thresholds now sit above `flat_jump_land_speed()`. |
| `HARD_LAND_SPEED 300` | `330` | Re-spaced with the above: flat jump clean, +1 tile soft, +2 tiles hard. |
| `LAND_RECOVER_TIME 0.18` | `0.12` | The hardest landing now costs 11 frames instead of 17. |
| `MAX_FALL_SPEED 330` | `360` | Headroom so terminal velocity still counts as a hard landing. |
| `APEX_THRESHOLD 36` → `52`, `APEX_GRAVITY_SCALE 0.72` → `0.62` | | The apex float was worth 0.3 px and 0.12 s — invisible. It is now worth 0.9 px and 0.17 s, so the top of the arc is somewhere you can actually aim from. Still inside the grammar: the rise goes 35.6 → 36.2 px, which is between 2 and 3 tiles either way. |
| `JUMP_CUT_MULTIPLIER 0.42` | `0.38` | A crisper short hop. |
| `CLIMB_UP_TIME 0.34` | `0.27`, `HANG_HOLD_TIME 0.08` → `0.06` | The mantle was long enough to feel like a cutscene. |
| `MAX_GRAB_FALL_SPEED 260` | `310` | Above `flat_jump_land_speed()`, so a ledge is still grabbable at the speed a jump actually falls past it. Strictly more forgiving; it can never make geometry unreachable. |
| `ATTACK_TIME 0.28` | `0.24`, `INVULNERABLE_TIME 1.1` → `0.9` | Both were long enough to notice. |
| *(none — the cut applied from frame 1)* | `MIN_JUMP_HOLD 0.1` | **For thumbs.** A one-frame tap rose 6 px, and a jump buffered before landing and released before it fired rose 2 px — a jump that did not happen. Releasing jump now cuts the rise only after six frames in the air, so the shortest jump is a ~21 px hop: over a tile, still well short of a held jump. No apex moves, so the grammar cannot. |
| *(none — a press outside IDLE/WALK/RUN was dropped)* | `ATTACK_BUFFER 0.12` | A sword press in the last frames of a fall, in a turn, in a landing or in the tail of a swing did nothing. It is now kept like a jump press and swings on the first frame it can. |
| `LADDER_SPEED 48` | `88` | **Measured 3.0 tiles/s, now 5.5** (`tests/unit/test_ladder.gd` times it in the real scene). The feel lab's seven-tile ladder took 2.3 s, longer than walking the whole lab; it now takes 1.3 s, a run's pace. |
| *(a ladder jump that re-grabbed the next frame)* | `LADDER_JUMP_SCALE 0.82`, `LADDER_REGRAB_TIME 0.3` | JUMP on a ladder always left it — for one frame. The stick is still pushed up when the thumb taps JUMP, so the next frame's free movement put the prince back on the rungs. A ladder jump now goes sideways at run speed when a direction is held and straight up off the rungs when none is, and keeps the hands off every ladder for 18 frames. The 0.82 was already the jump's height; it moved here from `player.gd`. |
| *(no fall killed)* | `FATAL_FALL_TILES 10` | **The owner's rule** (`docs/campaign.md`): a landing ten tiles or more below the apex of its fall kills. A height, not a landing speed, because speed saturates: `terminal_fall_height()` is five tiles, so every drop from five down lands at `MAX_FALL_SPEED`. Measured from the apex, so a jump's rise counts — a walk off nine tiles is survived, a jump off eight is not. Ladders, ledge grabs and the floor reset it; a plunge does not (`docs/feel.md`, *A fall of ten tiles*). Not reach: it moves no arc, and the proof prunes by the same `is_fatal_fall()` the player dies by. |
| *(a ladder caught in mid-air slid)* | — | Gravity and the air-state pass ran on top of a mid-air grab and turned it back into `FALL`, so a ladder could only be taken from the floor. `LevelReachability` has always routed through the mid-air catch; the player can now do it. |

**None of the ladder numbers is grammar.** `LevelReachability` steps between
ladder cells whatever the climb speed and offers no ladder jump, so the
ladder tuning can make a proved level quicker to climb or easier to leave and
can never make it unprovable. `tuning.gd` says so next to the numbers.

**Nothing that defines reach moved.** `GRAVITY`, `JUMP_SPEED`, `RUN_SPEED`,
`WALK_SPEED`, `BODY_WIDTH`, `BODY_HEIGHT` and `GRAB_PROBE_Y` are untouched, so
every existing level's distances are exactly as they were.

Four derived numbers were added — `flat_jump_land_speed()`,
`land_speed_after_drop()`, `impact_weight()` and `gap_tiles()`. They are
consequences, not knobs: the landing thresholds are set relative to the first,
the art and the dust both scale off `impact_weight()` so they cannot disagree
about how hard a landing was, and `gap_tiles()` is the horizontal half of the
grammar — the widest flat gap a running jump crosses, currently 3 — which is
what the feel lab's long-gap station is built to.

The fatal fall added three more, beside the one constant it chose:
`fatal_fall_height()` (160 px), `terminal_fall_height()` (80 px — five tiles,
integrated at 60 Hz, which is the argument for the rule being a height) and
`safe_jump_drop_tiles()` (7 — the deepest drop a full jump survives, against
the campaign's five-tile rule for intended drops). `is_fatal_fall()` is the
one comparison: `Player` dies by it and `LevelReachability` prunes by it.

## The feel lab

`scenes/feel_lab.tscn` + `levels/feel_lab.txt` is the A/B bench: every
canonical obstacle side by side, in the order the grammar introduces them —
open run-up, 2-tile hop, 3-tile platform step, 4-tile grab wall, 3-tile gap,
a four-tile drop, a ladder onto a terrace with a seven-tile drop off it, and a
one-way platform to hop through and fall back down through. It is registered
in `mode_registry.gd` as a bench, so it is one entry in the menu wherever the
game is being worked on — the editor, `godot --path .` — and none in an
exported build, the phone's APK included (`ModeRegistry.shows_benches()`).

Change a number in `tuning.gd`, play the lab, and you can see in one screen
which distances still work.

## Looking at it

The only honest test of this art is the pixels. Two tools:

```bash
# Every pose, one frame each, as a labelled contact sheet with 1:1 insets.
xvfb-run -a godot --path . --rendering-driver opengl3 \
  --script tests/character_poses.gd -- --out /tmp/poses/stick
python3 tests/character_contact_sheet.py docs/character-states.png \
  "stick=/tmp/poses/stick"
# A second name=directory is a second block on the sheet: a render from before
# a change beside the one after it is how a pose is judged.

# The character in the real game, in motion, against real terrain.
xvfb-run -a godot --path . --rendering-driver opengl3 \
  --script tools/screenshot.gd -- --scene res://scenes/feel_lab.tscn \
  --out /tmp/lab --shots 0.6,1.6,2.4,3.2 --hold move_right
```

`tests/character_poses.gd` exists because `tools/screenshot.gd` walks a live
scene and cannot reach `HANG`, `CLIMB_UP`, `ATTACK` or `DEAD` on demand. The
harness freezes a player into each pose in turn — re-pinning it every idle
frame, because the state machine keeps running underneath — and captures a
frame with the feet on a fixed mark, so a fixed crop lands on the character
every time.

## The duel fighter wears the same figure

The duel's `Fighter` is a different character with a different state machine,
but it is drawn by the same rig. `scripts/duel/fighter_art.gd` extends
`PlayerArt` and overrides the seven methods through which `PlayerArt` reads the
body it dresses — `_bind()`, `_has_body()`, `_body_facing()`, `_speed_share()`,
`_skip_frame()`, `_blade_in_front()`, `_show_grip()` — plus `_grounded()` and
`_posture()`. For the prince those methods read the `Player`
exactly as before; a pixel comparison of level 1 before and after the change
showed no difference anywhere on him.

![every duel state](fighter-poses.png)

What the fighter adds is one rule: **the sword is drawn where the simulation's
blade rect is.** Same height as the stance band, same reach, the front hand
moved onto its hilt in `_rig()`. The duel is decided by where that rectangle
is, so the picture of the sword *is* the rectangle, and HIGH, MID and LOW read
at a glance: the blade is drawn across its rect on a slant, point up at HIGH,
level at MID and down at the shins at LOW, and each height has a body of its
own (`FighterArt.GUARDS`), LOW the tallest with the free arm thrown back. A
duck parries nothing and draws no blade along the guard
([`duel-combat.md`](duel-combat.md#seeing-the-guard) argues all of it). When the blade is held but not up — a roll, a dive, the recovery
of a thrust that missed — it is carried on the pose's angle instead, visibly
lowered, because a fighter who missed has to be seen to be open.

The same honesty applies to the body. Each pose was checked against the
fighter's hurtbox with the overlay on, and three were changed to fit it: the
roll pitches forward rather than folding down (the head keeps its size, so a
deep fold pushed the hips through the floor); the sweep stays half upright,
because a sweeping fighter keeps its full-height hurtbox; and a downed fighter
sits back inside its small box instead of lying full length past it.

Seat two wears `Palette.water_deep` and `water_shade` in place of seat one's
two crimson steps, and a seat's colour is the whole body's: the `seat` setter
paints it after the look and again when the art binds to its fighter
(`FighterArt.wear_seat()`). The head is the player's. A duel draws the skin
they chose in the wardrobe on whichever seat they sit in, and repaints only a
head that is itself a side's colour -- the look's crimson, or no look at all
-- in the seat's. So of a look, a duel shows the head and not the body, and
no seat ever wears the other's colour (`docs/ui.md`, *Wardrobe*;
`tests/unit/test_duel_seats_distinct.gd`). The look rides the handshake
(`docs/netplay.md`, *The looks*), so the head across the strip online is the
one its player chose.

The fighter flips where the adventure's stick does and the duel has the move:
a jump at a run, the roll and the dive kick (`FighterArt._flip()` and its
roll and dive poses, through the same `Acrobatics`). The stances, the thrust
and everything else a fight is read from stay upright.

The running jump's turn is the one thing the fighter times for itself. The
prince's is read from the vertical speed, and the duel's jump is cut on every
rising frame the button is up: a tapped running jump, which is the usual one
in a fight, went from a quarter turn to four fifths of one in a single frame.
And the run was judged on every frame, so letting go of the stick in the air
stood the body up, and steering a standing jump popped it into a flip. The
owner missed the flip in the duel altogether. Now it is settled once, on the
frame the feet leave the floor at a run, and counted in simulation frames
from there (`Fighter.state_frame`): one whole turn, eased, over the time the
shortest hop is in the air (`DuelTuning.hop_frames()`, 14 frames), so a tap
comes round as it lands and a held jump is upright just past its apex. The
take-off is watched for rather than signalled, because the fighter across the
net is never seen to jump, only to be in the air; and it is read off the
uncut rise, so a rewind into the middle of a jump draws the same turn.
`tests/unit/test_duel_flip.gd` holds each of those, and was seen to fail on
four of them with the turn read from the speed.

```bash
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1536x720 \
  --script tests/fighter_poses.gd -- --out docs/fighter-poses.png [--hitboxes]
```

## The stick: the one figure

`scripts/player/stick_costume.gd` is the pose with the clothes taken off. It
strokes the joints `PlayerArt` placed -- hip, knee, foot, shoulder, elbow,
hand, the torso points -- so it is also the most honest view of a pose there
is: where a robe argued a pose through cloth, this shows the argument itself,
and a pose that reads badly reads badly here first.

- **Every stroke is cased.** A core of cloth 1.3 px wide inside 0.65 px of ink
  on each side, with round joints, so the casing closes round every bend.
  Near limbs take the lit cloth and far limbs the shade cloth.
- **The head is large on purpose**: a fifth of the height, because at 22 px a
  stick figure is a head and a gesture. It is split lit and shade down the
  world's vertical, like every plane in the game.
- **One ink eye** on the facing side tells front from back. It follows
  `face`, so a glance over the shoulder is the eye crossing the head,
  and it closes to a slit when a pose puts `glint` out -- a yawn, a hit, the
  dead.
- **Nothing trails.** No scarf, no streamer: a line from the neck read as
  hair, so the figure is the head and the body and nothing hung off them.

Its sheets are the two above: [every state](character-states.png) of the
adventure at the top of this document, and
[every duel state](fighter-poses.png). `stick-fighter-poses.png`, from when
the stick was one figure of three, is the same render as the second now.

### A look is two colours

What a player chooses in the wardrobe (`docs/ui.md`) is a **look**
(`scripts/player/character_look.gd`): the body's colour and the head's, each
a ramp of `Palette` steps and never a free colour. `CharacterLook.dress()`
puts them on a `PlayerArt`. Gameplay never sees a look: the body, its hitbox,
its tuning, its reach and the netplay snapshot are the same whatever is
drawn. The renderers here dress the *default* look and never read the saved
wardrobe, so a contact sheet does not depend on what someone last chose.

### The costume layer

The stick is a **costume** (`scripts/player/costume.gd`) and not a second
`PlayerArt`, and the reason outlived the figures it was built for. `PlayerArt`
does three jobs: it turns a state into a pose (`_posture()`), the pose into a
rig of points (`_rig()`), and draws on the rig. Everything that makes a pose
*read* -- the lean, the stride, the arm angles, the sword's arc, the squash of
a landing -- lives in the first two, and only the third differs between one
figure and another. A fork would have drifted from the first new pose on; a
`FighterArt` per figure would have doubled it again. So a costume draws the
figure's layers, in `PlayerArt`'s order, and nothing else:

| Hook | When | The stick draws |
| --- | --- | --- |
| `draw_back()` | behind the limbs, first in every frame | nothing; the base class counts the frame here |
| `draw_leg()` | once per leg, the far one first | hip to knee to foot, and a toe |
| `draw_arm()` | the far arm behind the body, the near one over it | shoulder to elbow to hand, bent at `PlayerArt._elbow()` |
| `draw_body()` | over the legs and the far arm | the spine through the rig's torso points, and the neck |
| `draw_head()` | over everything | the head and its eye |

`PlayerArt` draws nothing of the figure itself: with no costume it has
nothing to fall back on, so a null one is the stick. The sword, the ledge
grip and the contact shadow belong to no costume and are `PlayerArt`'s: the
duel's sword is drawn along the rect the simulation parries with, and
nothing may move that.

The consequence that matters: **a pose added to `player_art.gd`,
`sword_poses.gd` or `move_poses.gd` is every figure's, with no change to a
costume.** `tests/unit/test_figure_poses.gd` draws every `Player.State` and
every `Fighter.State` on every figure in `CharacterLook.FIGURES`, reading
both from the code, so a new state -- or a second figure -- is covered the
day it exists. It fails on a shape Godot cannot triangulate and on one that
leaves the box a 22 px figure can occupy, and it counts frames, so a headless
run that drew nothing does not pass.

### Flips

A body of lines turns over as well as it stands, so the stick does what a
robe could not (`scripts/player/acrobatics.gd`):

| Move | Flourish | Timing |
| --- | --- | --- |
| a running jump (`FLIP_FROM`, 70% of run speed, at take-off) | a front flip, tucked | from the vertical speed: take-off upright, done `FLIP_DONE` of the way from rising to falling at jump speed, so upright before any landing a jump can make, and faster on a cut jump. The duel's fighter counts frames instead (*The duel fighter wears the same figure*, above): its jump is cut frame by frame, and the speed jumps with it |
| the backstep | a backflip | over `BACKFLIP_TIME`, inside the backstep |
| the dive kick | a front flip into the heel-first kick | over `KICK_FLIP_TIME` |
| the air slash | one turn, the blade sweeping round with the body | over `ATTACK_TIME` |
| the roll | one front turn | over the tuck (`Tuning.ROLL_TUCK`), so a roll reads as a roll and not as a lean |

Each is a layer over the state's own pose, not a new pose: the backstep still
leans away and the kick still leads with the heel, and the body only turns
about the waist while it happens -- one pose field, `spin`, applied once in
`PlayerArt._rig()` (`Acrobatics.turn()`), with the knees drawn to the chest and
the feet up under the hips most at the half turn and not at all at either end.
The blade turns with the hand that holds it. Nothing of play moves: the
hitbox, the timings, the grab probe and the sword's reach are the same with or
without a flip. The duel's fighter takes the three its moves share -- the
running jump, the roll and the dive kick -- and no other: a stance has to stay
readable mid-fight. It turns through the same `Acrobatics.turned()` the
prince's flourish ends in, so the tuck is one drawing. `tests/unit/test_acrobatics.gd` holds who flips, that
every flip starts and lands upright, that a running jump's is done before it
can land, that a turn keeps limbs and blade whole, and that only a running
jump flips.

## History: the robed figures

The game was first drawn with a **hooded prince** -- a pale cowl with a dark
hole for a face, a floor-length robe, a sash, a dark cloak streaming behind --
and then a **heroine** on the same skeleton: dark hair and a lit face, a
belted knee-length tunic, a braid that swung as a pendulum and two ribbons
from the belt. A player chose between them in the wardrobe, with a robe, a
sash, a hair and a skin colour. The stick arrived as a third figure, became
the default on the owner's call, and when the adventure and the duel were
brought onto one set of moves it became the only one. A 3D figure was tried
in between and taken out again.

![the prince and the heroine through every pose](heroine-poses.png)

These three sheets are **records**. Nothing can render them again:

| Sheet | What it shows |
| --- | --- |
| `heroine-poses.png` | both robed figures through the adventure's pose table |
| `heroine-fighter-poses.png` | the heroine in every duel state, with the hurtbox overlay |
| `heroine-idle-poses.png` | the idle ladder on the heroine |

`--figure heroine` is still accepted by `tests/character_poses.gd`,
`tests/fighter_poses.gd` and `tools/idle_poses.gd`, and it draws the stick:
an id that names no figure falls back to the default, in a renderer, in a
saved wardrobe and in a handshake from an older build alike
(`CharacterLook.take_ids()`; `tests/unit/test_wardrobe_save.gd` holds it for
`heroine`).

Their drawing went with them: the cloak, robe, sash and hood helpers in
`PlayerArt`, the cloth fields every pose set for them (`hem_*`, `cloak_*`,
`hood_tilt`, `twist`), the lag that pushed the cloth about, and the cloak and
sash colours a seat and a look used to set. What is left, so that nobody
takes it for something the game draws:

- **The costume layer** (above) was built so that the heroine would not be a
  second `PlayerArt`. It is why the stick was a file and not a fork, and it
  is where another figure would go.
- **`figure` in a look.** `CharacterLook` still has the field, with one
  option, because a saved wardrobe and the netplay handshake carry it. The
  handshake's list of tags is append-only (`LOOK_TAGS`,
  `scripts/net/protocol.gd`), so `accent` and `hair` keep their places in it
  and nothing sends them.
- **Names.** `prince_table()`, `prince_moves.gd`, `PRINCE` on the foes'
  sheets and "the prince" in this document mean the adventure's character,
  whatever he is drawn as. `cloth` and `cloth_dark` are the stick's lit and
  shade colours. Comments on some poses still describe the body's attitude
  by a hood or a hem; the labels SASH and ON HOOD on the idle sheet are of
  that kind.

## The sentinel

He has two cuts and uses them by turns. The first comes down from over his helm, as it
always did. For the second he draws the sabre out level behind him, low, and brings it up
across the chest. The raise is as long, the eye burns and the star runs up the blade on the
same frames, the rect is the same and so are the answers: only `PatrolArt` asks which it is
(`Patrol.cuts_across()`). Every guard drawn on his rig has both, in the worlds too.

The guards on the terraces are drawn by `scripts/entities/patrol_art.gd`, a
rig of the same kind as the prince's — a pose dictionary from
`(state, state_time)`, a rig, state-blind drawing helpers — and built to be his
opposite at every point the eye uses at this size: near-black where he is mid
red, a mass where he is a line -- a dome helm with a gold spike over his bare
round head, pauldrons and a knee-length coat where he has no width at all --
and a curved sabre on the shoulder where his blade hangs low. (It was drawn
against the hooded prince, cowl for helm and robe for coat; the opposition
holds better against a stick.) The sun-facing edge of the coat, helm, pauldrons and helm-cloth carries a
one-pixel rim, so a dark figure does not vanish into the ink of an arch.

![every sentinel state, with the prince for scale](enemy-poses.png)

What the guard *does* changed with it, deliberately and narrowly. It used to
hurt on contact, which made it a moving spike: nothing to read and nothing to
fence with. Now it is harmless to touch and dangerous in one state only:

| State | Frames | What it is for |
| --- | --- | --- |
| `WINDUP` | 27 | the telegraph — sabre cocked overhead, eye slit burning white, a star of light up the blade, a cloth cue |
| `STRIKE` | 9 | the only frames `Patrol.strike_rect()` is non-empty |
| `RECOVER` | 33 | point on the floor, bent over: the opening |

The raise starts when the prince is `ENGAGE_GAP` in front of the guard, which
is already inside the prince's own sword reach, and his sword is live six
frames into a swing. So a player who acts on the raise wins the exchange, and
a hit during it staggers the guard out of its cut; a player who backs off one
tile is out of `REACH`. `tests/unit/test_patrol.gd` pins those relationships
against `Tuning`, so a retune of the prince cannot quietly make guards unfair.
The stomp is unchanged. A guard that dies kneels, topples and flickers out
over 1.3 s while its sabre spins away; it is neither dangerous nor hittable
from the killing blow on.

```bash
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 \
  --script tools/enemy_poses.gd -- --out docs/enemy-poses.png [--silhouette]
```

`--silhouette` paints every figure black: the two-tone check from
`docs/art-direction.md`, and the quickest way to see that the guard and the
prince are different shapes.

## Tests

```bash
godot --headless --path . --script tests/tuning_grammar_test.gd     # the grammar
godot --headless --path . --script tests/tuning_feel_test.gd        # the feel relationships
godot --headless --path . --script tests/character_traversal_test.gd # the lab, played
```

The traversal test drives the real `Player` through the real feel lab with a
deliberately stupid bot — hold right, jump at a wall, jump at a gap, climb what
cannot be jumped, mantle a ledge — and asserts every station is cleared. It
runs in real time (the engine steps physics at wall-clock 60 Hz), so give it
about a minute. If a station needs more cleverness than that bot has, the
station is too fiddly to be canonical.

The duel's moves have five GUT suites of their own, each seen to go red when
the rule it holds was broken on purpose: `tests/unit/test_moves_input.gd`
(where each press lands, and that the drop-through, the late jump, the plunge,
the parry and the backstep did not move), `tests/unit/test_roll.gd` (its
numbers, the lip, the slot, the window), `tests/unit/test_roll_foes.gd` (the
sentinel and the corridor Bastion, played), `tests/unit/test_dive_kick.gd`
(its reach, its price, each foe's answer to the feet) and
`tests/unit/test_sword_throw.gd` (the throw, the pickup, the recall, the
respawn, and the bestiary). `tests/unit/test_touch_controls.gd` holds the
THROW button to the duel's place.
