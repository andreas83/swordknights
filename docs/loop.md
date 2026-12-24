# Action, reward, upgrade

The plan for giving a kill a consequence. Built so far: **U1, the coins**, **U2, the
ways to kill**, and **U3 and U4, the twelve gifts**, each with what it settled below. It is sessions U1 to U8
of [`fortnight.md`](fortnight.md), after day 14 and before the worlds of
[`journey.md`](journey.md), so that every world is built with it.

**Why.** Today a kill earns nothing, a relic is one heart and a number, and Endless goes
deeper with an unchanged prince.

**Decided by the owner, 2026-12-23:** some upgrades last one run and others are
permanent; the currency is coins (teeth until 2026-12-24); upgrades count **everywhere,
the duel against people included**; it is built before the worlds. Names, prices and lists below are proposals.

| Loop | Action | Reward | Upgrade |
| --- | --- | --- | --- |
| seconds | kill in different ways | coins; a new way pays more, the same way again pays less | three different kills in a row: the next blow is an execution (FURY) |
| minutes | clear a ruin or a chapter | pick 1 of 3 gifts (Endless) | the prince changes for this run |
| days | bounties, relics, trophies | coins | swords and habits from the armoury, kept for good |

## Coins

- They fly out of a killed foe, lie where they fall, and are picked up by walking over
  them. The same coins under every blood setting.
- Carried coins are safe at a torch or a door. Dying loses the ones since then: go on, or
  turn back and bank them?
- A foe that comes back after your death pays nothing again. A cleared chapter pays half.
- Sparing people pays too: guards on strike leave an envelope at the exit.
- Relics keep their heart, and also pay a handful of coins at the door.

### What U1 settled

`Coins` throws and counts them, `Purse` keeps them. A foe says what it is worth when it
is made (`Foe.worth`): a guard or an owl 3, a Caracal 4, a Bastion or a Glassbearer 5, the
goose 8, the King 20. A boss's summons pay nothing, or he would be worth farming.

- *Any* torch makes them safe, also one long passed; the checkpoint still only moves on.
- A post that has paid is remembered with the purse until its chapter is finished, so
  neither RESTART nor leaving and coming back lets anybody be paid for twice.
- A death leaves on the floor what was not yet picked up.
- At the door: 3 for each relic held, 10 in the envelope, half of both in a chapter
  already finished.
- They were teeth until the owner asked for coins instead. The amounts and the rules are
  what they were. A purse saved with teeth in it is read as one with as many coins
  (`Purse._carry_over()`).
- A coin has a rim, a lit face and a square hole. The hole is what says money where a world
  has no gold, on China's paper and in the Moon's black and white. It turns over as it
  flies, and one that lies turns over now and then.
- They are thrown to the side that has a floor. One that falls into a pit all the same is
  gone.

## Different ways to kill

What U2 settled. `KillWays` hears every death, knows what it was, and pays for it. It writes
nothing: the owner wants no text at a kill (2026-12-24, [`ui.md`](ui.md)).

| The kill | pays | for a guard, worth 3 |
| --- | --- | --- |
| a way not used for the last two | half as much again | 5 |
| the first, or the one before last | what he is worth | 3 |
| the same as the last one | a third less | 2 |
| an execution | double | 6 |

- The ways: a cut, a cut from the air, a plunge, a stomp, his own shot, a thrown sword; a
  cut within 1.6 seconds of a parry, of a kick or of being hit by a head; and falling off
  the level, which only a cat does.
- Three different ones in a row make **FURY**, a name the player never reads. The blade burns,
  a small lit blade stands in the corner, and the next blow that
  wounds somebody finishes him. A blow that a shield turns does not spend it.
- The King, the Master at the end of China, the hand at the end of the Comic and the goose
  cannot be finished that way (`Foe.kneels`). They pay what they
  are worth and are no part of the row.
- One that has already paid, or a King's helper, still counts for the row.
- A death or an execution empties the row. It is not saved and does not go from one ruin
  to the next.

## Gifts

In Endless, lost on death; about twelve, three of them cursed. They are drawn from the
descent's seed, so a seed still replays. For example: the thrown sword bounces once; heads
explode; a parried bolt comes back twice as hard; a body knocks over whoever it lands on;
the first death in each ruin is forgiven. Cursed: double coins, but one heart.

