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

### Next: something to earn (sessions U1 to U8)

*The owner's request and decisions, 2026-12-23.* A loop of action, reward and upgrade: teeth, gifts, a dentist, kits that count in the duel as well. The plan and its table of sessions are a page of their own: [`loop.md`](loop.md). It comes after day 14 and was to come whole before day 15. On 2026-12-23, after U4, the owner put the seven pictures (day 15) and then the server ([`server.md`](server.md)) first; U5 follows. One session per day, by the same routine, logged as U1 to U8.

### Then: a second journey through seven worlds (days 15 to 48)

*The owner's requests, 2026-12-22 and 2026-12-23: "not only a different theme but a whole different design"; every level like a game from another year.* The bible is [`journey.md`](journey.md): the worlds, the eight things each must own, the rules, the Lake, and how it is built. It replaces the seven duel strips planned here before; The Works, The Drowned Garden, The High Pass and The Winter Hall are dropped, and the realistic one's method moved to the Lake.

| Days | Work |
| --- | --- |
| 15, *drawn* | **Seven pictures**, one per world and unmistakably of its year, display included, and a page each in `docs/art-direction.md`. The owner says yes, no or change. No answer: go on with the Comic |
| 16 | **Speed test**: one realistic clearing by the water, with trees, reflection and one lit fighter, in the build for the owner's phone. Below 60 frames, simplify before day 30 |
| 17 | A second campaign and a design per level, with a plain grey test chapter |
| 18–21 | The Comic, and the opening with Gerald and the mirror |
| 22–25 | China |
| 26–29 | Egypt |
| 30–34 | The Lake |
| 35–37 | City Night (ramp, atlas and skyline exist) |
| 38–42 | *Free:* Underwater and its floating were dropped on 2026-12-24 |
| 43–46 | The Moon and both endings |
| 47 | All side by side, in colour and in grey; mend the two weakest; the README's pictures, and the public page's if it has been redone by then |
| 48 on | **The duel** takes the finished designs, a world at a time. Layouts and rules are proved again there, with snapshot, protocol and CPU. Floating uses a second `DuelTuning` |

Within a world: on day one layout and rule in plain blocks, proved; then architecture and drawing; then people, foe and display; then details and sound.

- **Day 17 is done when** The Last Light renders pixel-identical, all its frozen clear runs pass unchanged, an old save still opens, going between levels leaves nothing behind, and a design with a part missing fails a test.
- **Day 38 is done when** every proof and clear run is identical without a realm, and the new guard has been broken on purpose and seen to fail.
- **A world is done when** its way through is proved, a scripted run goes from the first step to the exit, its tests were seen to fail, its frames were looked at beside the finished worlds, and its frame cost is measured. Each adds its entry to `docs/playtest.md`.

### Follow-up: duels against strangers (five sessions, S1 to S5)

*The owner's request, 2026-12-23: a server other players can connect to for a duel, one against one.* The plan is a page of its own: [`server.md`](server.md). It depends on nothing in days 15 to 48, so it can come before them, and S1 can be done without any decision of the owner's.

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

Newest last. The next to do is the first without an entry, in this order: days 1 to 14, sessions U1 to U8, days 15 to 48.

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

## The next plan (2026-12-23)

Documents only. The owner's plan for what comes after day 14 is now in this file and in
two of its own: [`loop.md`](loop.md), to be built first, and [`journey.md`](journey.md).
It replaces days 15 to 36 as they stood. What the owner decided and what is only proposed
is marked in both. Next: U1, the teeth.

## U1 — Teeth (2026-12-23)

**Built.** A killed foe leaves teeth. They fly, lie there and are picked up by walking
over them. What is in the hand is safe at any torch or at the door, and a death takes it.
Relics pay at the door, and so do guards who were left on strike. At blood OFF: coins.

![Thrown, lying, in the hand, and safe](teeth.png)

**Settled on the way.** Nobody can be paid for twice, not by RESTART and not by leaving at
a torch and coming back. The King's helpers pay nothing. Details in [`loop.md`](loop.md).

**Found by looking.** A guard killed at an edge threw two of his three teeth into the
drop; they now go to the side with a floor. The line about the envelope ran off a narrow screen, and a third
line did not fit the band of the complete screen.

**Checked.** 18 new tests and 18 breaks on purpose. Two got through at first, hidden by a
test that was already failing; both tests were mended. The first full gate was red: the
teeth had bloody roots, and that red is the blood's alone. They are clean now. Every recorded clear run still
reaches its door.

**Not verified.** Whether three for a guard is right, and whether they land where one can
get at them. There is nothing to buy yet: that is U5.

