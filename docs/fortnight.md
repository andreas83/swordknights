# Fourteen days: make Swordknights brutal, funny and full of secrets

## Context

The game is technically sound (1,002 GUT + 32 standalone tests green at `d61a29a`), but little in it surprises anyone. The owner wants it **fun, different and special**: hidden gems, funny side quests, 18+ brutality, fight animation, special and unexpected moves. An unattended agent does one day's item per session, about 1–2 hours.

**Owner's decisions (2026-12-22)**

| Question | Decision |
| --- | --- |
| Gore | **BRUTAL is the default**; a BLOOD setting offers OFF / STANDARD / BRUTAL, and an age note shows on first start |
| Finishers | The victim gets **one escape, hard to hit**, which turns the move round |
| Shipping | **Push to `main` daily**, only after the full gate is green |
| Humour | **Deadpan dark comedy and slapstick**. No meta jokes, no fake crashes |

The test for every idea: *would a player tell a friend about it?* If not, cut it and do the next one better.

## Daily routine

1. **Read** this plan, `CLAUDE.md`, the memory index and the last entry in `docs/fortnight.md`. Take the first unfinished day. A missed day shifts the plan; never do two at once.
2. **Check the tree.** `git status`, then fetch. If there are changes you did not make, leave them alone, work in a separate clone and say so in the log. If `origin/main` moved, rebase your own unpushed commits. **Never force-push.**
3. **Build the smallest complete version**, then make it feel good.
4. **Look at it.** Render frames (`tools/screenshot.gd`) and view them. For motion, view a sequence.
5. **Test.** New GUT tests, each seen to fail when the thing is broken. Then the full gate on a snapshot (`.github/scripts/check_all.sh`, or its sharded form; the memory index says where).
6. **Commit and push**, only if the gate is green on exactly that tree. How to push from here is in the memory index. Confirm CI started; check yesterday's run first and fix it if red.
7. **Log** in `docs/fortnight.md`, at most 15 lines: what was built, how to see it, what was not verified, questions for the owner. What the owner should try by hand goes into `docs/playtest.md` as well.

**Hard rules**
- Stop at two hours. Unfinished work goes to a local branch `wip/day-N`; `main` stays green. Gate red after two honest attempts: do not push, log why.
- Nobody is there to answer. Take the option this plan implies, log it under *For the owner*, go on. Do not buy, sign up, publish elsewhere, change repo settings or CI secrets, or delete anything you did not make.
- Never commit `.agents/`, `.claude/skills/` or `skills-lock.json`. No model names in commits or comments. No personal details in anything sent out.
- Run independent work in parallel. Keep measuring scripts to about a minute. Never skip a test to save time.
- Violence is between adult fighters and monsters. No sexual content, no children, no real people.

## Technical guardrails

- **Duel moves are simulation**: deterministic, in `write_state()`, `read_state()` and `checksum()`, and known to the CPU. Append new `Fighter.State` values **after `RISING`** (ordinals travel in the snapshot). Reuse `state_frame` and `_commit`. Of the flags word, bits 29–31 are free (3 went to day 5, 4–7 to day 6, 28 to day 8).
- **Each duel rule change bumps `NetProtocol.VERSION`**, with a pin test like `tests/unit/test_net_slow_version.gd` (relax the older `assert_eq` to `assert_gte`).
- **All eight input bits are used.** New moves come from context, never from a new button.
- **Gore is presentation**: a pure function of the death's frame, as in `scripts/duel/gore.gd`, so a rollback never re-spills. No `Engine.time_scale`, no hitstop in the duel.
- **Blood ramp only for blood**, and only in its two drawing files unless `test_blood_ramp.gd` is deliberately extended.
- Files stop at 1,000 lines: `duel_brain.gd` 955, `game.gd` 949, `player.gd` 877, `fighter.gd` 852. Put new features in new files.
- Saves go through `UserData.at()`, sound through `GameAudio.cue()`. The typeface has no `…`.

## The days

### Week 1: the fight

**Day 1 — Ground.** Copy this plan to `docs/fortnight.md` and start the log. Gate `main`, then push the six local commits already on it. Move combat handling out of `scripts/core/game.gd` and one coherent part out of `scripts/duel/duel_brain.gd`, with no behaviour change.
*Done when:* both files are under 850 lines, clear-run and CPU bout tests are unchanged.

**Day 2 — No more pose lab, then the BLOOD setting and the age note.**

