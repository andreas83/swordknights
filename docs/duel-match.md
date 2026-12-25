# The duel match: a tug-of-war

The match layer turns two fighters into a Nidhogg match: a strip of zones, an
initiative that decides which way the world scrolls, respawns, and two gates.
The specification is [`duel-spec.md`](duel-spec.md) §3. How a single exchange
of blades resolves is [`duel-combat.md`](duel-combat.md).

![Three frames of a demo match](duel-match.png)

*Rendered with `tools/screenshot.gd` from `scenes/duel_match.tscn --demo`, on
the real fighter, in the prince's figure (`scripts/duel/fighter_art.gd`). The demo's
kills are scripted so a screenshot at a given second is always the same one.
Rings are respawn timers, the track at the top is zone and initiative.*

## The pieces

| File | Owns |
|---|---|
| `scripts/duel/match.gd` (`DuelMatch`) | initiative, scroll, respawn timers, win condition, snapshot, checksum |
| `scripts/duel/match_sim.gd` (`DuelSim`) | the surface the network session drives; the match implements it |
| `scripts/duel/match_placement.gd` (`MatchPlacement`) | where a fighter is put: ahead of the leader, on a mark, in the window, onto a bench |
| `scripts/duel/match_seat.gd` (`DuelSeat`) | the **only** place that touches a fighter |
| `scripts/duel/match_ledger.gd` (`MatchLedger`) | what the scene has been told, against what the history holds; presentation only |
| `scripts/duel/zones.gd` (`ZoneStrip`) | the zones as data, and every collision question |
| `scripts/duel/zones_view.gd` | streams the zones' drawn layers near the camera, dressed and lit |
| `scripts/duel/gore.gd` (`GoreField`) | decals and the death spurt, presentation only |
| `scripts/duel/match_camera.gd`, `match_framing.gd` | where the view is, and how close it stands; presentation |
| `scripts/duel/match_hud.gd`, `match_gate.gd` | presentation |
| `scripts/ui/duel_select.gd`, `duel_choice.gd` | the menu's second step: one keyboard, VS CPU or online, and the strip, remembered |
| `scripts/duel/duel_brain.gd` (`DuelBrain`) | the computer opponent: one input byte a frame from a `DuelView` |
| `scripts/duel/duel_read.gd` (`DuelRead`) | what the brain makes of the other fighter: where, how long helpless, which heights are open |
| `scripts/duel/duel_view.gd`, `duel_eyes.gd`, `duel_cpu.gd` | what it may see, how late, and the order that keeps it honest |
| `scripts/duel/duel_feet.gd` (`DuelFeet`) | where its jumps land: the moat, the pit, the benches, the beat, the tide and the stone |
| `scripts/duel/match_cpu.gd`, `scenes/duel_match_cpu.tscn` | Duel vs CPU: the match with seat two's byte from the computer |
| `scripts/duel/duel_strips.gd` (`DuelStrips`) | the strips by name: the catalogue, RANDOM, the page's captions |
| `scripts/duel/strip_hazards.gd` (`StripHazards`) | blades, floods and crumbling stone: their rules, as functions of the frame and the stones |
| `scripts/duel/match_rope.gd` (`MatchRope`) | what the rope does to two bodies: respawns and where they land, the dragging window, the edges |
| `scripts/duel/match_slow.gd` (`MatchSlow`) | which kills are slowed, and which frames the match is held for |
| `scripts/duel/match_glide.gd` (`MatchGlide`) | draws the fighters between the frames a slowed match plays |
| `scripts/duel/late_thrust.gd` (`LateThrust`) | draws a thrust an online guest heard of too late |
| `scripts/duel/duel_death.gd`, `duel_deaths.gd` | how a fighter goes down, by what killed them |
| `scripts/duel/slow_sound.gd` (`SlowSound`) | slow motion's sound, in and out |
| `scripts/duel/match_floor.gd` (`MatchFloor`) | the strip as colliding stone, on a layer of the match's own, and the stones a round has dropped |
| `scripts/duel/match_ground.gd` (`MatchGround`) | the strip with its unfallen stone, as a fighter's world |
| `scripts/duel/hazard_view.gd` (`HazardView`) | the hazards drawn and heard; presentation |
| `levels/duel_zones.txt`, `levels/zone_0*.txt` | the Tug of War: a manifest and five zones |
| `levels/strip_*.txt` and their zones | the other four strips (*The strips*, below) |

## One frame

`DuelMatch.step(bits_a, bits_b)` is one frame, and the frame is a function of
nothing but the match's state and those two input bytes. That is the promise
the round duel made and the network session relies on: a client replays the
host's frames and compares checksums. `docs/netplay.md` explains what it buys.

Inside the frame, in this order: both inputs applied, both fighters simulated,
then `DuelSeat.referee()` — blade against blade through `DuelCombat.resolve()`,
then each body against the ground's hazards (spikes, water, falling out of the
world). Blades go first, so a fighter cut down over the spikes is credited to
the blade. The fighter resolves its own frame and nothing else; refereeing two
of them is the match's job.

The real fighter moves with `move_and_collide()`, so it needs ground in the
physics space. The match builds that itself, once per match: a hidden tilemap
of every solid and one-way cell of the whole strip (`_build_ground()`). The
view's tilemap is streamed and only draws — its collision is off — because a
streamed floor is one two peers could hold differently.

## Simulation and presentation

The line is drawn on purpose, and tests hold it.

**Simulation** — in `write_state()` and the checksum: the frame, phase,
initiative, zone index, winner, kill counts, phase time, both respawn timers,
the scroll, and both fighters' state. Initiative computed separately on each
peer is initiative that eventually disagrees, and the disagreement is a match
where one screen scrolls and the other does not.

**Presentation** — never in the snapshot: gore, the camera, the HUD. A
presentation field inside the snapshot is as bad as a simulation field outside
it; it would make a blood spot something two peers could diverge over.
`tests/match_gore_test.gd` proves gore never touches state.

**Geometry is never streamed.** `ZoneStrip` answers every collision question for
every zone from the level text, always, and the physics a fighter moves against
is the match's own ground layer, built whole. Only the *drawing* is streamed —
each zone's tile layers, dressed and lit — three zones around the view plus
wherever a fighter stands or is about to respawn. A simulation whose
answers depended on what had finished loading would be one two peers could
disagree about.

## The snapshot is the bandwidth

`snapshot_bytes()` is `HEADER_BYTES` (60) plus two fighter blocks. The four
time-and-distance values in the header are doubles, not floats: they are
compared against thresholds, and rounding a threshold comparison to 32 bits
moves a transition by a whole frame. Ahead of them are the series (each seat's
rounds and the rounds that win, a byte each; *The series* below) and the two
trailing-edge counters (`held`, *Passed* below) as 16-bit frame counts. They
grew the header from 44 bytes, which is one reason the protocol is version 4.
The slow motion's eight (the frame it began on, the frames held; *Slow motion*
below) made it 60, and version 8.

The checksum quantises every float to 1/256 before hashing, so noise in the
last bit cannot fire it. The real fighter supplies its own share
(`Fighter.checksum_into()`), because its 100-byte state mixes doubles and
int32s and only it knows which bytes are which. A fighter that does not hash
itself — the placeholder — is read back as a run of float64s, so its state must
be a whole number of them; `build()` refuses one that is neither.

## Initiative and the window

The spec's `LeaderState`, kept to its names. A match opens `NEUTRAL`; nothing
scrolls until someone has died. **Every death hands the initiative to the other
fighter**, whatever did the killing: a fall onto spikes is credited to the
opponent. A death reported twice scores once.

**A double kill hands it to nobody.** When both fighters fall on one frame (two
thrusts at different heights, or a cut and a fall together), the initiative
stays where it was, and stays `NEUTRAL` if nobody had it. The deaths of a frame
are collected while the referee runs and settled once it is done
(`_settle_initiative`). That state lives only inside the step, so there is
nothing new in the snapshot. Before, each death was settled as it happened, in
the order `DuelCombat` applies kills, which is seat two's death first. So every
double kill left **seat two** leading, whoever had been, and seat two then came
back on its start mark. In a window two zones from the middle, that was a jump
of about a thousand pixels, decided by seat order. A leader's corpse no longer
drags the window either.

The playable window is one zone wide and **slides continuously**. The leader
drags it, and it only ever moves in the leader's goal direction. That one-way
ratchet *is* "the screen opens only in the leader's direction": running the
wrong way walks you into the trailing wall instead of scrolling the world back.
Because the window slides rather than snapping zone to zone, crossing a seam is
not an event anywhere in the code, and there is nothing at a seam to stutter.

## Respawn

### Seeing it

The owner found the respawn unclear: the only sign was a ring the size of a
coin in the bottom corner, and then a fighter appeared from nothing a screen
and a half ahead. Now it is shown where it happens (`RespawnBeacon`,
`MatchHud._draw_respawns()`):