**Also today.** 0.3.0 is on Google Play's internal track, as a draft.

**Try on the phone.** Chapter I: kill two guards, then decide whether to walk back.

## U2 — Different ways to kill (2026-12-23)

**Built.** How a foe dies decides what he pays: a new way more, the same again less, and
the word over the body says so. Three different ways in a row are FURY: the blade burns and
the next blow finishes anybody but the King and the goose. The rules are in
[`loop.md`](loop.md).

![A new way, FURY, and what it is for](fury.png)

**Found by looking.** The words stood half as large again as meant, since the adventure's
camera is closer than the HUD, and FURY was explained on top of the word that made it.

**Checked.** 20 new tests and 24 breaks on purpose. Four got through at first: one was code
that did nothing and is gone, three needed a better test. The recorded clear runs of the
chapters still reach their doors.

**Not verified.** Whether anybody fights differently because of it.

**Try on the phone.** Chapter I has two guards on the way: cut one, and plunge onto the other.

## U3 — The first six gifts (2026-12-23)

**Built.** Between two Endless ruins the prince is offered three gifts and takes one. They
change how he fights and never how he moves, and a death takes them all. The list is in
[`loop.md`](loop.md).

![The page, and what he holds in the next ruin](gifts.png)

**Not as planned.** "Heads explode" was built as a burst and taken out: in 60 ruins no two
of 284 foes stand close enough for it. Two different kills for FURY took its place, and the
skipping blade can be caught, so that it is of use against one guard.

**Found by a test.** The descriptions were too long to stand beside the thumb on the
narrowest screen. All of them are shorter now.

**Checked.** 20 new tests and 32 breaks on purpose; four got through at first and have
better tests now. The same seed offers the same three.

**Not verified.** Whether the choice is hard, and whether losing everything is fair.

**Try on the phone.** Endless, three ruins deep, without RESTART RUIN.

## U4 — The other gifts and three curses (2026-12-23)

**Built.** Six more gifts, three of them cursed: one heart for double teeth, one hit for
everybody, or a purse that no torch fills. The list is in [`loop.md`](loop.md). The pause
menu says what he holds. The title screen now shows the version.

![Two offers with curses, and the pause menu](curses.png)

**Found by looking.** The lesson about the last straw stayed up after the blow was spent.

**Checked.** A bot played all 58 pairs that can be held together: 122 kills, 18 deaths, and
no pair broke the other. 13 new tests and 30 breaks
on purpose; two got through at first and are tested now.

**Not verified.** Whether anybody takes a curse, and whether double is enough for it. Prices
come in U8.

**Try on the phone.** Take the first curse you are offered.

## Day 15 — Seven pictures (2026-12-23)

**Built.** One still for each world of the second journey, display included, and a page for
each in [`art-direction.md`](art-direction.md). `tools/world_studies/` computes them: pixels
for 1992, a small renderer with that year's mistakes for 2000, a ray marcher for the Lake
and the Moon.

**Found by looking.** On the Moon half of each fighter vanished into the sky, so they keep a
line round them. China's fighters are too small to play on a phone from that far off.

**Checked.** All seven side by side at phone size, in colour and in grey.

**Not verified.** The test from the bible: whether somebody puts them in the order of their
years without being told. And they are stills; none of them has been moved yet.

**The owner's answer, the same evening.** Yes to the Comic, China, Egypt, City Night and the
Moon. No to Underwater. The Lake has to change: figures and scene "must be highest,
ultrarealistic movie theater like".

## S1 — A relay that can stand in the open (2026-12-23)

**Built.** Limits on everything a stranger can do to the relay, a log of counts only, and
a load tool. The table and the numbers are in [`server.md`](server.md).

**Found by building.** The plan said the relay carries any version of the game. It did not:
a room asked for in another version was dropped in silence, so the next protocol bump would
have locked everybody out who had not updated, or everybody who had.

**Found by measuring.** Two hundred duels fill a core. The plan's number was a guess; the
limit is now 120, which is what stays quick.

**Checked.** 23 tests, over real sockets where it matters, each limit broken on purpose
once. One of them had been green for the wrong reason: the player who stopped reading was
cut off for his silence.

**Not verified.** Anything over a real network, and the limit per address, which is S3's.

## The Comic, playable (2026-12-23)

**Built.** The first level of the second journey, behind a new row on the title screen. Eight
panels, one that tips over, words that stand where somebody fell, the Inker twice,
a combo star, balloons, and Gerald's head at a broken mirror. What it settled is in
[`journey.md`](journey.md).

![Four moments of the Comic](comic.png)