*First, remove the pose lab* (the owner has no use for it, and debugging does not need it). Its own commit.
- **Goes:** the POSE LAB row in `ModeRegistry._catalogue()`, `scenes/pose_lab.tscn`, `scripts/ui/pose_lab*.gd`, `test_pose_lab_try.gd`, its cases in `test_back_button.gd`, `test_touch_labels.gd` and `test_quit_routes.gd`, and its passages in `README.md`, `docs/character.md` and `docs/ui.md`.
- **Stays:** `scripts/ui/pose_catalogue.gd`, which the contact sheets are drawn from (`tests/character_poses.gd`), and `ModeRegistry.shows_dev_tools()`, which Endless uses too. The checks in `test_pose_lab.gd` that every state and idle bit has a pose, that the sheet shares the table, and who sees dev tools move to test files of their own before that one goes.
- *Done when:* nothing names the pose lab any more, the contact sheets still render, and a moved check still fails when a pose is taken out of the table.

*Then the setting.* The settings page is full at 8 rows, so split `scripts/ui/settings_panel.gd` into SOUND and GAME pages. Add a `Gore` class shaped like `scripts/core/assist.gd` (`user://gore.cfg`, default BRUTAL). First start shows one page: *"PEOPLE COME APART IN THIS GAME. 18+"* with the three choices. Wire OFF and STANDARD to both blood files.
*Done when:* OFF draws no blood anywhere, STANDARD matches today's pixels, and the note shows once.

**Day 3 — Bodies come apart.** New `scripts/world/severed.gd`: head, arm, leg or upper half flies on a real arc, bounces, rolls and stays. What comes off follows the blow: HIGH takes the head, MID opens the body, LOW takes a leg. Kill events carry the stance, as `"thrown"` already does in `DuelCombat`. Used by the duel and by every foe in the Adventure.
*Done when:* every foe kind and all three heights are rendered and viewed, and a retracted kill takes its pieces back.

**Day 4 — Deaths worth watching.** A death animation per cause, in `fighter_art.gd`'s pose vocabulary: headless, two more steps before falling; run through, slides off the blade; thrown sword, carried back and pinned to a wall if one is near; spikes, stuck and twitching. Also finish slow motion: its own sound in and out, and a smoothly drawn flying sword (`MatchGlide`).
*Done when:* a contact sheet shows each death reading differently at phone size.

**Day 5 — Executions.** THROW beside a DOWNED opponent, armed, starts `EXECUTE`: about 40 frames, three versions by stance. The victim has **one 5-frame window** to press JUMP, told by a glint on the blade. Hit it and the victim takes the sword and the roles swap (`REVERSAL`). Press early and it is lost. Extend `MatchSlow.earned()` to executions.
*Done when:* attack, escape and early press each have a test, snapshot round trip is exact, and the protocol is bumped.

**Day 6 — The computer learns it.** The CPU executes, and escapes at a rate set by level (about 5 / 20 / 45 %), seeing the glint only through `DuelEyes`. Give each level a temper: EASY is a coward, MEDIUM fences, HARD shows off with executions.
*Done when:* 60 seeded bouts per level finish, no strategy wins over 80 % against HARD, and the bout suites are green.

**Day 7 — Play it back.** No new features. Run bot matches on all strips, watch rendered fights, and list the ten dullest or ugliest moments. Fix the worst five. Measure frame cost with maximum gore on the phone renderer path.
*Done when:* the log has before and after pictures and an honest verdict on what is still not fun.

### Week 2: the secrets

**Day 8 — Moves nobody expects (duel).**
- **The pommel.** Down + THROW: unscrew it and throw it at their face. Range 5 tiles, once per life, no wound, 30-frame stagger and a hollow *bonk*. Resolve it on a fixed frame, so it needs one flag bit and no projectile state.
- **The head hop.** Landing on an opponent's head bounces you off it and drops them into a crouch.

Neither is listed in the controls. *Done when:* both are in the snapshot, the CPU can suffer both, and the protocol is bumped.

**Day 9 — Heads are useful (Adventure).** A severed head can be kicked. It rolls, holds down plates for two seconds, and staggers a guard it hits. **Play dead:** hold down + WALK for three seconds and guards walk past; one stops and prods you.
*Done when:* clear runs and level proofs are unchanged, so a head may help but is never needed.

**Day 10 — Side quest: Gerald.** One guard's head keeps talking after he is killed, calm and mildly disappointed. He wants to go back to his body, two rooms back. Kick him there. He comments on falls, spikes and your aim, in at most 12 short lines. Reward: a costume and his salute in later chapters. Dropping him down the well is also an ending.
*Done when:* both endings are saved, and ignoring him costs nothing.