### What U3 settled

`Gifts` is the list and who holds what, `GiftRules` what each does in a fight, `GiftPage`
the page between two ruins. Three are offered, one is taken, or none.

| Gift | What it does |
| --- | --- |
| Skipping Blade | a throw comes back once off whoever or whatever it meets; standing in its way he catches it, and has not been unarmed for long |
| Tempered Blade | two different ways in a row are FURY, not three |
| Biting Parry | turning a cut wounds him, a shot sent back wounds twice; he is knocked away, so the riposte is harder |
| Sharp Heel | the dive kick wounds, as well as rocking |
| Second Life | the first death in each ruin takes neither the gifts nor the coins in the hand |
| Blood Harvest | an execution (FURY) heals a heart |

- **A gift has to be good against one foe at a time.** In 60 ruins with 284 foes no two
  were posted within 40 pixels of each other, and four within 96. "Heads explode" was built
  as a burst that wounds whoever stands beside the dead, and taken out again: it would never
  have hit anybody. The same goes for "a body knocks over whoever it lands on". Both need
  ruins with foes in company, or a world of the second journey.
- The ruins have no foe that shoots, so half of Biting Parry waits for one there. In the
  Comic there is the Crier.
- The offer is drawn from the first seed and the depth. What he holds is passed over, so
  the same seed with the same choices is the same descent.
- A death takes them all, in the middle of a ruin too. Restarting a ruin does not.
- A shield turns a gift's wound like any other, and a gift's kill never spends FURY.

### Three places

Endless is played in the ruins, in China or in the Comic (`EndlessPlace`), chosen on a page
between the title screen and the run (`EndlessSelect`). It opens on the place played last.
What the levels are made of is in docs/level-generation.md, "Endless in a world".

- **Everything of the loop is the same in all three:** the offer between two levels, coins,
  ways to kill, what a death takes. The offer follows from the first seed and the depth, in
  every place alike.
- **A record for each place.** They share `user://endless.cfg`, a section each; the ruins'
  is still `[endless]`, so a record from before is theirs.
- A level is a RUIN, a PART or a PAGE on the display. Nobody waits at the end of a made-up
  part or page: Gerald's lines belong to the six made by hand.

### What U4 settled

| Gift | What it does |
| --- | --- |
| Lodestone | coins within 120 pixels fly to him, through stone and out of pits |
| Blood Price | a hit takes five of the coins he carries and no heart; with fewer than five it hurts as usual |
| Last Stand | the hit that leaves him one heart gives him FURY |
| **Cursed Crown** | every kill pays double; he has one heart |
| **Cursed Edge** | every wound kills, a parry's and a kick's too if he has those gifts; he has one heart |
| **Cursed Purse** | every kill pays double; a torch keeps nothing, only the door does |

- One curse at a time, so nothing pays more than double.
- A gift that would do nothing beside what he holds is not offered: no healing and no Last
  Stand with one heart, nothing about FURY when every hit kills (`Gifts.quarrels()`).
- A curse goes with the other gifts, at the death that takes them.
- With the Edge a kill still counts as what it was, a plunge or a riposte. It is not an
  execution.
- Blood Price pays for a hit, not for a fall or for spikes.
- More gifts in the list means that a seed offers other things than it did before. A seed
  replays within one version of the game.
- A bot plays each of the 58 pairs that can be held at once (`test_gift_pairs.gd`). It
  shows that no two break each other, not that they are fair.

## The armoury

Permanent. Its page opens from the title screen. It was a dentist's, who bought teeth; the
owner wanted neither the joke nor the look of the swords (2026-12-24).

- **Swords**, one worn: seven, below.
- **Habits**, two worn, about six: up again faster but a shorter roll; a second pommel; and
  so on.
- **Bounties**, three at a time, replaced when done. "Two guards with one head." "A chapter
  without a scratch."
- The first purchase after about ten minutes, everything after six to eight hours.

### What U5 settled

`Swords` is the table, `Purse` keeps what is owned and worn, `ArmouryPage` is the page,
`SwordArt` draws every sword and `SwordBrush` says with what.

