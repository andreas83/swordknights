# Level generation

A seeded generator that chains hand-shaped beats into an ASCII level and then
*proves* the exit can be reached before handing it over.

```
godot --headless --path . --script tools/generate_level.gd -- \
  --seed 51759241 --length 150 --difficulty 0.9
```

Three files do the work, and they are layered so each one can be read on its
own:

| File | Responsibility |
|---|---|
| `scripts/levels/grammar.gd` | the segment vocabulary and the ASCII stamps |
| `scripts/levels/generator.gd` | chaining, entity placement, retries, rendering |
| `scripts/levels/reachability.gd` | the solvability proof |

Plus `tools/generate_level.gd` (CLI), `scenes/generated_game.tscn` with
`scripts/levels/generated_game.gd` (the Endless mode), and the `level_*`
suites in `tests/`.

## The one rule everything else follows

Level geometry is **derived from the jump arc, not chosen**. Three vertical
distances make up the whole design language:

| Rise | Cleared by | Comes from |
|---|---|---|
| 2 tiles | a plain hop | `Tuning.hop_tiles()` |
| 3 tiles | a one-way platform used as a step | `Tuning.platform_step_tiles()` |
| 4 tiles | a ledge grab | `Tuning.grab_tiles()` |

`LevelGrammar.hop_rise()`, `step_rise()` and `grab_rise()` are thin wrappers
over those helpers and nothing in the generator writes 2, 3 or 4 by hand.
Retune the character and the grammar moves with it: a slower `JUMP_SPEED`
turns today's hop into tomorrow's platform step, and the segments stamp
themselves one tile taller or shorter without anyone editing them.