**Found by looking.** Captions lay under the hearts, so they moved into the ground. The last
Inker could be walked past; the mirror now stands on a step he does not climb.

**Checked.** A machine player that only reads floor and guards finishes it in 50 seconds with
one death and all eight killed. 20 new tests; nine things broken on purpose, all caught.

**Not verified.** Whether it is fun. It has no music and no sounds of its own yet, and the
opening scene with Gerald and the mirror is not built.

**Try on the phone.** Second Journey, I.

## China, playable (2026-12-24)

**Built.** Two rope bridges that fall behind him, wind in three beats, a monk who never
strikes, swordsmen in straw hats, blood in brush strokes that stay on the paper. No display.
What it settled is in [`journey.md`](journey.md).

![Four moments of China](china.png)

**Found by looking.** The birds flew above the picture.

**Found by the gate.** The Comic was red at first: the Inker had no line in the obituaries and
no row in the bestiary's table, its save went round the sandbox, and it stopped the clock by
itself. All four guards were right.

**Checked.** The machine player finishes it in 37 seconds without dying. 10 new tests; ten
breaks on purpose. One was not caught, because the line it broke did nothing; it is gone.

**Not verified.** Whether waiting for the wind is quiet or only slow. No music yet, which here
is one instrument and matters most.

**Try on the phone.** Second Journey, II.

## The Moon, playable (2026-12-24)

**Built.** White, black and a third of the weight: jumps of eight tiles, floors that build
themselves, an astronaut who leaps, blood in round drops that hang, a voice in place of a
display, and Gerald's last two endings. What it settled is in [`journey.md`](journey.md).

![Four moments of the Moon](moon.png)

**Found by looking.** The voice stopped in the middle of a sentence, because the display is
only drawn when it is told something. The Comic's star had the same fault.

**Checked.** Finished by the machine player in 45 seconds. 17 new tests, eleven breaks on
purpose; one got through at first. On Earth every number is what it was.

**Not verified.** Whether floating is fun, and the frame cost of the last pass on a phone.

**Try on the phone.** Second Journey, VI.

## A sound for each world (2026-12-24)

**Built.** The Comic, China and the Moon each have music, a second layer for fights, and an
air in place of the city's wind ([`audio.md`](audio.md#a-worlds-own-score)).

**Found by measuring.** The first Moon was the loudest of the three, and a wounded guard
could hardly be heard over the Comic. Both are quieter now.

**Checked.** Seven tests, seven breaks on purpose. The test for clicks hears a badly cut
noise loop only when its two ends differ.

**Not verified.** How any of it sounds. This machine has no speakers. The footsteps are
still those of the city.

**Try on the phone.** Second Journey, with sound.

## S2: find a duel (2026-12-24)