**Day 11 — The goose.** Rarely, by seed, an Endless ruin has a plain door with a goose behind it. No music. It is the hardest foe in the game: fast, parries, steals your sword and runs. New foe on the `Foe` contract, with all its warnings through `Foe.warn()`. Beating it unlocks the goose as a hat.
*Done when:* the room is optional in the proof, a scripted player can win, and every attack can be read.

**Day 12 — The city holds grudges.**
- **Doves.** Startle or kill enough (`scripts/entities/dove_flock.gd`) and they remember, across runs: first droppings, then a stolen relic, finally a funeral you were not invited to. Leave a relic to be forgiven.
- **The strike.** Finish a chapter without killing a guard and the next chapter's guards hold a sit-down strike with tiny signs. They let you pass. Hit one and it ends at once.

*Done when:* both states save, both can be undone, and no chapter becomes impassable.

**Day 13 — The cabinet.** A page behind the title, itself found and not listed: a shelf with one object per secret, silhouettes and a dry one-line hint for the rest. Beside it **OBITUARIES**: every way you have died, counted, with an epitaph ("SPIKES. AGAIN."). Add three small secrets: a title-screen input code, something on Friday the 13th (date injected, never read directly in tests), and a duel after both players stand idle for 30 seconds.
*Done when:* every secret of the fortnight registers here, and a test fails for one that does not.

**Day 14 — Finish.** Play everything through with bots and scripted runs. Fix, do not add. Then the public page and the README, below, and the closing report: what works, what is untested by human hands, and the five best next ideas.

