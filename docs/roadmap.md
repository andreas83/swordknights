# Roadmap

What the owner asked for, in their order: more **themes** — the current
Middle-Eastern one, a city at night, a forest, the moon — **in both the
Adventure and the Duel**; fights that are **bloodier**, with **slow motion on
special attacks and finishing moves**; **much more sound**; a **battle server
and a lobby**; **special items**; **Easter eggs**; and a **Steam release**.

This file is the plan for that: what each of those costs in this codebase,
which order they go in and why, and the decisions that are the owner's and
are still open. It is a plan, so it is allowed to be wrong; where it names a
fact about the code, the fact was checked when it was written (December
2026) and the file it came from is named.

## Three words: mode, theme, realm

They are used loosely in conversation and the code cannot afford that.

| Word | Means | Example |
| --- | --- | --- |
| **mode** | which game is being played. Already in the code: `ModeRegistry`. | Adventure, Endless, Duel |
| **theme** | the look and the sound of a place, and nothing that can be measured in a jump. | City Night |
| **realm** | a theme *plus its own physics*. | The Moon |

The owner's word for the third was "mode" ("moon mode"). On screen it can say
whatever reads best; in code it is **realm**, because `ModeRegistry` has owned
"mode" since before this file and a second meaning in the same codebase is how
two people end up agreeing about different things.

**Why the line between theme and realm is where it is.** The traversal grammar
is not chosen, it is derived from the jump arc (`scripts/core/tuning.gd`,
CLAUDE.md): a 2-tile rise is a hop and `Tuning.gap_tiles()` is the widest flat
gap *because of* gravity and jump speed. Change gravity and every level in the
game is making promises about a prince who no longer exists.

- A **theme** changes no number in a tuning table. Every level and every duel
  strip that exists plays in every theme, and every proof about them holds.
- A **realm** changes physics, so it has its own grammar and therefore **its
  own levels**. The Moon cannot be "chapter III with low gravity": on the Moon
  chapter III's pits are steps.

So the four places the owner named sort like this:

| Place | Kind | What it needs that the others do not |
| --- | --- | --- |
| The Alcázar (today's) | the reference theme | nothing; it is what the game is drawn in |
| City Night | theme | a grade that goes to blue-black, not crimson |
| Forest | theme | a ruling on green (below) |
| The Moon | realm | its own tuning, its own strips, its own generated levels |

## Where the code stands

The facts the plan is built on.

- **Colour.** One ramp, `scripts/core/palette.gd`. The scripts hold two raw
  colour literals outside it, and both are the hour's grade (next but one).
  As of phase 0 the ramp is set at runtime (`Palette.apply()`), not compiled
  in.
- **Terrain.** `tools/generate_tiles_png.py` bakes the atlas from a ramp, and
  takes another theme's with `--ramp`. The game loads exactly one atlas,
  `assets/tiles.tres`.
- **The hour.** `TimeOfDay`, `WorldGrade` and `MatchDusk` grade the world by a
  multiply that "keeps red and takes green and blue". That is a statement
  about a crimson world. It cannot reach a blue night or a green wood.
- **Architecture.** `WorldDresser` turns terrain into cornices, balustrades and
  arcades, and `parallax_sky.gd` builds a skyline of capped towers with
  windows. Both vocabularies are the Alcázar's.
- **Duel physics.** `DuelTuning` is a `Resource` with exported numbers; every
  fighter carries its own, and the CPU predicts jumps from it (`DuelFeet`).
  A second set of duel physics is a second resource.
- **Adventure physics.** `Tuning` is constants and static functions. A second
  set of adventure physics is the same refactor the palette just had, on a
  table that everything about a level's reachability is derived from.
- **Time.** The tick is 60 Hz and fixed. Hitstop is budgeted in frames
  (`Flow`). Nothing touches `Engine.time_scale`.
- **Blood.** `scripts/duel/gore.gd` is deterministic and capped: 48 marks, 384
  drops, 25 drops a kill.
- **Sound.** Everything is synthesised (`docs/audio.md`), including one
  38-second music loop that the document itself lists first under "What is
  weak", from "code that nobody here has been able to hear".
- **Online.** Host-authoritative prediction and reconciliation over WebSocket,
  protocol version 7. A relay exists (`scenes/rendezvous.tscn`) and pairs two
  players by a four-letter code. `docs/netplay.md` lists what is missing: no
  public relay, no reconnect, no rollback, no matchmaking.
- **Shipping.** Export presets for Web, Android and iOS. None for desktop.

## Phase 0 — the palette is a theme's to set (done)

Until now a colour was a compile-time constant and 82 more constants in 18
files had each copied one. The palette's tones are static variables now, every
copy is a getter over them, and `Palette.apply(ramp)` re-lights anything built
afterwards. [`architecture.md`](architecture.md#the-ramp-is-set-not-compiled-in)
has the three rules it rests on.

The proof that it changed nothing: 77 rendered images — every pose sheet,
every UI screen, the first level, a night chapter and a CPU duel — are
pixel-identical before and after. The proof that it does something: the guard
tests in `tests/unit/test_palette_theme.gd`, each of which was broken on
purpose and seen to fail.

It also found a second palette. The Python tools that paint the atlas, the
icon and two documentation sheets each carried a copy of the ramp, and the
atlas's copy had three tones the real one had never heard of. They read
`palette.gd` now.

## Phase 1 — themes

*Next: a second journey through seven worlds, each with a whole design of its own and
like a game from another year ([`journey.md`](journey.md)): days 15 to 48 of
[`fortnight.md`](fortnight.md). Where this page differs, that plan holds: a level
names its design, and there is no Forest theme; forest, mountain and lake are the
realistic world.*

A theme is a directory of data, not code: a ramp, the atlas baked from it,
and a recipe for the four things below. (Not a class called `Theme`: Godot's
UI already has one.)

**Started, with City Night.** `GameTheme` is the catalogue and `use()` the one
door. City Night has its ramp (blue-black and sodium amber), its atlas, and
its skyline: towers with their windows lit, setbacks and spires, water tanks,
a moon. The first attempt was a ramp alone, and the owner's verdict on it was
exact -- a blue Alcázar is still the Alcázar -- so the cells that said so were
repainted: the arcade is a tenement front, the balustrade an iron rail, the
column a steel post, the palm a water tank. Of the list below, 1 and 3 are
done for it, and of 5 the first half: it is chosen under **Settings, Theme**
on the title screen, the choice is saved, and the title is built again in it
when the page closes -- a theme is never set under a standing scene. A duel
or a run cannot yet name its own theme, and online it is each player's own,
which is allowed because a theme changes nothing two peers must agree on.

A foe is dark on dark there, so City Night outlines him: the recipe's
`foe_rim` names a tone and `FoeRim` draws one world pixel of it round every
foe. The Alcázar names none and is drawn exactly as before.
`tests/unit/test_foe_rim.gd` holds each theme's rim, or its stone, to a
distance a glance can read.

Known to be wrong in City Night today: the hour's grade still pulls toward
crimson (2); the brazier is still a brazier; the HUD's dim lines were tuned
against a crimson sky and are faint on this one; the campaign's tower is not
drawn; the bricked-up doorways keep their arched heads; and it has the
Alcázar's music.

What still ignores the ramp, in the order it should stop:

1. **The atlas.** Bake one per theme in the build (`--ramp`), and have `Level`
   load the theme's. Today `Level.TILE_SET` is one preloaded constant, and the
   image the shadow solve reads from it is cached in a static: both have to
   follow the theme, the cache keyed on `Palette.version`.
2. **The hour.** The grade's stops become the theme's data. City Night is the
   test of this: its "dusk" is not redder, it is bluer, and there is no
   multiply of crimson stone that gets there. Likely the honest answer is
   that a theme supplies a ramp *per hour* and the grade only handles the
   move between two of them.
3. **The skyline.** `parallax_sky.gd` gets a recipe per theme — minarets and
   domes; lit office towers and water tanks; trunks and canopy; a crater rim
   and an earthrise. Same generator, different silhouette table.
4. **The dressing.** `WorldDresser`'s vocabulary per theme: a cornice and an
   arcade in the Alcázar is a parapet and a fire escape in the city. This is
   the largest piece of real drawing in the phase.
5. **Choosing one.** A theme on the duel's select screen and on a chapter or
   an Endless run. Online, the theme id rides in the handshake next to the
   looks, which is a protocol bump.

**City Night goes first**, for two reasons: it breaks the grade assumption
hardest, so it proves the design instead of flattering it, and it needs the
least new geometry — rooftops are already a strip and a level.

**Every theme answers to `art-direction.md`.** The thesis there is a low sun,
two tones, and rationed accents. A theme is a different sun, not a different
rulebook: in the city the low light is sodium and neon from below, on the
Moon it is one hard white source and no air. A theme that needs a third tone
everywhere is not a theme of this game.

**The Forest needs a ruling first.** "Green — living things only" is one of
the five rationed accents. A forest is living things. Either the Forest's
ramp makes green the *shadow* tone and gives the accent's job to something
else, or the rule is rewritten for that theme. It should be decided as art
direction, on rendered frames, before anything is built on it.

## Phase 2 — blood, slow motion, finishing moves

Independent of themes; it can run beside phase 1.

**More blood** is a budget question before it is a design one. The caps in
`gore.gd` were set for a phone. Raising them means measuring frame time on
one, and then a **gore setting** (off / standard / the new ceiling) so the
ceiling is a choice. *The setting is built (OFF / STANDARD / BRUTAL); the
frame time on a phone is still to be measured.* Two things to keep: gore stays deterministic and seeded,
because the replay and the netplay both redraw it; and the blood ramp stays
separated from the stone by chroma in *every* theme — `test_blood_ramp.gd`
holds that for the reference and must hold it per theme, or blood vanishes
into the first red wall a theme draws. A store rating follows from the
ceiling; see the open decisions.

**Slow motion is not `Engine.time_scale`.** That would be three bugs at once:
the tick is the unit every frame count in the duel spec is written in; two
peers would have to agree on a float; and the audio would pitch down with it.
Slow motion here is **step gating inside the simulation**: for K ticks the
match advances the fighters on every Nth tick and holds them on the others.
The gate is ordinary match state, so it is in the snapshot, a replay
reproduces it, and both peers compute it from the same inputs — nothing new
can desync. The camera, the blood and the sound keep running at full rate
through the held ticks, which is what makes it read as slow motion and not as
a stutter. **Built** (`MatchSlow`; `docs/duel-match.md`, *Slow motion*). What
triggers it is a kill in the last zone at either end and a thrown-sword kill.
A disarm and a kick were candidates and are left out: they come too often. The
list is the owner's to change.

**Finishing moves are new fighter states**, which is the expensive word in
that sentence. Each one is a row and a column in the combat matrix, bits in
the fighter's snapshot block (so a protocol bump), poses in the catalogue,
and something the CPU has to know both to do and to fear. Design first:
which finishers, and whether the loser can still act during one. That is the
owner's.

The questions left open by the last handoff belong here too — parry,
backstep, air slash, plunge; a roll 7 or 9 high; a hit burst that tells a
kick from a sweep.

## Phase 3 — sound

The audio is the least verified part of the game: it has been measured and
never heard by anyone who built it. So the first deliverable is not more
sound, it is **the owner listening** to what exists against `docs/audio.md`'s
own list of doubts, because every later decision depends on which of those
doubts are real.

Then, per theme: a music loop, an ambience bed, and the surface sounds that
change (footsteps on tin are not footsteps on stone). Per phase 2: a sound
for slow motion entering and leaving, and for each finisher. Everything keeps
going through `GameAudio.cue()`.

The decision that shapes all of it — **synthesised or streamed music** — is
the owner's and is below.

## Phase 4 — the Moon

*Decided 2026-12-23: the other way round. The Adventure's Moon and a sunken city come
first, as the last two worlds of [`journey.md`](journey.md), with levels written for
them; the duel follows from day 48. What is said below about what each costs holds.*

**In the Duel first.** A second `DuelTuning` resource — lower gravity, longer
float — is nearly free: fighters already carry their tuning and the CPU
already predicts from it. What is not free is the proof. The duel's strips are
held to be climbable by `test_duel_strip_cpu.gd` under today's numbers, and
the last retune of the jump showed how narrow that is: a float that reached
further overshot a one-tile mound, and a jump two pixels lower could not
climb two tiles. So the Moon gets **its own strips**, proved under its own
tuning, and the tuning's id goes in the handshake.

**Then the Adventure**, which is the large one. `Tuning` has to stop being
constants, the same way the palette did, except that this table is the one
the level generator, the reachability proof and two test suites derive
everything from. The Moon's levels are generated under the Moon's grammar;
the hand-written campaign stays in the reference physics and is not offered
there.

**"Spacetime"** — regions where time runs slow — is the step gate from phase
2 applied to a place instead of a moment. That is the reason to build the
gate first and to build it in the simulation.

## Phase 5 — online: a public relay, then a lobby

**Not an authoritative battle server.** A server that runs the fight needs a
headless engine per match, which is a monthly bill that grows with players,
to prevent cheating in a game with no ranking to cheat at. The duel is
host-authoritative already and a relay that only forwards is already written.
If ranked play is ever wanted this is the decision to revisit, and nothing
below is wasted by it.

In order (worked out session by session in [`server.md`](server.md)):

1. **A public relay**: `rendezvous.tscn` headless on one small machine,
   behind TLS (a web build may only open `wss://`), and its address as the
   lobby's default. It needs the rate limit and the authentication
   `docs/netplay.md` says it lacks: today anyone who can reach the port can
   open a room.
2. **Quick match**: the relay pairs two strangers. A queue is two new message
   types on a relay that already ignores what it does not understand.
3. **A lobby worth the name**: open rooms, rematch, the theme and realm chosen
   before the fight.
4. **Reconnect**, with a grace period — a dropped phone connection currently
   ends the match.
5. **Rollback**, which `docs/netplay.md` says is a change to `session.gd`
   alone.

On Steam, lobbies and Steam's own relay can stand behind the same transport
interface, so a Steam player needs none of 1–3 to play another Steam player.

## Phase 6 — special items

*Decided 2026-12-23: they are kits, one sword and two habits, bought with teeth and
worn for a whole match rather than picked up in it ([`loop.md`](loop.md), sessions U1
to U8). They come next, before the worlds and before strangers can meet online.*

Anything a duellist can pick up is simulation state: deterministic, in the
snapshot, known to the CPU. That makes each item a small version of a
finisher's cost, and it means items wait until phase 2 has settled the
snapshot. In the Adventure the pattern exists (`Relic`). **Which items** is
design, and the owner's; nothing here presumes a list.

## Phase 7 — Easter eggs

*Begun: days 8 to 13 of [`fortnight.md`](fortnight.md).*

Cheap, late, and better per theme than global. Two rules: an egg never
changes the simulation of a duel (or it is an item and belongs in phase 6),
and it never writes outside `UserData`.

## Phase 8 — Steam

1. **Desktop export presets** (Windows, Linux — which is also the Steam Deck —
   and macOS) beside the three in `export_presets.cfg`, built in CI. Do this
   early: it is cheap, and it is how the owner gets a build to
   play with a pad on a television.
2. **GodotSteam as a separate preset.** The web and phone builds must not
   carry it, so Steam is its own export with its own feature tag, and every
   call to it goes through one seam that is a no-op elsewhere — the shape
   `GameAudio` already has.
3. **Per-device input.** `docs/netplay.md` notes local two-player is keyboard
   only because one action cannot tell two pads apart. On Steam two pads on
   one sofa is the main way a duel gets played. This is not optional there.
4. **Achievements and cloud saves**, the second through the `UserData` seam.
5. **The store page**: capsule art, screenshots, a trailer, and the content
   survey — which is where the gore ceiling becomes a rating.

## Order

```
phase 0  palette at runtime          done
phase 1  themes, City Night first    ─┐ can run side by side
phase 2  blood, slow motion, finish  ─┘
phase 8.1 desktop presets            early, it is cheap and it unblocks play-testing
phase 3  sound                       a listening pass now; then alongside each theme
phase 4  the Moon                    adventure first (journey.md, days 38 to 46), then the duel
phase 5  relay, quick match, lobby   after the snapshot stops changing (2, 4)
phase 6  items                       next: the kits of loop.md, before the worlds
phase 8  Steam proper                after 5.1 and per-device input
phase 7  Easter eggs                 whenever a theme is finished
```

The ordering rule under all of it: **anything that changes the snapshot goes
before anything that puts strangers on the same protocol.** Finishers, items,
the step gate and a realm id all change what two peers must agree on. A
public relay with a queue is the moment a protocol bump starts stranding
players on old builds.

## Decisions that are the owner's

1. **Music: synthesised or streamed.** Synthesised keeps the game assetless
   and the web build small, and is consistent with everything else here; it
   is also the part most likely to sound "procedural". Streamed is real
   instruments, roughly a megabyte a loop, and someone has to write or
   license it. A middle is possible — effects stay synthesised, music may be
   either per theme — and costs nothing to allow. Best decided after the
   listening pass in phase 3.
2. *Answered 2026-12-22:* **how bloody, and for whom.** For adults. BRUTAL is
   the default, asked about once on the first start; OFF and STANDARD are the
   other two (`scripts/core/gore.gd`). The stores will rate it accordingly.
3. *Answered 2026-12-22:* **the loser can act during a finishing move**, once:
   one escape, hard to hit, that turns it round (`docs/fortnight.md`, day 5).
4. *Answered 2026-12-23:* **the Forest** is no theme but the realistic world, the Lake,
   which has its own ground for green ([`journey.md`](journey.md)).
5. **Ranked play, ever?** It is the only thing that would justify an
   authoritative server.
6. *Answered 2026-12-23:* **"realm"** is the code's word for a theme with its own
   physics. The Moon is the only one: Underwater was dropped.
7. Still open from before: parry, backstep, air slash and plunge; the roll's
   height; a kick-specific hit burst.