- **A column of light** in the seat's colour stands on the spot for the whole
  of the wait, filling from the floor as `RESPAWN_DELAY` runs out, with the
  countdown ring at the chest. The spot is `DuelMatch.respawn_plan()`, the
  match's own, so the column cannot stand somewhere the fighter will not. It is
  drawn additively and over the foreground arcades: drawn plainly it was a dull
  slab, and behind a pillar it was hidden.
- **When the spot is off the screen**, the ring moves to the screen's edge
  nearest it with an arrow pointing out at it; and a living fighter out of the
  view keeps an arrow and a dot of their colour at the edge. Since the respawn
  came into the window (*The rules*, below) both are the exception: the ring
  is at the edge only until the frame has stood back for the spot, and the dot
  is for a fighter who has gone on further than the camera follows. Both are
  measured against the whole screen: the first cut measured against the column
  the words are set in and drew an arrow beside a fighter in plain view. And
  on screen means the body is, half its width inside the edge. It used to mean
  inside the ring's own twelve-unit inset, and the camera holds two fighters a
  whole view apart with six pixels beside each, so each stood in plain view
  with a dot stamped over them.
- **The arrival** flares the column and runs a ring along the floor. No word says
  it, as none says the death two seconds before (`docs/ui.md`, *No word for a kill*).

All of it reads the match and writes nothing; the flare is started by the
`fighter_respawned` event, which a rewinding client does not re-fire.
`tests/unit/test_respawn_marks.gd` holds the column on the plan's spot, the
wiring, the flare without a word, the edge pointer, and no pointer at a fighter
the view holds at its edge.

### The rules

From the spec, with its numbers:

- `RESPAWN_DELAY` — 2.0 s.
- **Ahead of the leader**, in the leader's direction of travel, facing the
  leader, **and where the screen can show it**. This is the build's, not the
  spec's; see *Where a fighter comes back* below.
- Only on **open ground**: `FLAT_RUN` cells of unbroken floor either side and
  `HEADROOM` clear rows above, so the leader can always jump over or roll past
  the respawned fighter. That keeps the pacifist line open: a leader is never
  forced to fight.
- At the final zone the respawn goes in front of the gate, with a standoff
  (`GATE_STANDOFF`). The gate's lintel in `zone_01.txt` sits high for exactly
  this reason: the leader has to be able to go over the top.
- **After a double kill** there is no living leader to be ahead of. Both come
  back in the window as it stands, as far either side of its middle as the
  start marks are from theirs (`MatchPlacement.in_window`). The leader is on
  the side away from its gate. The other fighter stands between the leader and
  that gate, facing it, as after any respawn. The rule is the same for either
  seat, and in neutral it is the start marks themselves. All plans for a frame
  are made before anyone is placed, so which seat comes first in the loop
  changes nothing. `tests/unit/test_duel_fair_rope.gd` plays a double kill in
  neutral, with seat one leading and with seat two leading, each with either
  seat on the left. It was seen to fail with the deaths settled one by one.

### Where a fighter comes back

The spec says a screen and a half ahead of the leader, 720 px, and the build
had that. The window is one screen wide and the camera did not leave it, so
every respawn was out of sight. The owner found it unclear, was given the
column of light and the arrow at the edge, played it again and said what the
arrow pointed at: the respawn is outside the visible area. A player came back
at the stick of a fighter they could not see, on strips with blades and water
on them.

So it is Nidhogg's own rule now -- back at the edge of the screen, in the
runner's way -- and the distances follow from the window instead of being
chosen (`MatchPlacement.ahead_of()`):

- **`RESPAWN_LEAD`, 233 px**: the leading wall of a window dragged to its
  anchor, `SCREEN_WIDTH × WINDOW_ANCHOR − WINDOW_WALL`. The spot is the open
  ground furthest ahead of the leader that is no further than this.
- **`RESPAWN_NEAREST`, 96 px**: and no nearer than this, which is out of a
  thrust's reach three times over and most of a second's run, so neither
  arrives on the other's blade.
- **`RESPAWN_REACH`, 466 px**: where the window ahead holds no open ground, a
  moat or a flooded court being most of it, the spot is the nearest open
  ground beyond. On no strip is that further than the distance between the
  window's own walls, a spread the camera already has to hold, and it is the
  one case the camera reaches past the window for (*The camera*, below).

They are design-screen constants, as the spec's was: a phone and a desktop
agree about where a fighter comes back. How often each case happens, for
every leader position at 4 px in both directions that is not pinned in front
of a gate (`tests/unit/test_duel_strips.gd` prints it and holds every strip to
the two limits):

| Strip | In the window | Just beyond it | Furthest |
| --- | --- | --- | --- |
| Tug of War | 889 | 134 | 332 px |
| Clockwork Well | 668 | 355 | 396 px |
| Floodgates | 668 | 355 | 460 px |
| Aqueduct | 677 | 346 | 460 px |
| Rooftops | 937 | 86 | 396 px |

**What it changes in play.** A fighter 233 px ahead is in the runner's way
sooner than one 720 px ahead, and a kill buys less empty floor: a round is
more exchanges and less running. The suites on the same seeds, a screen and a
half ahead and then in the window:

| | 720 px | In the window |
| --- | --- | --- |
| against the closing bot, 10 seeds a level | EASY won 5, MEDIUM 10, HARD 10 | 5, 9, 10 |
| the computer's deaths in those rounds | 23 | 30 |
| computer against computer on the Tug of War | 39 deaths, the longest round 3,096 frames | 59 deaths, 3,520 frames |
| HARD against HARD, the longest round on the Well, the Floodgates, the Aqueduct, the Rooftops | 16,402, 6,208, 5,237, 2,828 | 4,009, 3,856, 2,061, 4,806 |

Every suite's bound held without being moved. The scripted-strategy tables
under *The computer opponent* were measured with the old distance and have
not been measured again.

It is simulation, so it is a protocol version: a build either side of it
steps the same inputs into two matches (`docs/netplay.md`, *Versions*).

### Passed

A defender the runner has got past used to be dragged along by the trailing
edge for the rest of the run, with nothing to do. At EASY the fighter who drew
first blood won 11 matches in 12, and 10 matches in 12 had a single kill. Now
a living fighter **held against the trailing edge for `PASSED_HOLD` frames (60,
a second)** is put back ahead of the runner. The match uses the respawn's own
placement: ahead of the runner where the screen shows it, on open ground,
facing the runner, with its own sword. It is the comeback Nidhogg gives the fighter left behind.

- It is not a death. Nobody scores, the initiative does not move, and no blood
  is shed. The scene hears a `respawned` event marked `passed`.
- It happens only while fighting, only to the fighter who is not leading, and
  only to a spot ahead of the runner. Near the gate the spot is pinned in front
  of it, and a spot behind the runner would only be the trailing edge again.
- A chaser who keeps up never touches the edge and is never moved. Only being
  left behind is.
- The count is `held`, one per seat, in the snapshot and the checksum. Both
  peers re-place on the same frame, and a rewind into the middle of a count
  re-places exactly where the first pass did.

`tests/unit/test_duel_fair_rope.gd` holds all of this, and was seen to fail
with the re-placing switched off and with the count left out of the snapshot.

## The series

**A duel is a best of three.** Reaching a gate wins a *round*, and the first
seat to `SERIES_WINS` (2) rounds wins the duel. The owner approved this, and it
is the same on one keyboard, against the computer and online.

It lives inside the simulation, not around it:

- `series` (each seat's rounds) and `series_wins` are in the snapshot header
  and the checksum. A gate reached adds the round to the score on that frame.
- After the beat the crowd takes the winner away (`CONSUMED_TIME`, the beat a
  match always ended on), `_advance_phase()` either ends the duel (`MATCH_OVER`,
  `match_over`, as before) or starts the next round (`_start_round()`). The next
  round is on the same strip, both fighters on their marks, nobody leading, the
  window in the middle zone, the crumbling stone whole again, and a countdown.
  The frame runs on, because it is the clock the hazards and the network count
  by, and so do the kills. The ledger tells the scene `round_started`, then the
  initiative and the zone, once each, like every other beat. The scene opens
  the round on a plate in the band over the countdown -- ROUND n, or FINAL
  ROUND at one gate each, the score, and how the LOW guard and the duck are
  held on this screen's controls (`MatchHud.announce_round()`); round one gets
  the same plate from the scene itself, since no round starts a match.
- Online, that is all there is to it. The client steps into the next round
  with the host on the same frame, from the same state. There is no rematch
  handshake, and nothing to agree that is not already in a snapshot. The
  rule is the same for both seats; nothing about a round depends on who is
  seat A.
- A rematch, after the duel is won, is a new series (`reset_match()`).
- The beat between rounds is 2.4 s, then the 1.25 s countdown. That is long
  enough that no death from the round before is still inside the window the
  ledger checks deaths against (two seconds), so a new round never makes the
  ledger take back blood that was really shed.

**The plate.** During the beat between rounds the band shows who took the round
and the score, cut into the rule under it, with the gate under that: `ONE TAKES
THE ROUND`, `ONE 1 - 0 TWO`. At the end it shows who won the duel and the final
score, with what to press: `YOU WIN THE DUEL`, `YOU 2 - 1 CPU`. The score is
read from the match's `series`, so a client shows the host's, and the HUD keeps
no count of its own (`MatchHud`, THE SERIES). This replaced the per-session
tally the fairness work first put on the plate: one score, not two. Nothing is
saved.

**What the measurements mean.** The suites that count matches against the
computer (`tests/cpu_support.gd`) count **rounds**. `bout()` asks the match for
one round unless told otherwise, and every win rate and frame limit in this
document is per round. `tests/unit/test_duel_series.gd` plays series to the
end for either seat, and checks that the score survives a snapshot. It replays
the turn from one round into the next byte for byte. It was seen to fail with
every gate ending the duel, and with the score left out of the snapshot.
`tests/unit/test_match_hud_series.gd` holds the plate's words to the match's
score.

## The zones

One screen each, one set piece each, and the stake rises toward either end
(`levels/duel_zones.txt` lists them):

| Zone | | Set piece | Stake |
| --- | --- | --- | --- |
| 3 | the Mirror Court | flat floor wall to wall, a low gallery in the middle | none: the start |
| 2, 4 | the Cistern Court | a spike pit three tiles wide, a stepping stone over it | a hazard with help |
| 1, 5 | the Gates | the arch, the crowd, and a moat of open water one jump out | a hazard with none, at dusk |

**The moat is two tiles, not three.** The duel fighter has no ledge grab, so
any gap is a hazard, and its running jump carries about 42 px. Over a
three-tile (48 px) moat exactly one press frame gets across; over two tiles a
run gets across if jump is pressed anywhere in a window of about eight frames
(16 px), and walking in still kills. `tests/match_fighter_test.gd` runs at the
moat from both gates and holds the window to at least four frames, and fails
with a three-tile moat. The pyramid of steps that stood there before came out
to make room, which raised the gate zones' open ground from 14 to 18 of 30
columns; the strip is 86 of 150, a little over half.

A respawn's zone is streamed in when its timer **starts**, not when the fighter
appears, so the only stream not triggered by travel has two seconds' warning.

## The strips

The Tug of War is one strip of five. The others are each a place, an hour and
one rule that changes how a Nidhogg duel is fought on it, not only how it
looks. The duel page chooses among them, with RANDOM; online, the host's choice
is the match's (*The handshake*, in [`netplay.md`](netplay.md)).

![Every strip mid-fight, at 320 and 440 units](duel-strips.png)

*Rendered with `tools/screenshot.gd` from `scenes/duel_match.tscn --demo-cpu
--strip=<id>`: two MEDIUM computers fighting it out, at 1280 × 720 (320 units)
and 1760 × 720 (440 units).*

| Strip | Hour | The rule | What it does to a duel |
| --- | --- | --- | --- |
| **The Tug of War** (`tug`) | afternoon, dusk at the gates | a spike pit with a stone, a moat | the original |
| **The Clockwork Well** (`well`) | night, by torchlight | scythes swing through the lane at head height on the beat; spike slots rise on the off-beat | a scythe kills a standing fighter and passes over a ducking or rolling one; the room plays heights too, and a fighter who reads the beat makes the other stand where it is about to cut |
| **The Floodgates** (`floodgates`) | golden hour | the sunken courts flood two tiles deep and drain, on a twenty-second tide | the floor moves the fight: a court is the short way and the place to fight while dry, and a trap when the sluices gush; the middle and gates flood together, the long cisterns on the other half of the cycle |
| **The Crumbling Aqueduct** (`aqueduct`) | sunset | a slab of cracked stone lights the first frame a foot finds it, shudders, drops into the channel with its neighbour, and stays down | standing still to fence on cracked stone is standing on a fuse; every fight wears its holes into the deck for the rest of the match |
| **The Rooftops** (`roofs`) | dusk | alleys between the roofs, two tiles across with nothing at the bottom; chimneys; a plank over the widest gap | an edge under every exchange: a clash's knock-back is a step toward an alley |

### One rule for every hazard: the frame, or the snapshot

A blade and a flood are **pure functions of the match frame**
(`StripHazards.is_live()`, `surface_of()`): a scythe on phase 0 cuts on frames
100k to 100k + 15. The frame is already in the snapshot and the checksum, so
these add nothing to either, cost nothing on the wire, and a rewind or a replay
cannot get them wrong -- there is nothing to replay. It is the adventure's own
choice for its Well, made for the same reason: never the music's clock, which
drifts. The tempo is the Well's, 72 beats a minute, which at 60 Hz is exactly 50
frames a beat.

Crumbling stone is the one hazard with state, because what it remembers is
who stood on it. It is one byte a slab -- whole, burning (frames since lit), or
fallen -- in `DuelMatch.stones`, written after the fighters in the snapshot and
hashed into the checksum. Its collision is one static body per slab on a
physics layer of the match's own, switched by `collision_layer` whenever the
bytes change: the physics server reads the layer on the next query, so a slab
that fell on frame N is gone for frame N + 1's move, and a snapshot from before
puts it back. The layer is the match's own so that the two matches of a
networked test, which share one physics space, never stand on each other's
stone. A loose sword lands on unfallen stone too: the fighter's world on such a
strip is `MatchGround`, the strip plus the bytes.

`move_and_slide()` is still nowhere. The bytes go through the ledger as a
presentable event (`stone`), so a slab's fall rings its dust and sound once,
and what the floor looks like is read from the state, never from the beat --
the rope's rule from "Corrected outcomes".

Measured by `tests/unit/test_duel_strip_net.gd`, a host and a client on every
strip for 720 frames, each in a physics world of its own:

| Link | Verified snapshots (each strip) | Corrections | Desyncs |
| --- | --- | --- | --- |
| clean | 359 | 301 to 304 | 0 on every strip |
| laggy (6 ± 2 frames) | 359 | 323 | 0 on every strip |
| lossy (3 ± 1, 15% of snapshots dropped) | 295 | 266 | 0 on every strip |

and each gimmick is rewound to a snapshot just before it acts -- a cut begins,
the water moves, a slab falls -- and replayed for 120 to 200 frames with every
byte of every frame equal. With the stones left out of the snapshot the
Aqueduct desynced 94 times on the clean link and its replay parted on all 160
frames; the test was seen to fail so. Two matches in one physics space are not
two devices: built in one space, as `tests/match_net_test.gd` builds the Tug of
War's, the Aqueduct's laggy run parted by 1.2e-4 px beside a slab -- the
engine's float noise, across a 1/256 quantum, from the other match's ground
and slabs overlapping its own -- which in separate spaces it never does.

### Told before it kills

Every hazard is told at least **27 frames** ahead -- the adventure's one
telegraph, `Patrol.WINDUP_TIME` -- or is static and obvious:

| Hazard | Tell | Lethal |
| --- | --- | --- |
| scythe | drawn back three ratchet notches over 27 frames, the edge glinting, three ticks | 16 frames, through the lane |
| spike slot | tips rattling at the grille for 27 frames | 30 frames up |
| flood | the sluices gush for 90 frames; the tide mark is always on the walls | water deeper than 6 px over the feet, 28 frames after it starts to climb |
| crumbling stone | an ink crack across the cap, always; lit, it shudders and sheds grit for 36 frames | the fall |
| alley, moat, pit | static | always |

No hazard reads the LONGER WARNINGS assist, unlike the campaign's: two phones
with different settings would step different matches. `HazardView` draws them
in steel for blades and spikes and teal for water, in `MatchDusk.LIT` so no hour
dims a tell, and keys its sounds on the frame, each frame heard at most once
however often a client steps it.

### Fair under the respawn rules

`ZoneStrip.is_open_ground()` refuses any column within `FLAT_RUN +
HAZARD_CLEARANCE` (four) columns of a cell a blade or a basin can ever take,
from the top of the headroom to two rows under the floor; crumbling stone is not
solid rock, so the flat run refuses it anyway. Whatever the clock says when a
fighter comes back, nothing on the beat reaches them, and
`tests/unit/test_duel_strips.gd` checks every spot a respawn can be put on every
strip against a whole flood cycle. Each strip keeps the Tug of War's other
rules: five 30-column zones, mirror symmetry cell for cell and beat for beat,
the gates mirrored with their high lintels, both start marks on open ground,
eight columns of open ground in every zone (the strips have 8 to 14; the Tug of
War 16 to 18), and a respawn found for every position. No run of cracked stone
is wider than two slabs and no alley wider than two tiles, so the strip can be
worn to jumps but never cut. The window, the initiative and the camera are
untouched: a strip is only geometry and hazards.

### The computer opponent on the strips

`DuelFeet` predicts on the frame it is predicting (`look()` gives it the view's
frame and stones): a jump whose arc crosses a slot while it is up, or lands
in a lane about to be cut or a basin about to flood, is unsafe like one into the
moat. Walking, a cell ahead is a gap while a blade or the water will be in it as
the body passes, so the feet stop at its lip and wait for the beat, or take the
stones. A basin is not entered if it floods within 150 frames. The slabs are on
the feet's grid as the view saw them, and a burning one is not a place to put a
foot. Before any fencing, the brain asks whether where it stands is about to
kill it (`DuelBrain._mind_the_ground`): it ducks under a scythe if a duck is
enough, and otherwise goes to the nearer safe footing (`DuelFeet.refuge()`).
A wall too tall to hop from a standstill -- a chimney -- is backed off from for a
run-up. The blunder knob does not reach any of it.

Computer against computer, each level against itself, as the suite plays it
(two seeds a level, a six-minute limit): deaths to the ground of all deaths,
and the longest match in frames. Every match finished.

| Strip | EASY | MEDIUM | HARD |
| --- | --- | --- | --- |
| Clockwork Well | 0 of 4; 1,706 | 0 of 17; 4,823 | 0 of 17; 4,009 |
| Floodgates | 0 of 4; 1,297 | 1 of 15; 3,342 | 1 of 21; 3,856 |
| Aqueduct | 0 of 2; 939 | 1 of 9; 1,862 | 1 of 6; 2,061 |
| Rooftops | 0 of 4; 1,506 | 0 of 17; 4,631 | 0 of 28; 4,806 |

Measured again with the respawn in the window (*Where a fighter comes back*),
one round a match; before it the same seeds gave HARD rounds of 16,402 frames
on the Well and 6,208 on the Floodgates. And before that, after the fairness
work. Two loops it
exposed were fixed on the way, both in the feet and the fetch rather than the
rules. Two HARD computers closing over the Floodgates' court both let go of the
stick mid-jump and drowned on one frame; with a double kill no longer handing
seat two the rope, they did it again every round. And two EASY computers stood
either side of a hole their double kill had worn in the Aqueduct, each waiting
for the other to cross, for six minutes.

Eight seeds a level on the Well, measured while tuning: every match finished;
EASY died to the ground 0 times in 16 deaths, MEDIUM 3 in 93, HARD 1 in 26.

`tests/unit/test_duel_strip_cpu.gd` holds every pairing on every strip to an end
inside six minutes, HARD to one hazard death in twenty and every level to one in
eight. The evenly matched pairs are the long ones -- MEDIUM on the Well, HARD
on the Rooftops, eighty seconds each -- where the rope goes back and forth. A
screen and a half ahead they ran to three and a half minutes and more, because
a runner home waits for the beat and the chaser catches up while it does.

### Open

- **Judged on renders, not on a phone.** The Well at night is the darkest
  strip; its blades, torches and fighters are lifted out of the dark
  (`MatchDusk.LIT`), but whether the slots' tell reads at arm's length on a
  phone wants a phone.
- **The computer survives the strips; it does not use them.** It waits for
  the beat, keeps off a filling court and steps off a burning slab, but never
  times a thrust to a scythe, lures anyone onto cracked stone or holds the
  stones against a runner while the tide is in. A person who learns the
  strip will out-think it there.
- **The Tug of War's own netplay test still builds both peers in one physics
  space.** It passes, and the stones that showed the cross-talk are not on
  it; moving it to a world per peer, as the strips' test does, is a one-line
  change worth making.
- **No LONGER WARNINGS in a duel.** The assist stretches the campaign's tells;
  a duel's are frames both phones must agree on, so it does not reach them.
- **A strip is five zones.** The catalogue and the rules allow three to five;
  every strip uses five, and a shorter strip -- a faster match -- is untried.

## The camera

`MatchCamera` puts the view where the simulation's window is; how close it
stands is `MatchFraming`, a pure model it feeds the fighters and the clock.
Neither touches the match: the camera reads `scroll`, the fighters and the
respawn timers, and nothing it holds is in the snapshot, so DUEL VS CPU and the
online duel use it unchanged and two peers may frame one frame differently.

**The frame is fixed.** It breathed for a while -- in toward the adventure's
scale as the two closed, out as they parted -- and the owner played it and
found the zoom annoying: in a duel the two close and part every few seconds,
and a frame that keeps changing size under a read is noise however smoothly
it eases. So the scale is now the far level below, always, and the close
level equals it (`MatchFraming.close_level()`). The only zoom left is the one
the mode cannot do without: when the two stand further apart than the far
level shows, the frame steps out as far as it must to keep both, and back when
they close, with the hysteresis and cooldown below so a chase does not pump
it. What the levels were while it breathed:

| | Level | At 1080 px tall | Fighter on screen |
| --- | --- | --- | --- |
| far | `round(height × 0.125 / 22)`, a fighter an eighth of the screen | 6 px/texel, 320 × 180 world px at 320 units | 12.2% |
| close | was `floor(stretch × 1.5)`, the adventure's 1.5x; now the far level | 6 px/texel | 12.2% |

Other screens: 1170 px tall is 7 to 9 (the adventure there is a fractional
9.75, and the duel stays at 9); 1440 is 8 to 12; a 720 px desktop is 4 to 6.

*Raised by the owner.* The levels were 4 to 6 at 1080 px -- the far level
the old fixed framing, a fighter 8.5% of the screen, and the close level the
adventure's 1:1. Once the adventure went to 1.5x the owner asked for the duel
larger too: the far level is now what the close level was, and the close
level is the adventure's 1.5x. The price is that the far level no longer holds
a whole zone across (320 to 440 px of a 480 px window): with the two at
opposite walls the frame drops below it, a whole level at a time, to the
closest level that holds both -- the hard ceiling below was always there for
narrow screens, and now it is what every screen falls back on.

**The curve.** A step function of the distance between the two, with a gap
between its up and down edges: the frame goes out a level when the pair no
longer fits it with `SIDE` (40 px: a thrust's reach and a step of warning) in
front of each, and comes in a level when they fit the closer one with `SIDE` +
`HYSTERESIS` (88 px) each. In world pixels between the two:

| Screen (1080 px tall) | 9 px/texel (adventure's 1.5x) | 8 px/texel | 7 px/texel | 6 px/texel (far) |
| --- | --- | --- | --- | --- |
| 320 units, 16:9 | in at ≤ 37, out at > 133 | in at ≤ 64, out at > 160 | in at ≤ 98, out at > 194 | out at > 240 |
| 400 units, 20:9 phone | in at ≤ 90, out at > 186 | in at ≤ 124, out at > 220 | in at ≤ 166, out at > 262 | out at > 320 |
| 440 units, 22:9 | in at ≤ 117, out at > 213 | in at ≤ 154, out at > 250 | in at ≤ 201, out at > 297 | out at > 360 |

Past the far level's "out" the frame keeps both on screen at a level below it
(the hard ceiling). Fencing distance -- within a lunge and a step, under about
120 px -- is framed at 8 or 9.
Vertically the frame also wants their jump's height (24 px) above the higher
head, which only the gallery and the ladders ever ask for.

**No pumping**, three ways: a level is entered only with `HYSTERESIS` (48 px,
more than a lunge) more room than it is left at; only after the pair has fitted
it for `DWELL` (0.6 s) without a break, which is longer than a jump; and never
within `COOLDOWN` (1.2 s) of stepping out. Twenty seconds of lunging across the
line move it at most once (`tests/unit/test_match_framing.gd`).

**Never fights a kill or a read.** On a death the frame holds for `KILL_HOLD`
(0.8 s), at the scale the kill happened and with the body's spot kept in it,
before it stands back. A step in is a 0.6 s ease, centred between the two.

**The texel grid.** At rest the scale is a whole level and the position is
snapped to the screen's pixel grid, so every texel is one size. Between levels
the scale eases (smoothstep; 0.6 s calm, 0.3 s when someone is running for the
edge), and only those frames are fractional: in motion, for a fraction of a
second, a texel n or n+1 pixels wide reads as the zoom moving. A fractional
scale at rest is the shimmer `docs/feel.md` rules out; one that moves and lands
is a camera move. Judged on frames rendered mid-ease at 320 and 440 units.

**Both fighters, always.** The closest level at which every living fighter in
the window fits with `EDGE` (6 px) to spare is a ceiling nothing overrides —
not the hysteresis, the hold or an ease, which is capped by the exact fit
frame by frame — and the camera's glide is clamped so it cannot lag a fighter
out. A 16:9 desktop is narrower than a zone at the far level, so there the
floor drops a whole level below it rather than lose one. Close framing is
allowed only while both are alive and inside the window.

**A fighter comes back on screen.** At the spec's 720 px a respawn was outside
the window and outside any framing that keeps a fighter readable: the frame
stood at the far level and leaned toward the spot, and the fighter was on
screen no sooner than the frame they walked into the window. Now the spot is
in the window or just beyond it (*Where a fighter comes back*, above), and the
camera treats it as a subject before anyone stands on it:

- **It stands back for the spot.** Once the kill's hold is over, the spot a
  fallen fighter will come back on (`DuelMatch.respawn_plan()`) is fitted as a
  fighter would be, eased, so the wait ends with the column of light in the
  frame. It is a wish and not the hard rule, so it never cuts. Left out, the
  arrival itself was the cut: the scale dropped by a third to a half on the
  frame a fighter came back beyond the window.
- **It reaches past the window for it.** The view's centre is clamped to the
  window, which is how a respawn ahead was never in it. The clamp widens to
  hold an awaited spot, and a fighter the view has, with `SIDE` beside them:
  at the hard `EDGE` the column of light stood half off the screen.
- **It keeps what it has.** A fighter the view has had -- back inside the
  window, or come back within `RESPAWN_REACH` of the leader -- stays a subject
  when they step out through the window's open leading edge, until they are
  further from the leader than `RESPAWN_REACH`. Letting go is one-way: they
  are taken up again only inside the window. Past that a fighter has run on
  ahead, and the HUD's arrow at the edge says where.
- **And it comes back in.** Alone again -- the other out of reach, or down --
  the frame steps back in to the far level a level at a time, on the same
  dwell as any step in. It used not to: the dwell was cleared on every frame
  the two were not together, so a frame that had stood out stayed out until
  they met.

`tests/unit/test_match_camera.gd` plays matches at four screen sizes and
checks every frame, and brings a fighter back on every strip: in the window,
and 316 and 460 px ahead where the window holds no ground.

## Slow motion

A kill that decides something is slowed: thirty-six frames of which twelve are
played, at a quarter speed and then at half. `MatchSlow` has the rule and the
argument.

**Which kills.** One in the last zone at either end, where whoever falls, the
round turns on it; and one with a thrown sword, anywhere. Never a hazard's,
never a double kill, and never two within four seconds. A disarm and a kick
are too common to stop for.

**Held, not scaled.** On a held frame the whole match stands still: fighters,
timers, the window, and the blades and floods, which go by `DuelMatch.clock`
(frames played) and not by `frame` (the network's count). A press on a held
frame is kept for the next one played, and the computer decides on played
frames only. So a slowed fight is the fight it would have been, byte for byte:
`tests/unit/test_duel_slow.gd` plays the same bouts both ways and compares
every frame.

**Drawn between.** The camera, the blood and the sound run on at full rate, and
`MatchGlide` draws each figure on its way between two played frames, or it
would step fifteen times a second. A flying sword is drawn the same way, by its
own two places, and a dying fighter's pose is taken between frames.

**Heard.** `SlowSound` rings it in and out (`slow_in`, `slow_out`), once each,
whatever a correction does to the frame it began on.

## How they go down

Every death was one backwards topple. Now what did it can be read off the body
(`DuelDeath`, one cause and one pose each; `DuelDeaths` says which):

| What killed them | What the body does |
| --- | --- |
| HIGH | two more steps with no head, then the knees, then the face; with the blood turned down, hands to the throat |
| MID | hangs folded over the blade, slides off it, down on the face; if the top half went, the legs stand there, knock at the knees and go over |
| LOW | two hops on the leg that is left |
| a pound | lies there; everything jumps once |
| a thrown sword | goes with it: onto the wall and hung there, or onto the back with the sword upright in them |
| spikes | bent over the points, twitching; down with them, and up again on the next beat |
| a scythe | once right round |
| water | floats, and rises with the flood |

The pose is a function of the fighter's own frame count, so a corrected match
shows the right moment of the right death. The body is drawn where the death
puts it (`FighterArt.lay_out`), over a corpse that has not moved.

**The thrown sword is a rule.** A pinned body needs a sword in it, and drawing
one while the real one lay at their feet made two. So the sword that kills goes
on (`DuelBlade.carry`): to a wall within seven tiles, else 22 px, and never over
a gap in the floor. It is picked up there, and pulling it out of a pinned body
sits the body down. Protocol 9.

## Gore

Two bounded lists per zone, not a render target: pools and streaks
(`GoreField.MAX_MARKS`, 48) and droplet stains (`MAX_DROPS`, 384). Five zones
at the bound are well under a hundred kilobytes and no VRAM, against tens of
megabytes for a render target on a phone. The lists survive a zone being
streamed out and back because they are not in the tilemap. Bounded apart, a
busy zone sheds its oldest droplets and keeps its pools.

**A kill reads as a kill.** The first version threw six splats and laid one
pool, and on a phone it read as a smudge. A kill is now:

- **a spurt** — three pulses of droplets out of the wound, 12, 8 and 5, eight
  frames apart and each weaker, thrown the way the blow travelled and up, two
  a pulse spattering back. Each flies a real arc against the tiles and lands
  on a floor or platform, or sticks to a wall and runs down it; one that
  reaches water is gone. A hazard has no blow and throws up and to both sides;
- **a streak** along the floor from under the body in the blow's direction,
  as far as the floor runs flat;
- **a pool** that spreads for a second and a half, wet — the glint on its
  sunward side — for four seconds, then dries from the rim inward over six,
  and stays dark for the rest of the match. The streak dries with it.

All in the blood ramp (`Palette.blood`, `BLOOD_DRIED`, `BLOOD_WET`; see
docs/art-direction.md, "The fifth accent: blood"), hard-edged, droplets and
their stains as whole-pixel rects on the texel grid; no gradient, no glow.
Every mark is two tones: a first-pulse drop has the glint on its sunward
pixel, a wall hit is a fresh blob over a dried run, a floor's spray is both.
The blow's direction is read in the step from where the killer stood and
carried only in the event (`death_recorded`'s fourth argument); no step reads
it back.

**As much as the player asked for** (`Gore`, `docs/ui.md`, *Settings*). The
above is STANDARD. BRUTAL, the default, pumps five times instead of three, 47
droplets to 25, each a pixel thicker in the air and on the stone, with the pool
and the streak half as big again; the bounds are the same. OFF spills nothing.
`tests/unit/test_gore_setting.gd` holds all three.

**What comes off follows the blow** (`DuelRemains`, BRUTAL only). HIGH takes
the head, MID an arm or everything above the belt, LOW a leg; a pound on a
fighter who is down takes the head. A thrown sword and a hazard take nothing.
The referee's kill says the stance it was made at, `MatchLedger.mark_heights()`
writes it onto the death, and `death_recorded` carries it, so a death the host
takes back gives the leg back. The piece's whole flight is worked out at the
blow (`scripts/world/severed.gd`) and drawn at its age, as the droplets are:
none of it is in the snapshot. A zone's floor keeps the pieces for the match,
twenty-four at most. `tests/unit/test_severed.gd` holds it.

**Blood is blood, for both seats.** Seat two used to bleed teal. Teal is
water's, and a teal pool beside a gate zone's water read as a puddle, not a
death; who died is already said by the body in the seat's cloth and by the
respawn ring in its colour; and an accent that means "someone died here" should not also
mean "which seat". The HUD's seat colours are now its own (`MatchHud.seat_colours`)
rather than borrowed from the blood.

**Lit like the stone.** The zones' stone is drawn by an unshaded shader and
never takes the dusk's multiply; the field joins `MatchDusk.LIT`, so a kill in
the last room is as red as one at noon instead of going out against walls the
dusk never touched.

**On the match's clock.** The spurt is not a particle system. Every droplet's
arc and landing are worked out once, at `spill()`, and drawn at "frames since
the death" against the match frame the scene passes to `tick()`. A death a
correction moves carries on at the host's age instead of spurting again; a
kill found late is shown mid-flight; `wipe()` takes a retracted kill's
droplets out of the air as well as off the floor. The field redraws every
frame only while a death is younger than its spurt and its pool's drying.

The blood is fed by `death_recorded` and `death_retracted`, not by the beat
(`fighter_died`): a reconciling client paints each death once, takes back the
blood of a predicted kill the host never had, and moves a kill the correction
moved to the host's frame and place. `docs/netplay.md`, "Corrected outcomes",
has the rule and the argument for it. Shapes are seeded from the frame, the
seat, the place and the blow, so both screens show the same splatter without
it being simulation.

**Drawn over the stone.** The field sits after the zones at their z, under the
fighters and the foreground plane. It used to be at z -1, beneath the zones'
own layers, where every stain in front of a backdrop was drawn and hidden;
`tests/unit/test_duel_blood.gd` now holds the order.

## The computer opponent

**VS CPU** (`scenes/duel_match_cpu.tscn`) is the one-keyboard match with
seat two's input byte taken from the computer instead of the keyboard
(`_step()` in `scripts/duel/match_cpu.gd`; the rest of that file is names and
seeds). It is the only way to duel on one phone. The player is seat one,
crimson, on the shared actions — the stick, JUMP, SWORD and THROW on a phone,
the single-player keys or a gamepad on a desktop — and the computer wears the
wardrobe's second look, in sea-green.

### What it may know

The opponent is a `DuelBrain`, and all it is ever handed is a `DuelView`, one
per frame. It answers with one byte of `PlayerInput`, the same eight bits a
keyboard, a replay or the network produce, and the match steps it exactly as
it steps a person. It holds no match, fighter, seat or input object, so it
cannot touch a rule and cannot read the player's buttons. That is checked on
the scripts themselves, not promised (`tests/unit/test_duel_cpu_seat.gd`).

| In the view | As of |
| --- | --- |
| its own fighter | the last frame stepped |
| the other fighter, the swords out of hand, the initiative, the other's respawn timer | `reaction` frames before the frame being decided |
| the level and the fighter's numbers | always: they never change, and both are on the screen |

**The order of a frame** is `DuelCpu`'s: the computer's bits are chosen from
frames already stepped, then the frame is stepped with the player's bits —
read off the input map there, for the first time — then the frame is looked
at. `DuelEyes` keeps a copy of what each frame showed, so "acts on what it saw
N frames ago" is literally a picture N frames old; subtracting N frames of
motion from the live match would be a guess at the past made with the present
in hand. The seat test changes the player's input on one frame and holds the
computer to the same bytes for its whole reaction time, and to different ones
after it. Hand the brain the newest picture instead and the test fails: the
computer answers one frame later.

**Why its own fighter is not late.** A player knows what their own thumbs are
doing without waiting to see it, and a jump over the moat timed off a picture
of yourself a third of a second old is a suicide, not a reaction. Everything
the other player did reaches it late; nothing they are doing reaches it at all.

### How it plays

Range is most of Nidhogg. A thrust reaches a body at 27 px between the feet
(`body_width + blade_reach`) and a resting blade at 37.5 (`+ blade_rest`, 10.5
px — [`duel-combat.md`](duel-combat.md#how-far-a-blade-reaches-when-it-is-not-attacking)
says why it is not 7). Between the two — the edge — a thrust can be parried or
read but cannot kill, so the computer fences from there:

- **Guard.** It holds the height the other fighter's thrust is likeliest to
  come at, which parries, as often as its level guards. Usually that is the
  height they hold. Once one height has been most of three or more of their
  thrusts, it is that height, whatever their blade shows on the way in. The
  guard is reconsidered every 8 to 24 frames, and again the frame they step to
  the edge of reach. LOW is held standing, as down is for a person
  ([`duel-combat.md`](duel-combat.md#stance-footwork-and-the-duck)). Before
  that, the computer's LOW guard and LOW flick were ducks, which LOW kills.
- **Read.** From the edge it flicks into the other's height one frame in four.
  Four is inside the five-frame disarm window
  ([`duel-combat.md`](duel-combat.md#the-disarm-window)), so a thrust from the
  edge always meets a flick on its way in. Inside the edge it stops flicking:
  a mismatched stance there is a dead one. Backing out of reach is a WALK,
  facing them, never a run that turns its back.
- **Attack.** It picks an open line — a height the other is not holding, and
  of those the one they hold least, from a running count of their stances —
  shows it for `tell` frames, steps in and thrusts. If they moved into it
  during the tell, a `feint` takes the other open line on the thrust frame;
  without one the thrust goes where it was shown, and is parried. A thrust
  that missed, a snatch at nothing, a disarmed or downed fighter is punished
  at once, with no tell. The longer two fighters stand at the edge the likelier
  an attack, so two careful fighters do not stand there forever.
- **Throw.** At a back running away, low by preference, because a low throw
  cannot be caught and has to be jumped; at range now and then. A throw coming
  at it is ducked (down with WALK) if high, rolled under if middle and jumped
  if low, and the dodge is held until the blade is out the other side of the
  body. Empty-handed
  it snatches a high or middle throw instead, then fetches the nearest sword it
  can reach — never one in the water — and sweeps and stamps if there is none.
- **With the initiative** it runs for its gate. A respawn in its way is
  vaulted or fought. Now and then (`contest`, twice as often against a LOW
  blade, which a jump comes down inside the reach of) it fences its way
  through. Otherwise it jumps a low blade and mostly rolls under a high or
  middle one. A roll ends standing with no blade up (`roll_recover`), so it
  rolls from close enough that the roll ends a resting blade's reach past them.
  A jump comes down inside the other's reach, so once past, with them
  following, it rolls. The roll and the rise after it carry further than they
  can run in the time. Near the end of the strip it stops short of the spot in
  front of the gate where the other is about to reappear: the rule
  (`DuelMatch.respawn_plan`) and the ring counting it down are both on the
  screen.
- **Without it**, it waits on the open ground a respawn puts it on, blade up,
  and meets the runner where it stands rather than running at them (two
  fighters closing at once close faster than either can see); thrusts low at a
  roller and into the rise at the end of a roll; chases, and throws at, one who
  got past; and goes and gets one who stops coming rather than waiting for a
  runner who will not run. "Coming" means getting nearer their gate, a new
  best, not feet pointing that way. A runner shuffling back and forth against
  the trailing edge used to reset the wait with every step, and the fetch
  could take two minutes.

**The ground.** Every step goes through `DuelFeet`, which integrates the
fighter's own motion — the acceleration, gravity, jump cut and terminal speed
from `DuelTuning`, in the order `Fighter.simulate()` applies them — against the
tiles the referee kills on, and says where a jump lands. It tries a full jump
and two hops and takes the best on the first frame one lands well onto its
footing; at the lip it takes any safe one; with none it stops. A jump, roll,
thrust or throw the brain asks for is refused if it would come down in a
hazard. A thrust is refused where its half-tile drift would carry the body
into a cut or a flood before it is over. In the air, letting go of the stick is
a choice the feet check like any other: a brain that wanted no direction, in
reach and facing the other, used to let go mid-jump and drop short into a
flooded court. Two of them did it on the same frame on the Floodgates, over
and over, once a double kill stopped handing seat two the initiative. The
prediction is the grid's and the fighter's motion is the physics engine's, and
the two part at corners: a one-way platform's corner does not
reliably catch a body falling past it, so a landing counts only with three
pixels of the body over footing (`DuelFeet.FOOTHOLD`). The easy opponent once
drowned off a landing with six hundredths of a pixel of the moat's far lip
under it, so `tests/unit/test_duel_cpu_feet.gd` sweeps every lip in twentieths
of a pixel against an oracle that shares no code with the rule.

### The levels

`DuelBrain.PROFILES`, one dictionary per level. Every knob is one a player can
feel; none of them is how much it is allowed to know.

| | EASY | MEDIUM | HARD |
| --- | --- | --- | --- |
| reaction: frames late it sees the other | 20 | 13 | 8 |
| anticipate: how far it leads a moving fighter | 0.4 | 0.8 | 1.0 |
| tell: frames it shows a thrust's height first | 22 | 7 | 4 |
| feint: chance to switch line on the thrust | 0 | 0.15 | 0.4 |
| guard: chance to hold the height it expects | 0.3 | 0.75 | 0.9 |
| flick: chance to fish for a disarm at the edge | 0 | 0.35 | 0.5 |
| blunder: chance a thrust, vault or dodge goes wrong | 0.35 | 0.12 | 0.04 |
| aggression: attacks a second at the edge | 0.45 | 1.0 | 1.2 |
| throw: chance a second at a back running away | 0.2 | 0.5 | 0.9 |
| slop: frames late it jumps a hazard, never past the lip | 2 | 1 | 0 |
| contest: chance a runner fights a fighter in its way | 0.1 | 0.25 | 0.35 |
| lunge: px past its blade's reach it thrusts from | -2 | -1 | 1 |

MEDIUM was retuned with the fairness changes (anticipate 0.5, tell 10, guard
0.65 and flick 0.25 before). With a LOW guard that holds, a LOW-only bot no
longer wins by default, and a spammer is beaten at the edge or not at all.
MEDIUM had been losing the runs home, not the exchanges. It saw a runner 13
frames late and led them by half that, so its thrusts at a back fell short and
its vaults came late.

EASY is built to be beaten by someone who has just picked the game up: it sees
a third of a second late, shows every thrust's height for a third of a second
before it comes, guards one time in three and gets one thing in three wrong.
HARD sees in eight frames, which is quicker than a person, and is kept a fight
rather than a wall by its blunders and by the fact that it, too, cannot see a
thrust coming inside the disarm window: it guesses, as a person does.

### Seeds

All its chance comes from one `RandomNumberGenerator`, seeded in `reset()` and
drawn only inside `decide()`. The same seed and the same player inputs are the
same match, every checksum equal; a different seed is a different match
(`tests/unit/test_duel_cpu_bouts.gd`). The scene prints the level and the seed
when a match starts, takes `--seed=N` and `--cpu=easy|medium|hard` in the user
arguments, and takes the next seed for a rematch. The player's inputs are not
recorded, so a printed seed alone does not yet replay a match someone played;
see the open items.

### Measured

Headless, on the real fighter, at most three minutes a round. Every number
here is per **round** (*The series*, above), as the suites measure it.

| Against | Result |
| --- | --- |
| the closing bot of `tests/match_net_test.gd`, made to run for its gate when it leads, in the suite, 10 seeds a level | EASY won 5, MEDIUM 9, HARD 10 (5, 10, 10 with the respawn a screen and a half ahead; the thirty-seed run that gave MEDIUM 30 and HARD 29 is from before that and has not been repeated) |
| itself, in the suite, two seeds a pairing | every round finished, the longest in 3,520 frames (3,096 a screen and a half ahead); HARD beat EASY 4 times in 4 and MEDIUM 1 in 2 |
| the ground, across the suite's rounds on the Tug of War | no death in 30 against the bot, none in 59 between computers |

The suite holds HARD to eight wins in ten against the bot, EASY to losing some
and winning some, MEDIUM between them (to within one round: the bot cannot
separate two levels at its ceiling, and HARD's one loss is a first exchange),
every computer-against-computer round to an end, and hazard deaths to one in
twenty; each of those was seen to fail with the behaviour behind it broken.

**Against scripted strategies.** Ten players with one idea each
(`tests/cpu_strategies.gd`), who see the live match and press on the frame, so
each is better at its one thing than a person. One round of at most three
minutes on the Tug of War; 6 seeds a cell for EASY and MEDIUM; for HARD 24 for
the two in the air, 12 for mid, high, low and random, and 6 for the rest. Each
cell reads *strategy wins - computer wins (not finished)*.

| Strategy | EASY | MEDIUM | HARD | HARD the day before |
| --- | --- | --- | --- | --- |
| runs in, thrusts MID | 5-1 | 1-5 | 0-12 | 6-6 |
| runs in, thrusts HIGH | 6-0 | 1-5 | 0-12 | 10-2 |
| runs in, thrusts LOW | 6-0 | 1-5 | 0-11 (1) | 10-2 |
| ducks, then LOW | 4-2 | 2-3 (1) | 0-4 (2) | 9-3 |
| a random height each time | 6-0 | 5-1 | 0-12 | 11-1 |
| jumps in, thrusts LOW | 6-0 | 6-0 | 2-20 (2) | 6-6 |
| jumps in, dive kick | 3-3 | 2-4 | 0-24 | not measured |
| throws LOW from range | 6-0 | 0-6 | 0-6 | 7-5 |
| throws, then sweeps | 6-0 | 0-6 | 1-5 | 0-3 (9) |
| stands and waits | 3-3 | 0-5 (1) | 0-5 (1) | 1-3 (8) |

HARD was not hard, and an older table here that said so had been measured with
bots nobody kept. What was wrong, each found by reading the last frames of its
deaths:

- It **flicked at a runner**. The flick shows an open line three frames in four,
  which is bait for a fencer at the edge and an invitation to somebody running
  through it.
- It never **struck at one who was running in**. It does now, as they arrive.
- It **leaned on a blade**. A runner who stopped to fight kept the way home in
  its feet, and pressed against parries for seconds without a thrust. This was
  the largest single fault: with it gone the jumping bot went from 19-2 to 2-20.
- It **thrust from two pixels too near**, so that two who waited for each other
  struck on one frame and both died, dozens of times a round.
- It thrust at fighters **above, below and in the air**, where no thrust lands.
- It tried to **vault an empty hand** instead of cutting it down, and against a
  wall it never got off the ground to do it.
- It thrust itself **off ledges** (`DuelFeet.safe_to_commit`).

`tests/unit/test_duel_cpu_strategies.gd` plays two rounds of each against HARD.
The computer of the day before loses eleven of the twenty and fails it.

Each level against itself, 60 seeds: all 180 rounds finished inside three
minutes.

### The tempers

`DuelTemper` is what sort of person each level is; the knobs above are how good.

| | EASY, a coward | MEDIUM, a fencer | HARD, a show-off |
| --- | --- | --- | --- |
| somebody is down beside it | backs away | executes them six times in ten | executes them |
| they have lost their sword | thrusts | sometimes kicks them over first | kicks them over first |
| it has lost its own | fetches it | fetches it, or sweeps | sweeps |
| it is being executed | one blind press: out 5 % | sees the glint start, just: 20 % | follows it: 46 % |
| somebody runs at it | often gives ground | stands, sometimes strikes | strikes as they arrive |
| a pommel is coming off | gets it in the face | ducks four times in ten | ducks three in four |

The glint is seen through `DuelEyes` like everything else. It starts up the blade
twelve frames before the way out opens, so HARD (8 frames late) and MEDIUM (13)
can follow it and EASY (20) cannot, which is why EASY only guesses.

### Open

- **The numbers are measured against scripts, not people.** Whether EASY is
  beatable by a newcomer on a phone, and whether HARD is a fight rather than a
  wall, wants playing on a phone, as the disarm window did. The knobs are in
  one table for that.
- **A real match cannot be replayed from its seed alone** until the player's
  inputs are recorded with it.
- **Moves it does not use:** the thrust in the air, turning
  a throw aside with a thrust, and WALK except to back out of reach.
- **HARD may now be too hard.** It beats every script here, and no person has
  met it. `stop` in `DuelTemper.TEMPERS` is the first number to turn down.
- ~~**MEDIUM can stand either side of a hole** in the Aqueduct for minutes.~~ Two
  faults, both gone: a thrust refused because it would end in the hole had no
  second idea (`DuelBrain._across()`: over it, or back), and the hole where a slab
  had been was taken for a slab about to go. And each computer now has a patience
  of its own (`_patience`), so two who wait for each other do not set off on one
  frame. `tests/unit/test_duel_playback.gd` holds all three.
- ~~**A chaser never threw.**~~ Everybody runs alike, and a throw at a back began at
  36 px where a thrust ends at 25: whoever was 34 behind stayed 34 behind, sword in
  hand, to the gate. It begins where the thrust ends now. HARD beats the closing bot
  57 times in 60, and it was 51.
- **Nobody catches a runner with empty hands.** What HARD still loses, it loses so.
- **On the Rooftops equals take long.** 3 of 18 HARD rounds went past three
  minutes, fighting all the way.
- ~~**The duck on a phone is a lean.**~~ Tried on a phone: the duck works
  well, and the LOW guard was the unclear one -- a straight-down thumb drifted
  into ducks, and the two looked alike. The duel's stick now reads the push by
  its angle and LOW has a pose of its own ([`duel-combat.md`](duel-combat.md),
  *The stick* and *Seeing the guard*).
- ~~**The keyboard hint and the touch labels**~~ The round's plate says how the
  guard and the duck are held on the screen's own controls, and the stick says
  which it holds.


## Tests

- `tests/match_initiative_test.gd` — leader state, the ratchet, the window.
- `tests/match_respawn_test.gd` — every leader position on the strip at 4 px
  intervals: timer, a spot ahead and in view (the furthest open ground the
  window shows, or the nearest beyond it), facing, open ground, final zone,
  the pacifist line.
- `tests/zone_strip_test.gd` — loading, seams, spawn columns, and that no cell
  is written on a frame a fight crosses a seam.
- `tests/unit/test_zone_dressing.gd` — the zones are dressed and lit as one
  world, and none of it reaches the simulation.
- `tests/match_fighter_test.gd` — the match on the real fighter, including the
  gate moat: walking in kills, a running jump crosses.
- `tests/unit/test_duel_cpu_seat.gd` — the computer holds nothing it could
  peek through, presses only bytes a person could, and answers the player's
  input no sooner than its reaction time.
- `tests/unit/test_duel_cpu_bouts.gd` — replay from a seed, the win rates by
  level, computer against computer always finishing, and a leader who will not
  run being fetched.
- `tests/unit/test_duel_cpu_feet.gd` — every hazard crossed by the real fighter
  from a run and from a standstill, and the landing rule against an oracle.
- `tests/unit/test_duel_fair_fencing.gd` — the standing LOW guard and its
  disarm read, WALK, the duck on down + WALK, the thrust made standing, the
  roll's rise and the dive kick's reset.
- `tests/unit/test_duel_fair_rope.gd` — a double kill in every seat order, and
  the passed defender put back ahead, as snapshot state.
- `tests/unit/test_duel_series.gd` — the best of three for either seat, the
  turn between rounds replayed from a snapshot, a rematch, and one round when
  one is asked for.
- `tests/unit/test_match_hud_series.gd` — the plate's score is the match's.
- `tests/unit/test_net_fairness_version.gd` — protocol 4 and on refuse protocol 3.
- `tests/unit/test_net_jump_version.gd` — protocol 5 (the jump's forgiveness)
  and on refuse protocol 4.
- `tests/unit/test_net_respawn_version.gd` — protocol 6 (the respawn in the
  window) and on refuse protocol 5.
- `tests/unit/test_net_release_version.gd` — protocol 7 (letting go of JUMP is a
  pull) refuses protocol 6.
- `tests/unit/test_duel_jump_feel.gd` — the tap, the coyote and buffer windows
  measured on the prince and the fighter alike, the held arc unchanged, the
  feet's prediction, and the windows through a snapshot.
- `tests/unit/test_duel_stick.gd` — the phone stick's guard lanes, the duck's
  lean, a sagging run holding no down, and the adventure's stick untouched.
- `tests/unit/test_duel_guard_poses.gd` — HIGH, MID, LOW and the duck as four
  pictures: the blade's slant, LOW's height and free arm, the duck's empty
  guard, the parry's spark.
- `tests/unit/test_duel_round_beat.gd` — each round's plate, its title, and
  the guard's hint for each scene's controls.
- `tests/unit/test_duel_cpu_mode.gd` — the scene at the level the duel page
  saved, stepping both seats.
- `tests/unit/test_duel_select.gd` — the one DUEL row, the page's three ways,
  the level on its row, what is remembered and its field-by-field fallback,
  taps, and the thumb buttons.
- `tests/unit/test_match_framing.gd` — the zoom levels per screen, coming in
  and going out, the ease, no pumping, the kill hold, standing back for an
  awaited spot without a cut, coming back in alone, and a minute of running
  about without a fighter framed out.
- `tests/unit/test_match_camera.gd` — the camera on matches: every fighter in
  the window always on screen, a fighter coming back on screen in the window
  and just beyond it and kept there while they give ground, nobody coming
  back out of sight in random play, and a match framed every frame stepping
  to the same bytes as one never framed.
- `tests/unit/test_respawn_marks.gd` — the column on the plan's spot, the
  flare and the word, and the edge pointer only for what is off the screen.
- `tests/unit/test_duel_flip.gd` — the fighter's running jump turns once over
  on a tap and on a held jump, settled at take-off, the same after a rewind
  (`docs/character.md`, *Flips*).
- `tests/match_gore_test.gd` — gore never reaches state or checksum, and the
  lists are bounded.
- `tests/unit/test_duel_blood.gd` — a kill's spurt, streak and pool, the spray
  thrown the blow's way, the match's clock, a moved and a wiped death, the
  bound, and the blood drawn over the stone.
- `tests/unit/test_duel_strips.gd` — every strip: its name and hour, its shape,
  the mirror of tiles, hazards and beats, open ground in every zone, no respawn
  a blade or the water can reach, every respawn ahead one the screen can show,
  every hazard told 27 frames ahead, no slab run wider than a jump, and the
  hazards in the handshake hash.
- `tests/unit/test_duel_strip_net.gd` — every strip between two NetSessions on
  clean, laggy and lossy links with no desync; each gimmick rewound and replayed
  byte for byte; a fallen slab gone from the physics and back on a rewind.
- `tests/unit/test_duel_strip_cpu.gd` — two computers finish on every strip at
  every level, the hazard share, ducking a scythe and leaving a burning slab.
- `tests/unit/test_duel_strip_choice.gd` — the STRIP row, RANDOM, what is saved
  and its fallback, and the scene playing the strip saved.
- `tests/unit/test_net_strip_handshake.gd` — the strip on WELCOME, protocol 3 and on,
  the guest switched to the host's strip, and a guest without it refused.

## Status

**The match runs on the real fighter.** `scenes/duel_match.tscn` builds it,
and `tests/match_fighter_test.gd` plays matches on it: the seam hands over the
world and the checksum, the fighters stand on the ground, a thrust kills
through the match and moves the initiative, a hazard kills, two runs on the
same inputs agree frame by frame, and a rewind to a snapshot replays 300 frames
byte for byte. Each of those checks was seen to fail with its fix removed.

The match's own suites still run on the placeholder in `match_stub_fighter.gd`,
on purpose: they test the rope, and do not need a physics space.

All three ways on the duel page run the match — one keyboard, VS CPU and online —
and **the round duel is retired**: its
simulation, scenes, camera, HUD and art are gone, and so is the duel-only code
it needed in `scripts/player/player.gd` (guard, stagger, first-blood and its own
slide loop — the prince is the adventure's again). What its tests proved about
netplay now runs on the match: `tests/net_desync_test.gd` (a recorded host,
prediction, reconciliation, a detector that fires on a tampered snapshot and
stays quiet through loss and lag) and `tests/duel_determinism_test.gd` (two
sims agree, a snapshot round trip is exact, and a burst equals a paced run).
`tests/net_live.sh` plays the match between two processes. The tests of the
round duel's own rules and arena went with it.

Moving the paced-run check onto the real fighter found one thing the round
duel did not have: a burst and a paced run part by about 1e-4 px. It is inside
the checksum's quantum, and the test now holds it there and prints it; see
the last item in [`netplay.md`](netplay.md#not-handled-yet).

The five items that stood between the match and replacing the round duel:

1. ~~Zone width.~~ **Decided: a fighter stands 8–9% of the screen's height**
   (since raised: an eighth at the far level and the adventure's 1.5x close,
   "The frame breathes" above),
   and the strip follows from that. The camera scales by height
   (`MatchCamera.FIGHTER_SHARE`, 0.085) at a whole number of screen pixels per
   texel — 8.1% at 1080 px tall, 9.2–9.4% at 1170–1440 — and snaps to the pixel
   grid, so texels are all one size on any aspect. At that scale phones show
   506–600 px of world, so a zone is 480 px (30 tiles,
   `ZoneStrip.SCREEN_WIDTH`) and always fits across: both fighters are on
   screen at every moment, as the mode needs. On narrower screens — a 16:9
   720p device, a 4:3 tablet — the camera follows the pair. The five zones were
   cut from 40 columns to 30 by removing only columns identical to their
   neighbour, chosen to keep the most open ground, so every gate, ladder,
   ledge and mark survived and the share of respawnable floor held at about
   half. The respawn lead was 1.5 × 480 = 720 px, and is the window's own 233
   now (*Where a fighter comes back*). `--framing=<px>` still frames
   a fixed width, for comparisons. **Since then the frame breathes**: this
   framing is now the far end of a zoom that comes in to the adventure's
   scale as the fighters close (see *The camera* above), because on a phone
   the owner preferred the adventure's. A zone still fits across a phone at
   the far end, which is what the strip was cut for.
2. ~~The fighter is drawn as its hitboxes.~~ **The fighter wears the
   prince's figure** (`fighter_art.gd` extends `PlayerArt`), with the sword
   drawn exactly on the simulation's blade rect. See
   [`character.md`](character.md#the-duel-fighter-wears-the-same-figure) and
   `docs/fighter-poses.png`.
3. ~~The zones are bare.~~ **The zones are dressed and lit by the level
   path** ([`world.md`](world.md#the-duels-zones)). `ZoneView` dresses the
   whole strip once with `WorldDresser`, solves a full-resolution shadow mask
   per zone with `SunShadow`, and draws each streamed zone with `Level`'s own
   layers and shader material. Presentation only: every layer has collision
   off, the strip's identity does not change, and
   `tests/unit/test_zone_dressing.gd` holds both, plus a per-zone shadow
   that matches a solve over everything to its west pixel for pixel. In a
   duel the foreground plane is drawn at 55%, and under the figures, so it never
   hides a fighter.
4. ~~The HUD is on the fallback font.~~ **The HUD is set in Alcazar**, on
   `UiFont`, `UiLayout` and `UiMarks` like every other screen
   ([`ui.md`](ui.md#duel-hud)): chrome at the top of the safe area, words for
   events under it, the result only in the reserved band, and a second, shorter
   phrasing for a 320-unit screen. `tests/ui_screens.gd` renders it as
   `match`, `match_flash` and `match_over`.
5. ~~The menu and the network session.~~ The duel page's **One keyboard** is
   the match on one keyboard, and **Online** is the match between two devices
   (`scenes/duel_match_online.tscn`, `scripts/duel/match_online.gd`): the lobby,
   transport and session of the round duel around the match's own scene, with
   touch controls and a THROW button. Phones on one Wi-Fi pair with a
   one-number code (`scripts/net/lan_code.gd`). `tests/match_net_test.gd` plays
   it between two sessions under latency, jitter and loss, and
   `tests/net_live.sh` between two processes, direct and relayed.

Task 14, the zone design, is done to the extent above: a set piece per zone and
a rising stake. Left for a designer's eye rather than a test: whether the
middle court should be flatter still, and whether the gate zones want a second
feature between the moat and the arch.
