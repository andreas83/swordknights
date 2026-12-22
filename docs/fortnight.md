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
7. **Log** in `docs/fortnight.md`, at most 15 lines: what was built, how to see it, what was not verified, questions for the owner.

**Hard rules**
- Stop at two hours. Unfinished work goes to a local branch `wip/day-N`; `main` stays green. Gate red after two honest attempts: do not push, log why.
- Nobody is there to answer. Take the option this plan implies, log it under *For the owner*, go on. Do not buy, sign up, publish elsewhere, change repo settings or CI secrets, or delete anything you did not make.
- Never commit `.agents/`, `.claude/skills/` or `skills-lock.json`. No model names in commits or comments. No personal details in anything sent out.
- Run independent work in parallel. Keep measuring scripts to about a minute. Never skip a test to save time.
- Violence is between adult fighters and monsters. No sexual content, no children, no real people.

## Technical guardrails

- **Duel moves are simulation**: deterministic, in `write_state()`, `read_state()` and `checksum()`, and known to the CPU. Append new `Fighter.State` values **after `RISING`** (ordinals travel in the snapshot). Reuse `state_frame` and `_commit`. Flag bits 3–7 and 28–31 of the fighter's flags word are free (3 has been taken by day 5).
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
stand on a sword and pull down, then THROW.

**For the owner.** An execution takes a sweep and a sword within reach, so it will
be rare. Should an empty hand be able to take the victim's own sword for it? The
computer neither does it on purpose nor escapes on purpose until day 6.