| Sword | Coins | Gives | Takes |
| --- | --- | --- | --- |
| arming sword | 0 | | |
| rapier | 40 | reaches 20 px instead of 14 | 0.16 s longer to come back |
| falchion | 60 | a swing at a Bastion's shield opens it, as a kick does | reaches 11 px |
| chain blade | 90 | a throw comes straight back | flies half as far |
| swordbreaker | 120 | the parry holds half as long again | and takes as much longer; reaches 11 px |
| katana | 150 | ready again 0.045 s sooner after a swing | a throw flies half as far |
| flamberge | 180 | reaches 24 px | 0.16 s longer to come back; the parry holds 0.6 as long |

- The live part of a swing is the same for all of them: one guard, one timing to learn. The
  katana gives back only time after it.
- The falchion has the numbers of the cleaver there was before, and the swordbreaker the
  umbrella's. Whoever had bought one of those owns the other now (`Swords.ONCE`).
- **One drawing for the shop, the hand and the floor.** A sword bought for its looks has to
  be the one that is then in the hand. The outline is a function of how far along the blade
  one is, so it can be drawn eleven units long or two hundred; large, it also gets the light
  on the guard, the lip of the fuller and the links of the chain.
- **The shape is the sword's and the paint is the world's** (`FigureStyle.sword_brush()`).
  The Comic puts its line round it, China draws it in ink without one, the Moon cuts the
  fuller into white steel in black.
- In the hand a blade is about twice as thick as it should be. A true one would be a hair.
- A sword is worn from the next chapter or ruin on, in both journeys and in Endless. The
  duel gets its kits in U7, and until then its two swords look as they did.
- Prices are guesses until real runs have been counted (U8).
- The page does not yet open from the chapter select or between ruins.

![The seven, in the hand, in four worlds](swords.png)

## Rules

- **No upgrade changes running, jumping, falling or grabbing.** Every level and every strip
  is proved for those numbers.
- An upgrade changes how you play and gives something up. No plain "+10 % damage".
- No daily login, no waiting, no real money, no random boxes.
- Nothing bought is needed to finish any level.

## In the duel

- Each fighter already owns a `DuelTuning`. A **kit** (one sword, two habits) turns the
  default into that fighter's own. It is fixed for the match and shown to both players
  before it starts.
- Two people on one phone or keyboard choose from the same shelf. The computer wears as
  many upgrades as its opponent.
- Online the kit travels in HELLO and WELCOME, is checked against known ids and is part of
  the checksum; `NetProtocol.VERSION` goes up. Unlike a look, an unknown kit refuses the
  match.
- What a kit adds beyond numbers is simulation: snapshot, checksum, known to the CPU.
- The three slots limit how far ahead a long-time player can be. Target: over many computer
  bouts no kit wins more than 60 % against the plain one.
- **Known limit:** a changed app can claim a kit it never bought. Accepted, because there
  is no ranking. [`server.md`](server.md) has to say the same if a ranking is ever wanted.

## How it is built

In files of its own, because `scripts/duel/fighter.gd`, `scripts/duel/duel_brain.gd` and
`scripts/player/player.gd` are near the limit of 1,000 lines: the purse (a save, through
`UserData.at()`), the kit, the coins, the count of different kills, the gifts, and a page
each for gifts and armoury. The hooks exist: `Foe.defeated`, `Game.guard_fell`,
`Game.checkpoint_taken`, `Game.level_completed` and `GeneratedGame._descend()`.
[`ui.md`](ui.md) says the game keeps no score; U1 changes that passage.

| Session | Work | Done when |
| --- | --- | --- |
| U1, *built* | coins: drop, pick up, bank, HUD | every foe pays; all frozen clear runs unchanged |
| U2, *built* | kill variety and FURY | a new way pays more, and the row is seen |
| U3, *built* | choosing a gift between ruins, the first six | the same seed offers the same gifts |
| U4, *built* | the other gifts, the curses | every gift seen in rendered frames, every pair played by a bot |
| U5, *built* | the armoury, and the swords in the Adventure | every chapter still finishes with every sword |
| U6 | habits and bounties | each bounty can be done, and a test proves it |
| U7 | kits in the duel, local and online | snapshot round trip exact, protocol raised, a foreign kit refused |
| U8 | the computer uses and answers them; balance | no kit over 60 %; prices checked against real runs |