Horizontal distance works the same way. `LevelGrammar.max_gap_tiles()` is the
widest chasm a running jump crosses, and it is derived, not guessed — see
[The 60 Hz detail](#the-60-hz-detail) for why it is integrated frame by frame
rather than solved in closed form.

## The grammar

A **segment** is a parameterised ASCII stamp modelled on one of level 01's
beats. Every segment declares:

- `entry` and `exit` height, in tiles above the lowest ground the generator
  emits;
- `width`, in columns;
- `difficulty`, its intrinsic hardness on the same 0..1 scale the caller asks
  for;
- `params`, everything the stamp needs, resolved up front.

| Segment | Rise | Difficulty | What it is |
|---|---|---|---|
| `terrace` | 0 or down | 0.00 | flat ground, optionally stepping down — the connective tissue, and the grammar's only descent |
| `relic_alcove` | 0 | 0.15 | a pedestal a hop high with a relic on it and a backdrop niche behind |
| `cistern` | 0 | 0.20 | a pit with a ladder out of it: a safe failure that teaches climbing |
| `gap` | 0 | 0.30 | a bottomless chasm to jump |
| `platform_stair` | +3 per step | 0.35 | a one-way platform floating a hop above the ground, then a step up to the next level |
| `guard_post` | 0 | 0.45 | a wide ledge with a patrolling guard |
| `spike_pit` | 0 | 0.55 | a narrow notch with spikes at the bottom |
| `water_basin` | 0 | 0.65 | a brim-full basin — no lip to scramble onto |
| `grab_wall` | +4 | 0.75 | a vertical face exactly `grab_rise()` tall |

### The campaign's beats

Endless builds with four more, asked for with `full` (`--full` on the command
line). Without it the generator is what it always was, cell for cell, which is
what `test_reach_guard_rail.gd` pins.

| Segment | Difficulty | What it is |
|---|---|---|
| `tired_deck` | 0.40 | one or two runs of crumbling stone over a chasm, a two-wide pier between |
| `gatehouse` | 0.50 | a plate on a pedestal, and a gate under a wall one row too tall to grab from it; from 0.6 the gate holds for a time instead of latching |
| `bastion_post` | 0.65 | a Bastion, with room to be shoved into |
| `cat_run` | 0.75 | a Caracal, on ground wide enough for her pounce |

- **One family of mechanism a ruin**, crumbling stone or gates, drawn per
  seed (`LevelGenerator.FAMILIES`). It is the campaign's rule for a chapter,
  and every wire can double what the proof searches while the player waits.
- **More foes the deeper it is**, because the Bastion's and the Caracal's beats
  come into reach as the dial climbs: about two foes in the first ruin and six
  in the sixth. With the guard alone, ruin six held no more than ruin one.
- **Two proofs are taken small.** Each deck is audited by `CrumbleAudit` as a
  level of its own, because a run changes no cell outside its deck. A secret is
  audited with the wires at rest, because its room is a pocket off one floor.
  Asked of the whole ruin, the two took up to sixteen seconds.

`tests/unit/test_full_ruins.gd` holds all of this.

### Why chaining cannot leave a seam

Two properties do it, and neither depends on the generator being careful:

1. The next segment's `entry` *is* the previous segment's `exit`. The chainer
   carries one `height` variable and never invents one.
2. Every segment fills its own ground — `_ground()` writes solid from the
   segment's surface row all the way down to the bedrock, for every column it
   owns. Nothing is left to a neighbour, so adjacent segments at the same
   height are indistinguishable from one terrace and adjacent segments at
   different heights meet as a clean vertical face.

There are no overhangs anywhere in the grammar: the terrain is a heightfield
with pits carved into it. That is what makes headroom automatic — the only
thing that is ever above walkable ground is sky or a one-way platform.

### Adding a segment

Five steps, all in `scripts/levels/grammar.gd`:

1. **Add it to `templates()`** with an `id`, a `difficulty` and an `ascent`
   hint. The hint is for the chainer's weighting, not a promise.
2. **Teach `fits(id, entry)` about it** if it needs headroom. This is
   consulted *before* any random draw, so the rng stream never depends on
   which candidates were rejected — which is what keeps seeds stable when you
   add a segment that does not apply everywhere.
3. **Add a branch to `instantiate()`** that resolves `width`, `exit` and
   `params`. Every random choice the segment makes happens here and nowhere
   else. Use `_pick(rng, lo, hi, difficulty)` so the parameter widens with
   difficulty, and derive distances from `hop_rise()` / `step_rise()` /
   `grab_rise()` / `gap_limit(difficulty)` rather than from literals.
4. **Add a `_stamp_<id>()`** and wire it into `stamp()`. It receives the
   resolved spec and no rng at all, so a stamp is replayable and testable on
   its own. Return entity anchors — `{kind, cell}` for `relic`, `patrol` or
   `torch` — and let `_torch_marks()` handle torches, because it re-checks
   that the cell it was given is empty with ground under it.
5. **Run the suites.** `level_solvability_test.gd` will tell you immediately
   if the new segment is sometimes impassable: it shows up as a jump in the
   retry rate, not as a mysterious failure.

Keep landing zones at least two columns wide. A jump holding a direction
travels about 24 px horizontally before the feet come back down, so a
one-column perch is routinely overshot — the verifier is right to refuse it,
and the segment will simply never be chosen.

### Difficulty

Difficulty does three things, and `tests/level_difficulty_test.gd` pins each:

- **Gates the vocabulary.** A segment harder than `difficulty +
  DIFFICULTY_TOLERANCE` never appears. At 0.1 there are no grab walls and no
  water; at 0.95 there are plenty of both.
- **Widens parameters.** `_pick()` biases toward the wide end, and
  `gap_limit()` only opens up to the full `max_gap_tiles()` at 0.85 and above.
- **Sets entity budgets.** More guards, more relics.

It also ramps across the level: the effective difficulty runs from 55% of the
request at the spawn to 100% at the exit, so a level opens on a terrace and
earns its ledge-grab wall rather than starting with one.

## The reachability proof

`LevelReachability.verify(level)` returns `{ok, reason, explored, ...}`. It is
the reason a generated level can be trusted, so it is worth being precise
about what it does and does not claim.

### It is a simulation, not a heuristic

Nothing in it hardcodes a jump height or a gap width. It steps the same
arithmetic `scripts/player/player.gd` steps, at the same fixed 60 Hz:

- the two-phase gravity of `_apply_gravity()`, reduced near the apex;
- the `move_toward()` ground and air control of `_free_movement()`;
- per-axis collision against the tile grid, sliding along walls the way
  `move_and_slide()` does;
- the one-way platform layer — ignored going up, landed on coming down, and
  switched off entirely during the 0.25 s drop-through window;
- `PrinceHands.grab_ledge()` step for step, including the hand probe position, the
  "solid tile with nothing solid on top" test, the hang-rect clearance check
  and the stand-rect check that decides whether the mantle has room to finish.

Because it is a simulation, the reach envelope is an *output*, not an input.
`LevelReachability.measure_reach()` asks the simulation directly — it builds
synthetic probes and reports what they clear:

| Probe | Isolates | Result |
|---|---|---|
| a one-way platform `n` tiles up | the plain hop (a platform is not solid, so it cannot be grabbed) | `hop` |
| a solid wall `n` tiles tall | the ledge grab | `grab` |
| two terraces `n` columns apart | the running jump | `gap` |

`tests/level_envelope_test.gd` asserts those measurements equal
`Tuning.hop_tiles()`, `Tuning.grab_tiles()` and
`LevelGrammar.max_gap_tiles()`. That is the link that makes the whole thing
tamper-evident: change a tuning constant and either the measured envelope
follows or the suite fails.

### The search

States are `(cell, mode)` where mode is standing or on a ladder. Standing in
cell (x, y) means the body fits there — cells (x, y) and (x, y-1) free of
solid and of hazards — and something holds it up at (x, y+1).

From a standing state the search offers, per direction:

- **walk** one cell, same row (a one-tile step needs a hop, so this is flat
  only);
- **jump** at full run speed, and again from a standing start — the short arc
  is what reaches a narrow ledge the running jump sails over;
- **jump straight up** while facing that way, the only arc that grabs a wall
  you are already pressed against;
- **jump from the lip** and **walk off the edge**, when there is a drop ahead.

Plus **drop-through** when the floor is a one-way platform, and **ladder**
entry whenever the body overlaps one — including mid-arc, which is how falling
into a cistern and climbing out works.

And the **crawl** (`scripts/levels/reach_crawl.gd`): through a run of cells
too low to stand in, with the crouch's room and a floor, to a cell he can
stand in at the far end, on the same row. One call from the standing
expansion and nothing else, so the proof every level had before it is the
proof with `ReachCrawl.enabled` off, and `tests/unit/test_crawl.gd` holds
the two against each other: in every chapter the crawl reaches no cell that
was not already reached, no race is run in fewer frames, and every secrets
audit still holds. The race proof charges it by its own clock
(`ReachRace.CRAWL_TILE`, a crawl being half a walk), so a passage can only be
a slower way to somewhere.

Each arc is stepped frame by frame and records everything it proves: where it
lands, every ledge it could grab on the way down, every ladder it passes
through. An arc that touches spikes or water stops there and contributes
nothing beyond that point, because the player would be dead. So does an arc
whose landing is ten tiles or more below its apex: that landing kills
(`Tuning.FATAL_FALL_TILES`, and *The fatal fall* below), so it is not offered.

The queue is bucketed by manhattan distance to the exit — greedy best-first.
A solvable level is usually settled in a few dozen expansions (level 01 takes
31) instead of flooding the map, while an unsolvable one still explores
exhaustively and reports unreachable rather than timing out.

### It is deliberately conservative

Where the real character has an option this model does not reproduce, the edge
is simply not offered:

- coyote-time jumps after walking off a ledge;
- releasing or reversing the stick mid-arc;
- jumping off a ladder;
- wall-sliding down to a lower ledge;
- crawling off the end of a ledge, or out of a passage into a fall: the
  crawl is offered only flat, from standing room to standing room;
- leaning the last ~4 px out over a drop before jumping — the lip takeoff is
  modelled at the tile boundary, where half the body is still over solid
  ground, and the genuine overhang past that is given up;
- walking off an edge, in practice. The arc is offered, but it leaves the
  ground when the body's *centre* passes the lip, and on its first falling
  frame the body is still half over the lip and lands back on it, so it
  proves nothing. A drop is only ever proved by a jump — which, since the
  fatal fall, means a drop the proof accepts is one a full jump survives:
  seven tiles (`Tuning.safe_jump_drop_tiles()`), where a walk survives nine.

So **"verified" means "reachable even by this reduced character"**, never
"reachable if you play perfectly". Erring the other way would make the proof
worthless, which is why the right response to a generator that fails too often
is a change to the grammar, never a loosening here.

The counterweight — the thing that stops conservatism becoming uselessness —
is that `tests/level_envelope_test.gd` verifies `levels/level_01.txt`, a level
a person designed and played. A model that could not route through it would be
too strict to generate anything good.

### The fatal fall

A fall of ten tiles or more kills (`docs/feel.md`, *A fall of ten tiles*),
so `Solver._trace()` prunes a landing `Tuning.is_fatal_fall()` says kills —
the same function the player dies by, measured the same way: from the
highest point of the arc to the feet at touchdown. A ladder caught or a ledge
grabbed on the way down is still offered; those come before the landing and
the player survives them. The prune lives in the arc, which the plain search
and the masked one (`ReachSearch`) both step, so neither needed its own copy.

It changes nothing that exists. Counting pruned arcs over every flood:

| | Arcs pruned | Proof |
| --- | --- | --- |
| the Sun Terrace and every file in `levels/` | 0 | unchanged, state for state (`test_reach_guard_rail.gd`'s pins hold) |
| 400 Endless ruins, every difficulty, length 170 | 0 in all 400 | all 400 texts byte-identical to before; none fails the new proof |
| Chapter II–III stand-ins (`docs/campaign/drafts/`) | 0 | unchanged |
| Chapter IV's stand-in, the tower | 42 | the same 158 cells reached, 4 of 4 torches: falls back down the balconies, never the route |
| Chapter V's stand-in | 1 | unchanged reach, 4 of 4 torches |

**Endless never needs one, by construction.** The grammar's only descent is
a terrace's step down, at most `grab_rise()` (4), and its deepest pit is
`PIT_DEPTH` (4); both are inside the campaign's five-tile rule for intended
drops, and a full jump off five tiles falls about seven from its apex. The
generator only returns a ruin the proof routes, and the proof now refuses a
deadly landing, so a ruin that needed one could not be returned at all.
`tests/unit/test_fatal_fall.gd` builds forty ruins across the dial, proves
each and holds every beat's step down and pit depth to five.

### From somewhere other than the spawn

`verify_from(level, start, proved)` runs the same proof from any standing
cell, and treats arriving at any cell in `proved` as arriving at the door.
`Game.checkpoint_cells()` uses it to decide which torches are checkpoints
(see `docs/feel.md`): a place the player has stood is reachable by
definition, but the exit is not necessarily reachable *from* it, and a
checkpoint in a dead end would be a soft lock. Torches are proved from the
door backwards, each one only as far as the last one proved.

### Mechanisms

A level with plates and gates in it (`docs/world.md`, *Directives and
wiring*) changes in play, and a proof over its authored cells would be wrong
both ways: a gate its plate opens would read as a wall, and a trapdoor its
plate drops as floor. So each mechanism kind describes itself to a
`ReachModel` (`scripts/levels/reach_model.gd`), from its own
`static func reach(mark, model)`, in these verbs:

| Verb | Means | Example |
| --- | --- | --- |
| `switch_cells(cells, channel, off, on)` | these cells are `off` while the wire is off, `on` while it is on | a gate: SOLID, then EMPTY |
| `latch_on_stand(cells, channel)` | standing in any of these sets the wire for good | a plate that stays down |
| `latch_on_stand(cells, channel, needs)` | the same, but only while every wire in `needs` is already on | a sun-seal, opened from where its mirror is struck once the doors its beam passes are open (`scripts/levels/sun_proof.gd`) |
| `fixed_cells(cells, kind)` | these cells are `kind` in every state | a lift treated as a ladder |
| `fuse_on_stand(cells, channel)` | standing here is transient: any move may leave, nothing may wait, and the wire is on once it is left | crumbling stone |
| `resets_on_respawn(channel)` | the wire is a trap: a checkpoint respawn puts it back off | a fallen slab, whole again |

A transient stand is expanded under the mask it was reached with -- the floor
still there -- and every move off it lands under the mask with its fuse burnt,
re-checked where it arrives: a hop onto the next slab of the same run falls
through it. Waiting needs no move of its own: the jump straight up comes down
where the slab was. A torch is proved under each mask it is stood on with, as
the respawn leaves it -- traps put back -- and a model whose every wire is a
trap is proved under the authored level alone, without the flood
(`ReachModel.only_traps()`), which is what keeps Chapter III's load-time
proof at about a tenth of a second (`docs/campaign.md`, *Crumbling stone*).

The search state becomes `(cell, mode, channel mask)`, packed into one integer
— `(mask << 32) | cell key` — so a level without mechanisms has the very same
keys it always had. Before each state is expanded the tile flags are swapped
for its mask's, so every primitive above — the arcs, the grab probe, the
ladders — sees the level as that state has it without knowing mechanisms
exist. Arriving somewhere can set bits, and a stand state reached under a new
mask is checked again under it: a plate that drops the floor beneath the
prince drops him, and he arrives wherever the fall leaves him.

Four rules carry over with care:

- **The start is every wire off** — the level as authored.
- **A checkpoint is proved under every latch it can be taken with.** A
  respawn keeps what was latched (`docs/world.md`, *Restarts and respawns*),
  so `prove_checkpoints()` floods from the spawn for the masks the prince can
  be standing on each torch under (`ReachSearch.standing_masks()`) and proves
  the torch from every one of them. That is the same set as the masks he can
  respawn under because the model sets a bit only by latching. A torch the
  flood never stands on is proved with every wire off, as one in a level
  without mechanisms is.
- **A proved place counts only in the states it was proved in.**
  Reachability is transitive only between equal states: a torch proved with
  the gate shut says nothing about arriving at it with the gate open, so the
  search takes proved places as full states (`ReachSearch.states_of()`).
  Exits count under any mask.
- **A dead end is a state, not a cell.** `survey()` reports a cell stranded if
  *any* reached state of it is, and lists the states; the secret audit compares
  them state for state with the shut level.

Momentary triggers (a plate held only while stood on) are left out: a reach
hook asks `model.channel_mode()` and says nothing, because the prince cannot
stand on a plate and walk through the gate it holds.

**A held gate is a race** (`scripts/levels/reach_race.gd`). A plate on a
`hold` wire says `race_on_stand()`, and standing on it is one more move: from
there a search with the gate open, charged in frames, finds every place the
prince can reach inside 75% of the hold -- 25% slack, because a thumb on a
phone does not run perfectly -- and offers each as an arrival with the gate
shut again. The frames are the primitives' own: an arc costs the frames
`_trace` stepped it for (the solver says which frame it was on when it
offered a landing, `arc_frame`), a grab adds its hang and mantle, a tile at a
run is `Tuning.RUN_SPEED`'s, and a standing start loses what
`Tuning.GROUND_ACCEL` takes to reach a run. The clock starts as the last foot
leaves the plate, which is when the bus starts the hold, and the gate is
already up by then -- he can wait on the plate for it. A race sets no bit, so
the checkpoint argument above still holds. `ReachRace.measure(level)` reports
every race against its hold, which is how Chapter II's holds were set
(`docs/campaign.md`); `tests/unit/test_reach_race.gd` proves a race with room,
refuses one with 10% slack, and checks that a hop costs the frames of its arc.

**Levels without mechanisms are proved exactly as before.** The masked search
is separate code (`scripts/levels/reach_search.gd`), reached only through a
non-empty model. `tests/unit/test_reach_guard_rail.gd` checks that nothing
shipping or generated takes it, pins the Sun Terrace's proof and four Endless
ruins to numbers taken before the framework existed, and checks that the
masked flood agrees with the plain one where nothing changes.
`tests/unit/test_reach_mechanisms.gd` proves the toys: a gate passable only
through its plate, a trapdoor plate that drops the prince, a torch that is a
checkpoint only because the gate stays open behind it, one that is not
because the bridge past it can already be down, and a stone plate on a mason's
mark that opens its gate only on a latched wire.

### Retries

`LevelGenerator.build()` verifies every candidate. A rejected one is retried
under a fresh sub-seed from `LevelGenerator.sub_seed(seed, attempt)`, a hash
of the original — so a retry is exactly as reproducible as a first attempt,
and all `MAX_ATTEMPTS` sub-seeds for a seed are distinct, so no attempt is
wasted regenerating a candidate that was already rejected. After 24 attempts
it pushes an error and returns `null` rather than a broken level.

In practice the retry path is cold: across the 240 seeds in
`level_solvability_test.gd`, every one verified on the first attempt. That is
the grammar and the verifier agreeing, and the suite fails if more than a
quarter of seeds ever need a retry.

### Secrets

`audit_secrets(level)` is the proof that a secret room (`docs/world.md`) is a
gift and not a hazard. It plays every subset of opened secrets (up to
`MAX_SUBSETS_FOR`, then each alone and all together), because a player can be
anywhere in that lattice, and checks four things:

| Clause | Means | How |
| --- | --- | --- |
| never required | with every seal shut, the exit is reachable | `verify()` on `with_secrets({})` — false walls are shut too: the hypothesis is a player who never noticed one |
| actually secret | with every seal shut, no room can be entered | each room cell touches only its room, its seal or stone; the search moves a body that collides per axis, so a walled room is as unreachable as a flood would say, at none of the cost |
| findable | with its seal open, each room has a cell to stand in | the survey's reached set |
| never a trap | opening secrets adds no dead end | `survey()` on each subset; any stranded cell must have been reachable and stranded already with every seal shut |

`survey(level)` is the flood the last clause needs. "Every reachable state can
still reach the door" is a question about all states at once, so it floods
every state from the spawn keeping each edge, then walks the edges backwards
from the door: whatever the backward walk misses is stranded. One pass,
about 200 ms on a 170-column ruin. None of the shipping or generated levels
has a stranded cell today, so the shut level is only searched cell by cell
when an open one turns one up.

### The plain door

One Endless ruin in about nine has a plain door in a wall of its middle stretch
(`scripts/levels/goose_room.gd`; what is behind it is in `docs/world.md`, "The
goose"). The room is a box of solid stone past the end of the ruin, further than
the camera sees from the way out, and a pair of doors is the only way in. The
proof is not told of doors, so a ruin is proved exactly as if it had none, and
`verify_from()` a cell in the room finds no way out. A death in the room comes
back to the doorstep, so the doorstep is proved like a torch
(`prove_checkpoints()`); a ruin where that fails is built again. The door has a
random stream of its own: a ruin without one is byte for byte what it was.
`tests/unit/test_goose.gd` holds all of it.

### Where Endless hides one

After the beats are stamped and the entities placed, `_place_secret()` looks
for a terrace that steps down by `SECRET_DROP` (3) or more: the step leaves a
sheer face over the lower floor, solid all the way back under the terrace.
The room is carved into that solid at the lower floor's height — two rows,
up to `SECRET_ROOM` (3) columns back, a relic at the far end — with the seal,
false or cracked at even odds, in the face. Every cell is checked on the
canvas: the carve is all solid, there is a wall behind it, a floor under it, a
ceiling over it, and an open floor with headroom in front of the doorway.

The doorway is behind the player: walking off the upper terrace, the way on
is ahead, so the face is found by someone who looked back.

Three properties hold it together:

- **Its own rng.** The pass draws from `hash([stream_seed, "secret"])`, so a
  ruin with a secret is, cell for cell, the ruin the seed built before secrets
  existed, and every seed in the table below still means what it says.
- **The proof has the last word.** `build()` runs `audit_secrets()` on a
  verified candidate with a secret; one that fails is recomposed without it
  rather than costing the level.
- **Sometimes.** With `SECRET_CHANCE` at 0.8, about 29% of ruins hide one
  (35 of 120 across 40 seeds at three difficulties when it was tuned), cracked
  and false in roughly equal measure.

`tests/unit/test_secret_generator.gd` pins all of it: some ruins hide one and
none hides two, every one passes the proof, the doorway is in a face over the
lower floor with the room behind it and a relic in it, nothing outside the
secret moved, and the same seed hides the same secret.

## The 60 Hz detail

Worth knowing about, because it bit this code and will bite the next change.

The game is a fixed-timestep simulation, and semi-implicit Euler at 60 Hz does
not agree with the closed-form arc. The continuous solution says a jump rises
35.56 px over 0.5911 s; the engine actually rises 33.36 px over 0.5833 s.

That 0.7 px of lost reach is the difference between a 3-tile gap being
crossable and not. `LevelGrammar.jump_airtime()` therefore integrates the arc
frame by frame instead of solving it, and `max_gap_tiles()` measures between
positions the character can really occupy — taking off from the ledge lip and
landing as soon as the far edge of the body is over the landing tile.

The tier integers survive the discrepancy (33.36 px still clears two tiles,
and the hand probe still reaches into the fourth row), which is why
`Tuning`'s closed-form helpers remain correct — but a future retune could
easily land somewhere the two disagree, and `measure_reach()` is what would
catch it.

## A trap in the ASCII format

`AsciiLevel.is_comment()` treats a line of exactly `#`, or one beginning
`"# "`, as a comment. A grid row whose first tile is solid and whose second is
blank therefore **disappears when the level is parsed back**, silently, taking
its row with it and shifting everything below.

`LevelGrammar.Canvas.to_lines()` guards against this: such a row gets its one
blank written as `.`, which the legend also maps to empty. At most one glyph
changes and the row stays hand-editable.
`tests/level_determinism_test.gd` checks every generated level still has
`LevelGrammar.ROWS` rows after a round trip, which is what would catch a
regression.

## Playing one

**Endless** in the main menu (`scripts/core/mode_registry.gd`) asks where
(`scenes/endless_select.tscn`) and runs `scenes/generated_game.tscn`. It does not duplicate the game scene — it
instantiates `res://scenes/game.tscn` and hands the generated level over
through `Game.level_source`, which must be set **before** `add_child()`
because `Game._ready()` is what reads it. Endless and Adventure therefore
always run the identical playable scene.

A fresh seed is rolled each entry and shown bottom-left for the whole level, so
a good roll can be written down and replayed:

```
godot --headless --path . --script tools/generate_level.gd -- \
  --seed <that one> --length 170 --difficulty <its difficulty> --full
```

Set `seed_override` on the scene to pin one from the editor.

### The descent

Escaping a ruin leads down into the next one: the complete screen reads
*JUMP TO DESCEND*, and `Game.advance` hands the rebuild to
`GeneratedGame._descend()` at full cover of the wipe. Ruin 1 is asked for
0.40, each door down adds `DIFFICULTY_STEP` (0.1), and the dial stops at
`MAX_DIFFICULTY` (0.95, where every segment is in play). The generator's own
within-level ramp (55% → 100% of the request) stacks with that, so each ruin
opens a little easier than the last one ended — a breather at every door —
and still opens harder than the last one opened. Ruin *n*'s seed is
`GeneratedGame.next_seed(first, n)`, so the seed on screen for ruin 1 pins
the whole descent; the readout shows `RUIN n · BEST m` over the seed of the ruin
in play. The best is the most ruins escaped in one descent, saved as each door is
reached (`EndlessRecord`). A build that shows the dev tools adds the columns, beats
and difficulty.
`tests/unit/test_endless_descent.gd` escapes a ruin through the real jump
press and checks where it leads.

Some seeds worth looking at, all at length 170 and without `--full`:

| Seed | Difficulty | Why |
|---|---|---|
| 51759241 | 0.90 | *Gilded Gallery* — opens straight onto a 4-tile grab wall with a guard posted on top of it; three grab walls, climbing to height 8 |
| 51759241 | 0.55 | *Old Reservoir* — the same seed read gently: platform stairs instead of grab walls, climbing to 9 past basins and spike pits |
| 225741179 | 0.55 | *Shifting Causeway* — a cistern and its ladder as the second beat, then stairs up, a long drop back to 2, and stairs up again |
| 2024 | 0.60 | *Drowned Catacomb* — a double platform stair lifting 3 → 9 early, then a four-tile drop into the middle of the level |
| 1 | 0.50 | *Gilded Catacomb* — stairs all the way to the ceiling height of 9 and back down; a good gentle smoke test |

The same seed at two difficulties is the clearest way to see the dial work:
51759241 is the same chain of ideas at 0.55 and 0.90, built out of different
beats.

## Endless in a world

Endless is played in three places (`EndlessPlace`): the ruins, China and the Comic. The
place is chosen on a page of its own (`scripts/ui/endless_select.gd`, docs/loop.md). All of
the above is the ruins', and the ruins are untouched by the other two: seed for seed they
are what they were (`tests/unit/test_world_generator.gd` pins their texts).

A world is not the ruins in other colours. Its levels are made of beats of its own, each
page of it (`;! sheet river`, `;! page cutout`) of others again, and its design draws them
as it draws the levels made by hand.

| File, in `scripts/levels/worlds/` | Responsibility |
|---|---|
| `level_scribe.gd` | what a level is written with: cells that hold words, given letters when it is done |
| `world_grammar.gd` | composing, and the proof of one beat |
| `china_beats.gd`, `river_beats.gd`, `bamboo_beats.gd` | China's cliffs, river and bamboo |
| `strip_beats.gd`, `cutout_beats.gd`, `plates_beats.gd` | the Comic's strip, cut-out page and two inks |
| `world_generator.gd` | which page comes when, retries, the proof of the whole |

| Page | What it is about | Comes in deeper |
|---|---|---|
| cliffs | bridges that fall in threes behind him, ravines, pines | wind, pillars, the monk |
| river | rafts, low bridges to duck, moored boats | rafts the current takes, wind, the monk |
| bamboo | stems that let him down over a ravine, scaffolds | whoever sits in the leaves |
| strip | gutters, panels to tip over, pens | the Inker, the Crier |
| cutout | scissors: walls, lids and floors to cut; paper that is cut from under him | the heavy offer, the Inker, a third row |
| plates | floors and walls of two inks that take turns; read to the left | the Double, the Crier, longer runs |

A run begins with the world's three pages in that order; after that each three levels have
every page once, shuffled by the first seed, and never one page twice in a row
(`WorldGenerator.page_for()`). The first level is asked for 0.20 and the curve is the
ruins'.

### Proved a beat at a time

The ruins' generator proves a finished level and throws it away when it fails. Here a beat
is proved before it is laid: `alone()` puts it between two pieces of plain ground, and
`audit()` asks the reachability proof whether it leads across, whether any state in it is a
dead end, and whether its ring can be had. Then it asks what the proof does not know by
itself, because a mechanism it takes for a floor has to be one:

What stands over or under a beat is not in that proof. `suits()` is asked for it: on the
cut-out page the pins of one row reach into the air of the next, and nothing that can be
climbed is laid under them. `tools/prove_worlds.gd` surveys whole levels, and is how that was
found: run it with many seeds after touching a beat.

- **Wind** is left out of the proof, so between two blows there has to be half as much time
  again as it takes to run across (`calm_enough()`).
- **A raft and a stem** are floors along the whole of their way to the proof. So it is asked
  again with the thing standing at its near end, which has to be reached and may not be
  enough, and at its far end, which has to lead on (`carries()`).
- **Ink** is stone to the proof, so no run of one ink is longer than `InkPlate.LONGEST`.
- **Floor that falls** is played in every order it can fall in (`CrumbleAudit`). That takes
  seconds, and there are six shapes of it, so a test plays them and the game does not
  (`falling()`). A bridge has needles of rock under it for this: without them, whoever
  turned back over a fallen one had nowhere to go.

A shape is remembered once it is proved. Between two beats there is always plain ground, so
what holds for each holds for the chain; the whole level is walked once more all the same
(`LevelReachability.verify()`) and only then played. A torch stands on the ground between
beats and is good for that reason, so the level lists its torches (`;! torches`) and the
game does not prove them again at the door.

```
godot --headless --path . --script tools/prove_worlds.gd -- --seeds 200
godot --path . res://scenes/generated_game.tscn -- --place comic --seed 11 --depth 5
```

The first generates and proves that many levels of every page and prints how long they took.
`tests/unit/test_endless_played.gd` has a machine play some to the end.

### Adding a beat

Add a row to the page's `beats()` with the difficulty it comes in at, its numbers to
`roll()`, and what it looks like to `lay()`. Everything random belongs in `roll()`: `lay()`
is what is proved, and it is proved once for each set of numbers. If it holds something the
proof takes on trust, say what it promises in `promises()`, and break it in a test.

## Running the tests

No framework; each suite is a standalone headless script that exits non-zero
on failure.

```
godot --headless --path . --script tests/level_envelope_test.gd
godot --headless --path . --script tests/level_determinism_test.gd
godot --headless --path . --script tests/level_placement_test.gd
godot --headless --path . --script tests/level_difficulty_test.gd
godot --headless --path . --script tests/level_solvability_test.gd
```

| Suite | Covers |
|---|---|
| `level_envelope_test` | measured reach vs `Tuning`; glyphs vs the tile legend; each primitive proved necessary by a probe that fails without it; level 01 verifies |
| `level_determinism_test` | same seed to the byte, independence from the global RNG and from call order, round-trip through the parser, sub-seed distinctness |
| `level_placement_test` | spawn and exit on solid ground with headroom, no entity in a wall or a hazard or sharing a cell, and that the verifier refuses broken levels |
| `level_difficulty_test` | the vocabulary gate, hazard and guard density, gap and rise sizes, both ends of the dial playable |
| `level_solvability_test` | 240 seeds across four lengths and six difficulties, independently re-verified |
| `unit/test_secret_proof.gd` | the secret audit on the Sun Terrace, and one broken level per clause |
| `unit/test_full_ruins.gd` | the campaign's beats in Endless: proved, wired, one family a ruin, more foes with depth |
| `unit/test_endless_record.gd` | the deepest descent, kept |
| `unit/test_secret_generator.gd` | where Endless hides a secret, and that it moves nothing else |
| `unit/test_reach_mechanisms.gd` | the proof over a channel mask, on a toy plate and gate and a trapdoor |
| `unit/test_reach_guard_rail.gd` | levels without mechanisms proved exactly as before the framework |
| `unit/test_fatal_fall.gd` | a ten-tile landing pruned by both searches, and forty ruins that never need one |

`tests/level_asserts.gd` is the shared helper. It is `preload`ed rather than
registered with `class_name`, so it cannot collide with a real test framework
landing in `tests/` later.