*The public page and the README* (the owner's request, 2026-12-22: on the last day, once, when there is a finished game to show). In its own commit.
- **The page** (`site/public/`): the text says what the game is now -- brutal, funny, with something to find -- and carries the 18+ note. Every picture is rendered anew from the final build (`site/render_images.sh`), the link preview (`img/card.png`) included. Known to be out of date already: it names the pose lab, which is gone, offers Feel Lab, which no exported build lists, and never says that you can duel the computer.
- **The README:** the opening, the pictures, the controls and *Status* match the game as built.
- **No spoilers in either.** They may say there are secrets, never which. Those go in `docs/secrets.md`.
- Until then a day touches the README only where it would otherwise be wrong, and leaves the page alone.
- *Done when:* every claim has been checked against the build, the page has been looked at at phone and desktop width, its links work, and the live page is seen to have changed after the push.

### Follow-up: every level a design of its own (days 15 to 36)

*The owner's request, 2026-12-22: a comic-like level, a city night unlike the rest, the Aladdin level we have, and so on, with many new details; and, the same day: "not only a different theme but a whole different design".* It starts when day 14 is done, by the same routine, one day per session. Day 14 still finishes the game as it is then.

**What is missing.** A theme (`GameTheme`) repaints one design: ramp, tiles and skyline, chosen once for the whole game. The layouts, the masonry, the way things are drawn, the display and the music are the Alcázar's everywhere (`docs/roadmap.md`, *Phase 1*).

**What a design is.** Each level has all seven of its own, and a level that shares one with another is not finished:
1. **Layout:** ground composed for the place, not the old strip in new paint.
2. **Architecture:** what it is built of, and what stands in it.
3. **Drawing:** line, shade and light; how a thing is drawn and not only its colour.
4. **One rule** that changes how a fight there goes, and one thing to do nowhere else.
5. **People:** what the fighters wear there, who watches, and which foes in the Adventure.
6. **Display:** lettering, round plate, transitions and the word for a kill.
7. **Sound:** ambience, footsteps, music.

| Level | Design | Drawing | Layout and rule |
|---|---|---|---|
| Tug of War | **The Alcázar**, the Arabian Nights | hard gold light, long cast shadows | courtyards and a bazaar; awnings that throw you up |
| Rooftops | **City Night** | black shapes, light only from neon and windows, wet reflections | roofs at many heights, fire escapes; a train through the middle, on a timetable |
| *new strip* | **The Comic** | ink of varying weight, dots, flat colour, white gutters | a page of panels; the gutters are the pits, and a panel can be knocked over |
| Clockwork Well | The Works *(proposal)* | cut-away engineering drawing, lit from the furnace below | climbs through turning wheels; the floor is the machine |
| Floodgates | The Drowned Garden *(proposal)* | brush and wash, soft edges, rain | islands and lily pads that sink under who stands too long |
| Aqueduct | The High Pass *(proposal)* | pale paper, few lines, much emptiness | a rope bridge over a drop; planks go, and the wind can be seen coming |
| *new strip* | **The Winter Hall**, hyper-realistic | looks filmed: real stone, cloth, steel and breath, lit by fire and the snow outside | a ruined hall and its cellars; one chandelier hangs over the middle, and its chain can be cut |

The first three designs and a hyper-realistic one (asked for on 2026-12-23) are the owner's wish. The other three, the place chosen for the realistic one, and every rule in the last column, are proposals.

**Rules for all of it**
- **The fighters move the same everywhere.** `Tuning` and `DuelTuning` do not change, so what a player's thumbs know holds in every level. Layouts and rules do change: each is proved again by the strip, CPU and reachability suites, and new rules are simulation (snapshot, checksum, protocol, known to the CPU).
- **Test for a design:** in grey, at phone size, with the fighters taken out, nobody confuses two levels.
- **At least ten details each**, three of which move and two of which answer to a fight: a window goes dark at a scream, a frog leaves, snow comes off a ledge. Those are presentation only.
- **The fight is read first.** Blood, blade, glint and both seats' colours keep their distance from every new ground, and decoration never looks like a ledge.
- `docs/art-direction.md` describes the Alcázar. Each design gets a page of its own there before it is built, and may break the Alcázar's rules, not its own.
- Nothing is copied: no character, name, logo or lettering of anybody's comic, film or city.
- Frame cost is measured for each design against the Alcázar's.

**Day 15 — Seven pictures first.** One rendered frame per design, as it is meant to look, with its page in `docs/art-direction.md`. No game code. *For the owner:* yes, no or change, per picture. Without an answer, start with the three that were asked for.

**Day 16 — A level brings its own design.** Each strip and chapter names its design, set before its scene is built and put back after: tiles, architecture, drawing, display, sound. SETTINGS, THEME goes. Endless draws one from the seed.
*Done when:* the Alcázar goes through it pixel-identical, going between levels leaves nothing behind, and a design with one of the seven missing fails a test.

**Then level by level.** On its first day the layout and the rule, proved, in plain blocks; then architecture and drawing; then people, display and details.
- **Days 17 to 19 — City Night.**
- **Days 20 to 22 — The Comic.** The lettering never covers a blade.
- **Days 23 and 24 — The Alcázar**, richer: it is the oldest and must not end up the plainest.
- **Days 25 and 26 — The Works.**
- **Days 27 and 28 — The Drowned Garden.**
- **Days 29 and 30 — The High Pass.**

*Each done when:* all seven are its own, the suites are green on its layout, and its frames have been looked at beside the finished ones. The Adventure's chapters keep their proven layouts at first and get the design; new rooms for them are the next plan's.

**Days 31 to 34 — The Winter Hall**, the hyper-realistic one, last because it needs a way of drawing the game does not have:

1. **Layout.** One great hall with the roof half fallen in, stairs on both sides, a gallery, and cellars under the end zones. Few rooms, large ones: realism needs distance.
2. **Architecture.** Rough limestone, oak beams, lead windows, snow on whatever lies under the hole in the roof.
3. **Drawing.** Not painted and not photographed: *computed*. A tool in `tools/` describes the hall as solids and materials, traces the light once, and writes out what the level loads: colour, surface direction and depth. So "no hand-drawn assets" still holds. In the game one shader adds what moves: the fire's light on stone, on blades and on the fighters.
4. **The rule.** A thrown sword cuts the chandelier's chain. It falls on whoever is under it, and the middle is lit only by the snow until the round ends. Simulation, so: snapshot, checksum, protocol, CPU.
5. **People.** The same skeleton, poses and hit boxes, drawn as bodies with volume in wool, leather and mail. No faces that could be anybody's: helmets and hoods.
6. **Display.** Almost none: thin plain lettering, no plates, a cut to black for the wipe.
7. **Sound.** Wind, fire, footsteps on stone and on snow, breath. No music until somebody has died.

- **Day 31:** one room, traced, one fighter lit in it, **measured on the owner's phone**. Under 60 frames there, the light on the fighters goes first, then the size of the pictures. If it still does not hold, the level is for computers only and the menu says so.
- **Day 32:** layout and chandelier, proved, in plain blocks.
- **Day 33:** the whole hall traced; the fighters in it.
- **Day 34:** the ten details (breath, falling snow, a rat, wax, a crow in the roof, footprints that stay), and the fight read against it.
- **Limits.** At most 20 MB more in the app. Blood obeys the same setting and the same rules as everywhere; it is not made more anatomical because the stone is better. That is a decision of taste and of the store's age rating, and the owner's to change.

*Done when:* what holds for the others, and a still of it passes for a film's at arm's length while both blades can be found in it within a second.

**Day 35 — What each sounds like.** Through `GameAudio.cue()`.

**Day 36 — Side by side.** All seven on one contact sheet, in colour and in grey; fix the two weakest. Bot matches on all seven. Then the public page's and the README's pictures once more, because day 14's no longer show the game.

### Follow-up: duels against strangers (five sessions, S1 to S5)

*The owner's request, 2026-12-23: a server other players can connect to for a duel, one against one.* The plan is a page of its own: [`server.md`](server.md). It depends on nothing in days 15 to 36, so it can come before them, and S1 can be done without any decision of the owner's.

### If a day finishes early
Take one, never more: a boss execution for the Eclipse · blood footprints · sword stuck in a wall that must be pulled out · trousers fall down on a LOW parry · a duel strip that is one long banquet table · a guard asleep standing up.

## Files most touched

`scripts/duel/{fighter,combat,match,match_slow,match_glide,gore,fighter_art,duel_brain}.gd`, `scripts/world/bloodshed.gd`, `scripts/core/game.gd`, `scripts/ui/settings_panel.gd`, `scripts/entities/{foe,dove_flock,entity_registry}.gd`, `scripts/player/{prince_moves,costume,character_look}.gd`, `scripts/levels/{grammar,generator}.gd`, `scripts/net/protocol.gd`.

## Verification

- **Every day:** the full gate green on the pushed commit, new tests seen to fail, rendered frames viewed, and CI checked the next morning.
- **Day 7 and Day 14:** bot matches on all five strips and every campaign clear run, with a contact sheet in the log.
- **Only the owner can judge:** whether it is funny, whether it feels good in the hand, and how it sounds. Each log entry ends with one thing to try on the phone, in under a minute.

---

# Log

Newest last. The next day to do is the first one without an entry.

## Day 1 — Ground (2026-12-22)

**Built.** The referee of the adventure's fights is its own file,
`scripts/core/game_referee.gd`; what the duel's computer makes of its opponent
is `scripts/duel/duel_read.gd`. `game.gd` went from 949 lines to about 740,
`duel_brain.gd` from 955 to 815. Nothing plays differently: 25 computer-against-
computer bouts, five on each strip, pressed the same bytes and gave the same
checksums before and after.

**Found and fixed.** No phone build had come out since the move to Godot 4.8:
the workflow cut `4.8` down to `4` and looked for a settings file that does not
exist. The release workflow had the same line. `test_workflow_settings.gd` runs
both workflows' lines against the engine's own name for the file.

**Not verified.** A tagged release; only the debug build runs on a push.

**Try on the phone.** Install the new dev APK and win one duel by throwing the
sword: the kill now plays in slow motion.

**For the owner.** Nothing yet.

## Day 2 — The pose lab goes, the blood becomes a choice (2026-12-22)

**Built.** The pose lab is gone, 2,000 lines with it; its table of poses and
the checks that none is missing stay. `Gore` (`scripts/core/gore.gd`) is OFF,
STANDARD or BRUTAL, asked once on the first start and changed under SETTINGS,
which is now two pages, SOUND and GAME. BRUTAL, the default, throws about
twice the drops, thicker, over wider pools, in the duel and the Adventure.

**Checked.** STANDARD leaves exactly the marks it left yesterday, in both. Six
breaks on purpose, all six caught. The pages and all three amounts were looked
at as rendered frames; four faults the tests had passed were fixed there.

**Not verified.** Frame time on a phone with BRUTAL blood (day 7).

**Try on the phone.** Start the game: it asks once. Then SETTINGS, tap GAME,
and set BLOOD.

**For the owner.** "Nobody leaves in one piece" is a promise until day 3.

**The same day, from the owner's phone: the app crashed once play started.**
The engine's mixer reads one frame past the end of a looping sound, which a
desktop forgives and Android need not (godot#124849, still so in 4.8). Our
loops ended exactly at the end of their buffer. They now carry one frame more,
a copy of the first (`Synth.to_wav`). With an unmapped page put behind the
buffers here, the old build dies when a loop comes round and the new one plays
on. *Not verified:* on the phone itself; there was no crash report to compare.

HAPTICS did nothing on Android either: the app never declared the permission
to vibrate. It does now, with the owner's yes. *Try:* SETTINGS, GAME, switch
HAPTICS off and on; it buzzes once.

## Day 3 — Bodies come apart (2026-12-22)

**Built.** At BRUTAL a kill takes something off, and it flies, bounces, rolls
and stays. In the duel the height decides: HIGH the head, MID an arm or
everything above the belt, LOW a leg. In the Adventure every foe loses its
head to a blow from above, a guard also an arm or his upper half to the
sword, and the King his crown. Each piece is drawn by the figure's own art, so
the wardrobe's head that rolls is the one that was worn.

**Checked.** Every foe and every height as rendered frames, in the air and at
rest. Eight breaks on purpose; one got through, and the test was mended.

**Not verified.** Frame time on a phone. Online, only the two halves were
tested: a retracted death, and the same throw on both sides.

**Changed from the plan.** A thrown sword takes nothing off: day 4 pins them.

**Try on the phone.** Duel the computer and win one HIGH, one MID, one LOW.

**After Day 3 — the Eclipse, from the owner's playtest.** Phase two was won only
by being told the answer, phase three was hard, the beam was all right. Each
phase now says what to look at, and spells out the buttons after a death in it
or twenty seconds without a wound. The skid after a dodged pounce is 60 frames,
was 40. *Try:* phase three, dodging late.

## Day 4 — Deaths worth watching (2026-12-22)

**Built.** In the duel each cause has its own death: headless, two more steps;
run through, a slide off the blade; a leg gone, two hops; a thrown sword nails
them to a wall within seven tiles, or stands up out of them; spikes carry them
up and down; a scythe spins them; water floats them. Slow motion has a sound
in and out, and a flying sword and a dying body no longer step in it.

**A rule changed.** The sword that kills goes with the body and is picked up
there, not where they stood. Protocol 9: both phones need the new build.

**Checked.** Every death rendered at seven ages. Seven breaks on purpose; one
got through, and the test was mended.

**Not verified.** How the two sounds sit on a phone's speaker. Walls are rare on
some strips: from an average spot, 2 to 22 % of throws pin.

**Try on the phone.** THE ROOFS: throw your sword at the computer near a wall,
then pull it out of them.

## Day 5 — Executions (2026-12-22)

**Built.** THROW beside a fighter who is down, sword in hand: the headsman
(HIGH), nailed to the floor (MID), a golf swing (LOW). A glint runs up the blade;
JUMP in the five frames it stands at the point, and the victim does it to the
other. Too early, and it is lost. Each height has its own moment. Always in slow
motion. Protocol 10: both phones need the new build.

**Checked.** JUMP on every frame of all three. All of it as rendered frames; the
sword missed the body in MID and was moved. Eight breaks on purpose; one got
through, and the test was mended.

**Not verified.** Whether five frames can be hit by a thumb, and the two sounds.

**Try on the phone.** Lose your sword, sweep the computer (SWORD, empty-handed),
then THROW.

**The same day, the owner's yes:** an empty hand takes the victim's own sword and
does it with that. Protocol 11.

**For the owner.** The computer neither does it on purpose nor escapes on purpose
until day 6.

## Day 6 — The computer learns it (2026-12-22)

**Built.** EASY is a coward and backs away from somebody who is down. MEDIUM does
it when it feels like it. HARD kicks a swordless fighter over and executes them.
They get out 5, 20 and 46 times in a hundred, by the glint their eyes gave them.

**Found.** HARD was not hard: running in and thrusting HIGH beat it ten rounds in
twelve. Seven faults, listed in `docs/duel-match.md`; now nothing scripted beats it.

**Two rules.** Nobody is knocked down again for 14 frames after getting up: a
timed sweep used to hold anyone on the floor for ever. And a kick floors a
fighter without a sword as long as a sweep does, so an armed one can execute too.
Protocol 12: both phones need the new build.

**Checked.** 60 rounds a level, all finished. Eight breaks on purpose; one got
through, but the suite it was aimed at does fail the computer of the day before.

**For the owner.** Is HARD too hard now? No person has met it.

**Try on the phone.** HARD: lose your sword and stay close. JUMP at the glint.

## Day 7 — Play it back (2026-12-23)

**Watched.** Computers against each other on all five strips, some 500 rounds
counted and a dozen filmed, and the campaign's clear runs from the first terrace to
the dawn. The ten worst moments, worst first:

1. *Fixed.* Two at the lips of a hole, both in reach, neither able to thrust
   without falling in: they stood there until the time was up, 172 seconds once.
   Day 6 made this one. They now jump it, or step back.
2. *Fixed.* A leader at a hole it could jump backed away from it for three minutes.
   It took the hole for a slab about to fall.
3. *Fixed.* HARD stood still for two seconds in front of anybody who jumps, and two
   of them then set off on the same frame and died together. Each now has a
   patience of its own.
4. *Fixed.* The columns in the foreground went over the fighters. At dusk and by
   night that hid a body and half a blade.
5. *Fixed.* Every death was announced in large letters across the fight, a third of
   the time. The words are now under the rope. A double kill was "ONE DOWN"; it is
   BOTH DOWN.
6. On the Rooftops two equals can kill each other thirty times and be no further.
   3 of 18 HARD rounds went past three minutes.
7. A quarter of a HARD round is one fighter running and nobody to stop them.
8. At MEDIUM, one death in nine or so is still a double kill.
9. The Clockwork Well by night is dark red on dark red. The crimson fighter is the
   hardest thing on it to find.
10. When the two are far apart the camera steps back until they are specks.

**Found on the way.** Every pool of blood ended in a burst of engine errors as its
last wet dried. Gone.

![Before and after](duel-playback.png)
![The five strips](duel-playback-strips.png)
![The campaign's clear runs](campaign-playback.png)

**What it costs.** On this machine, with the phone's renderer (Compatibility) and
gore at BRUTAL: a kill's blood is worked out in 1.3 ms, once. Drawing it takes 0.9 ms
a frame after six deaths and 2.7 in a field as full as it can get, for the ten
seconds it takes to dry; then nothing. No phone was measured.

**Checked.** Seven new tests, each seen to fail. No round of the last ninety stood
still for longer than the countdown.

**What is still not fun.** Numbers 6 and 7. The fight is good; what comes after a
kill is a run through an empty room, and on the Rooftops it starts again at the end
of it. That wants a rule, not a repair, and a rule is the owner's to choose.

**Try on the phone.** THE ROOFTOPS, HARD: jump on the spot three times and see
whether it still stands and watches.

## Day 8 — Moves nobody expects (2026-12-23)

**Built.** Down + THROW, once a life: unscrew the pommel, throw it at their face.
BONK, and they see stars for half a second. A duck or a HIGH blade stops it. And
coming down on somebody's head bounces you off it and presses them into a crouch.
Neither is in the controls. Protocol 13: both phones need the new build.

![The pommel, and the head hop](duel-tricks.png)

**Further than planned.** MEDIUM and HARD throw a pommel now and then and duck one.
Who has had it in the face goes looking for how it is done.

**Found.** HARD followed a runner 34 px behind them to the gate, sword in hand, and
never threw it. Now it does: 57 of 60 against the masher, not 51.

**Also.** The pictures in `docs/` are no longer in the app: 1.4 MB of data, not 2.9.

**Checked.** 14 new tests, nine breaks on purpose, 150 computer rounds: one was not
over in three minutes, on the Rooftops, as before. EASY stood still for 6.7 s once.

**For the owner.** The first down + THROW of a life used to throw the sword low. If
you miss that, the pommel could ask for the duck instead.

**Try on the phone.** Three steps away from the CPU: down + THROW, then thrust.

## Day 9 — Heads are useful (2026-12-23)

**Built.** Walk into a severed head and you kick it; run, or use the dive kick or
the sweep, and it goes further. It holds a plate down for two seconds, and a guard
it hits reels. And playing dead: hold down, keep still for three seconds. The
guards walk past. The first one stops and prods you, twice.

![A head kicked, and the prod](heads-are-useful.png)

**Not as planned.** Down alone, not down + WALK: the phone's stick cannot say WALK
without a direction. A head cannot press a plate that stays down for good, because
the level proof knows nothing of heads. The King is not fooled.

**Also.** A head falls when the slab under it does. It used to stay in the air.

**Checked.** 12 new tests, eleven breaks on purpose. The level files and the proof
are not touched. Heads come off at BRUTAL only. No phone was tried.
The pose sheet in `character.md` is not re-rendered: this machine lacks the tool.

**Try on the phone.** Cut a guard's head off with a plunge and run into it. Then lie
down in front of the next one, and let go while he is prodding.

## Day 10 — Gerald (2026-12-23)

**Built.** The first guard of the first chapter keeps talking once his head is off.
His body gets up and goes home without him. Kick him after it, over the spikes and
the cistern: it feels about for him and puts him on back to front. Then he salutes at
the start of chapters II to V, and his helmet is in the wardrobe. Or he goes down the
well and stays there. Twelve lines, and a mutter.

![Gerald](gerald.png)

**Further than planned.** After the well, his head is lying in the Sun Well.

**Not as planned.** One hat, not a whole costume; the goose of day 11 can use the row.
If he lands where nobody can fetch him, he comes back by himself.

**Checked.** 21 new tests; eleven breaks on purpose, two got through and the tests were
mended. His words were behind the columns and dark at night until I looked.

**Not verified.** Whether anybody finds the dive kick over the cistern, and how the
mutter sounds. Heads come off at BRUTAL only, so at the other settings he never speaks.

**Try on the phone.** Chapter I: kill the guard on the high terrace, then wait.

## Day 11 — The goose (2026-12-23)

**Built.** One Endless ruin in nine has a plain door. Up goes through it, the music
stops, and there is a goose. It turns every blade until it errs, and it steals your
sword and runs. Three attacks, three warnings of 27 frames. Beaten, it sits on your
head: THE GOOSE, in the wardrobe.

![The goose](goose.png)

**Harder than first built.** A scripted player that never parried won. Now an attack
that lands leaves no opening, and it takes seven cuts, not five.

**Not as planned.** It is not killed and does not bleed; it leaves. Dying in there
comes back to the doorstep, not to the last torch.

**Checked.** 15 new tests, twelve breaks on purpose. One got through and the test was mended;
one turned out to do no harm. Ruins without a door are byte for byte what they were.

**Not verified.** How hard it is for a person, and the honk.

**Also.** Things to try by hand now have a page of their own:
[`playtest.md`](playtest.md). `-- --seed N` plays a given ruin.

## Day 12 — The city holds grudges (2026-12-23)

**Built.** The doves remember being run at, across runs: droppings, then a stolen
relic, then a funeral you were not invited to. Kneel by them with a relic and it is
forgotten. Finish a chapter without killing a guard and the next one's guards sit
under tiny signs until you hit one.

![Droppings, the thief, the funeral; the strike, and its end](grudges.png)

**Not as planned.** In the evening chapters the doves sleep, so nothing happens there.

**Found by the tests.** The guards on strike went on patrolling: the engine switches
a node's physics back on when it is ready. The King would have sat down too. And the
Mirror Tower lost its way up, because its third door opens to a Glassbearer's bolt:
the Glassbearers now work on.

**Checked.** 16 new tests, 18 breaks on purpose, all caught. Chapters II to V are played to
the door with the strike on; chapter II's run hits a guard on its way, and the tower's
last steps have a script of their own.

**Not verified.** Whether it is funny; the pace (6, 14 and 24 points are guesses).

**For the owner.** Also planned today: the hyper-realistic level (days 31 to 34) and
the server ([`server.md`](server.md), with four questions).

**Try on the phone.** Chapter I without a kill, then chapter II.

## Day 13 — The cabinet (2026-12-23)

**Built.** The word on the title screen is a door: hold LEFT. Behind it is a shelf with
an object for each of ten secrets, dark and with a hint until it is found, and on the
back OBITUARIES: fifteen ways to die, counted, each with three epitaphs by how often.

![The cat, the door, the shelf, the obituaries, and tea](cabinet.png)

**Three small ones.** A code at the title makes every blow honk. On a Friday the 13th a
cat pushes the S off SWORDKNIGHTS. Two duellists who do nothing for thirty seconds are
brought tea; the match knows nothing of it.

**Not as planned.** The obituaries are on the cabinet's back, not beside it: both do not
fit a phone. Duels count only against the computer. All ten are explained in
[`secrets.md`](secrets.md), which the README will not mention by content.

**Checked.** 12 new tests, 12 breaks on purpose. Two got through: one was harmless, for the
other the test now holds the thirty seconds.

**Not verified.** Whether anybody finds it.

**Try on the phone.** Hold the stick left on the title screen.

## Day 14 — Finish (2026-12-23)

**Played through.** 60 matches of computers against each other on all five strips, 10
more with random buttons, 168 runs of random play in the Adventure and Endless, and the
campaign's clear runs to the dawn. No script error, nobody stuck, no state that did not
survive a snapshot. Nothing in the game had to be fixed.

![All five strips, then the campaign](last-playback.png)

**Still so.** On the Rooftops 2 of 6 matches at MEDIUM were not over in seven minutes
(day 7, number 6). That wants a rule, and the rule is the owner's to choose.

**The README** says what the game is now. Found wrong on the way: the duck was given as
down alone, and is down with Shift; and "a rooftops level" was a picture of a duel's
zone that nobody can play.

**Not done, by the owner's word:** the public page. It gets a page of its own later. The
present one is out of date where the plan above says so, and shows that same picture;
`site/render_images.sh` still writes it over `docs/city-night.png`.

### Closing report

**What works.** The duel with its deaths, executions and three computers; five strips; the
Adventure to the dawn; Endless; ten secrets and the cabinet that counts them.

**Untested by human hands.** All of [`playtest.md`](playtest.md). Above all: frame time on
a phone at BRUTAL, whether HARD is too hard, whether five frames are enough to turn an
execution round, how it all sounds, and whether anybody laughs.

**The five best next ideas.** 1. Something to earn, so that a kill leads somewhere.
2. Worlds that look like different games. 3. A rule against the stalemate on the Rooftops.
4. A server for duels between strangers. 5. An evening with two people and a notebook.

**Try on the phone.** One duel on each strip, and write down where you were bored.