**Built.** FIND A DUEL in the online lobby: wait on the relay, be paired with anybody else
who waits, and fight the computer until then. The steadier connection hosts. How it works
is in [`netplay.md`](netplay.md#finding-a-duel). Still no public relay.

**Not as planned.** The page says how many are on the relay, not how many wait: two who
wait are paired at once. The computer is offered at once, not after 20 seconds.

**Found by measuring.** The Clockwork Well can report a desync on a busy computer, and did
before this. The cause is the engine's floor contact, 0.005 px, put right by the next
snapshot. One fix was tried, was worse, and is not in ([`netplay.md`](netplay.md)).

**Checked.** Two real processes, one killed and one asleep. 37 breaks on purpose; four got
through at first and have better tests now.

**Not verified.** A real network, a phone, a browser, and the bell by ear.

## U5: the dentist (2026-12-24)

**Built.** A row on the title screen, his page, and five swords for teeth. Each gives one
thing and takes another; none changes how the prince moves. What they do and cost is in
[`loop.md`](loop.md#what-u5-settled).

**Found by looking.** Two of his lines ran out of their card.

**Checked.** The machine player finished the Comic, China and the Moon with each of the
four, without a death. Twelve tests, ten breaks on purpose; one got through at first.

**Not verified.** The first journey was not played with each sword, only its proofs, which
no sword touches. Prices are guesses. His page does not open between ruins yet.

**Try on the phone.** THE DENTIST. You need 40 teeth for the first one.

## China without the stutter, and 0.4.0 (2026-12-24)

**Found by the owner on the phone.** China stuttered at every kill. Each kill's ink stayed
on the paper as five hundred lines and circles, and all of it was drawn again in every
frame while the next blood flew.

**Built.** `Daub`: what has dried is one shape for the renderer. Strokes in China and the
stains on the floor of the Comic and China use it. It looks as it did.

**Checked.** After nine kills on this desktop: 372 draw calls instead of 4,957, and 5 ms of
drawing work instead of 54. A test fails when dry ink is drawn again.

**Not verified.** The phone. The Moon's blood hangs in the air for good and is still drawn
piece by piece, up to 160 balls, so it can cost more than it should.

**Try on the phone.** China, and kill everybody.

## No words at a kill, and no jokes (2026-12-24)

**Asked for by the owner:** the humour is not to their taste, and text at a kill can go;
the Comic keeps its own.

**Built.** Outside the Comic no kill writes anything, in the adventure, Endless or the
duel. Jokes are gone from Gerald, the Moon's voice, gifts, cabinet, signs and the first
questions. DEATHS is names and counts.

**Checked.** `test_kill_is_silent.gd` kills in every way it can and fails on any letter;
the Comic is its control. Eight breaks on purpose, all seen.

**Not verified.** FURY is only a lit blade now, and nothing explains it. The pictures in
`world.md` and `secrets.md` still show old words.

## Coins and the armoury (2026-12-24)

**Asked for by the owner:** no teeth but coins, and swords worth looking at.

**Built.** Coins in every place teeth were, with the same amounts. The armoury instead of
the dentist: seven swords, the chosen one large, with what it gives and takes. Two are new,
a katana and a flamberge ([`loop.md`](loop.md#what-u5-settled)). A purse from before keeps
its balance and its swords.

![The seven swords in five looks](swords.png)

**Checked.** Old saves, prices, each sword's give and take, and a chapter with each. A
dozen breaks on purpose; the first test of the coin's hole saw nothing and was mended.

**Not verified.** Prices, and how the new swords feel. The duel's swords are the old ones.

## Thirteen strokes (2026-12-24)

**Asked for by the owner:** the sword should be more elegant and versatile; it always felt
like one move.

**Built.** Thirteen strokes for the prince: a phrase of cut, backhand and turn when SWORD is
pressed again, and others from a run, crouched, after a parry, out of a roll and in the air.
The guards have a second cut under the same warning. The duel's three thrusts have a body
each.

**Checked.** No number of the fight changed: time, reach, damage and warning are what they
were, and the machine player's runs are the same to the kill. Eleven breaks on purpose.

**Not verified.** By hand, on a phone. The turn is only three or four frames long.

## A menu that belongs to no world (2026-12-24)

**Asked for by the owner:** the menu looks too much like City Night, and the worlds are now
very different.

**Built.** One clean frame for every page: graphite, off-white, one red, a plain face. The
worlds are the pictures in it. Both journeys are a band of pictures. The other direction, a
menu in each world's own style, was drawn too and is in `docs/ui-directions.png`. The armoury
was put into the same frame while merging.

**Checked.** Every page on rendered frames, eleven breaks on purpose.

**Not verified.** On a phone, with a gamepad in hand, and how long the title takes to start.

## The relay goes up: S3 (2026-12-24)

**Asked for by the owner:** "bring it online".

**Built.** A relay behind a web server with a certificate, as the app's default address.
`tools/server/` holds what it runs from; `docs/server.md`, *Running it*, says how to update,
stop and remove it. The privacy page changed with it.

**Checked.** Two copies of the game fought through the public address. Limits per address
and the 15 seconds for silence hold there. The machine's other sites answer as before.

**Played.** The owner on a phone against the computer opponent waiting on the relay: 78
seconds, 76 ms, smooth and prompt. Five snapshots in some two thousand disagreed and healed;
the screen said SIMULATIONS DIVERGED for the rest of the match, and now says so only when it
lasts.

**Not verified.** Two phones on two mobile networks.

## China in six parts (2026-12-24)

**Asked for by the owner:** China and the Comic about as long as the Adventure.

**Built.** The river, the bamboo, the hanging scroll, the rain and the snow, each with a
mechanism and a sheet of its own, two new foes, and the Master at the end. A world of
several parts opens on the page of worlds and keeps its records there.

**Checked.** Every part finished by the machine player without a death, 340 s in all. No
part can be finished with its mechanism taken out. About fifty breaks on purpose.

**Not verified.** On a phone: the river's mirror costs the most by far. Difficulty.

## The Lake (2026-12-24)

**Asked for by the owner:** figures and scene "must be highest, ultrarealistic".

**Built.** A new key picture and the level. Place and figures are path-traced from CC0 models
and shown as pictures, looked up by the game's own poses; 5.8 MB in the app
([`world-lake.md`](world-lake.md)).

**Checked.** Ten tests of its own, each seen to fail; the machine player finishes it in 42 s.

**Not verified.** Speed and memory on a phone, the sound, and play by hand.

## The Comic in six pages (2026-12-24)

**Built.** A strip, a page to cut up, a house front, a pencil drawing, a misprint, and one
picture with the man who drew them. Each has a rule of its own; the last is a fight in four
parts.

**Checked.** The machine player clears every page without a death, 40 to 82 seconds each.

**Not verified.** A phone, touch, how hard the last fight is for a person, and the sound.

## The Lake's camera and its monk (2026-12-24)

**Built.** The camera comes near in a fight, goes far back on the ice, and blurred branches
pass before it. He is a monk now: filmed again in 321 poses instead of 176, with a step whose
foot stays where it is put, cuts that come from the hips, both hands on the heavy ones, and
sparks that are threads. The guards were filmed again with him, 60 poses.

**Checked.** Sixteen new tests, each seen to fail.

The opening is five and a half seconds of film: mountains that turn out to be their mirror, and
the way through the mist to him. It is in an exported build, and any press ends it.

**Not verified.** A phone, and play by hand (`playtest.md`).

## One journey (2026-12-24)

**Built.** The Last Light is the first world of the Adventure, and the title screen has one
line for it. Saves stay in the two files they are in; CONTINUE remembers the world.

**Checked.** Thirteen new tests, with files as 0.6.0 writes them.

**Not verified.** An update over a real save on a phone.

## Endless in China and the Comic (2026-12-24)

**Built.** ENDLESS asks where: the ruins, China or the Comic, each with its record. The levels
are made of the world's own things and foes, three kinds of page to a world, and more of them
come in with depth. The ruins are what they were, seed for seed.

**Checked.** 500 levels proved; the machine player clears 18 of 18 without a death. On a
desktop a level takes 0.05 to 0.3 seconds to make, 0.7 at worst.

**Not verified.** A phone, and play by hand.

## 0.7.0, and the Lake gliding (2026-12-24)

**Released.** 0.7.0, and 0.7.1 with what is built below, to production on Google Play, with new
pictures and words in two languages.

**Built.** After the owner saw the film: the monk's stride is longer and his head level, moves
come up over each other, the camera starts and stops slowly, and the Lake has a sound of its own:
chords, a hall, a softer tread (`world-lake.md`).

**Checked.** Six new tests, each seen to fail.

**Not verified.** How it sounds: nobody here can listen. A phone.

## Cameras (2026-12-25)

**Built.** Three more films at the Lake, each a few seconds and shown once: the ice from below,
past his shoulder to the last two, and the mirror. In play its camera goes round him on four
stretches and round the last man down. The Comic is cut, with a panel for the last
blow; China comes down to him from the empty paper and pans on when he rests; the Moon stands
still until he is about to leave the picture.

**Checked.** Seventeen new tests, each seen to fail. A run of each world looked at, picture by
picture.

**Not verified.** A phone, and whether a cut in a fight disturbs.

## 0.8.0: three longer worlds (2026-12-25)

**Built.** The Comic and China longer in every part, the climbs by a quarter to a half and most
others by two thirds or more, each part's own idea carried further and with far more to see. The Moon in six parts, a Keeper at its end, and the choice about Gerald
moved there. Blood in China in seven figures of the brush (`InkBlood`), after the owner saw the
same one at every kill. Best times belong to an edition of a world and start anew.

**Found on the way.** Gerald waited to the left of every mirror, and where one comes from the
right a blow could not reach him: one of the two endings could not be had. A test left another
journey chosen for the next; `death_watch.gd` fails that now. The machine player had passed the
wind of the Cliffs by luck and waits for it now.

**Not verified.** A phone, and a person's hands.

## China, emptier again (2026-12-25)

**Changed**, after the owner played 0.8.0. The sheets are those of 0.7.1 again, under the longer
levels. The camera keeps one distance and does not pan on. Birds and flakes go past at the
pace of their depth. No snow falls from boughs; a low step of rock stands where one was needed. The
credits have a long thank-you that rolls.

**Not verified.** A phone.

## One page for worlds and levels (2026-12-26)

**Changed**, after the owner found the menu hard to navigate. Worlds along the top, the levels of
the chosen one in a list under them; a world is switched to and never opened. Worlds that are
not built are gone from the page. A finger is a tap, a swipe or a drag only once it is lifted or
has moved, on this page and on Endless.

**Not verified.** A phone, and a real thumb.

## 0.8.1 (2026-12-26)

**Released** to production on Google Play from 7babebe (code 801), at the owner's word: the page
of worlds and levels, the calmer China, the rolling credits. The store's text and pictures stay.
