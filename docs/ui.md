# Interface and typography

There are two sets of type and tone, and which one is used says where the player
is.

- **In a level or a duel** the words belong to the place. The game's own face is
  **Alcazar**, a bitmap typeface drawn by `tools/generate_font.py`, in the theme's
  palette (`UiFont`, `Palette`); a world with a design of its own letters its own.
- **On a page** -- the title, the chapters, the settings, the pause menu -- they
  belong to no place. One plain face, one grey wall, one red mark (`UiType`,
  `UiTone`), and the places hang on the wall as pictures (*The navigation*, below).

The specimen sheet is `docs/typography.png` — the face at the size it is
actually set at, magnified, and before/after of every screen.

---

## The navigation

The pages used to be built out of the title's city: its sky, its wash, a lintel, a
balustrade, Alcazar over all of it. That was right while the game was one place. Then
other worlds brought a printed comic, an ink scroll and a one-bit moon, and a
menu dressed as the Alcazar at night said something untrue about every one of them.

Two ways out were drawn as whole screens before one was chosen:

![Above, the clean navigation: the title and the page of worlds. Below, the navigation in each world's own style](ui-directions.png)

- **The navigation takes on the world last played**: its backdrop, its lettering, its
  boxes. Handsome one at a time. But the words lie on the picture, and every picture
  is busy somewhere else -- China's cliffs, the Moon's ground, the city's windows ran
  under the rows -- so each world wants its own arrangement of the same list, its own
  touch targets and its own tests, and each new world another. And it shows one world
  at a time, which hides the thing it is meant to celebrate.
- **One clean navigation that belongs to no world**, with the worlds as large
  pictures. This is the one built. A picture shows more of a place than a border in
  its style does, six side by side show how different they are, the words are always
  on the same plain ground, and a new world costs one picture.

The rules that follow from it:

- **Tones** come from `themes/navigation/tones.json` through `UiTone` and are the same
  in every theme (`tests/unit/test_menu_pictures.gd`). Red (`mark`) means *this one is
  chosen* or *press here* and nothing else.
- **Type** is `UiType`: the engine's own outline face, in the three cuts `UiFont`
  names, drawn at the screen's resolution rather than the canvas's. Not Alcazar, which
  is The Last Light's voice. The one word still in Alcazar is SWORDKNIGHTS on the
  title: it is the game's name as a mark, not a line of the menu.
- **The frame** is `UiPage`: a heading at the top left, the list under it in a column
  184 units wide, a plate and a red bar on the chosen row, a hint at the foot, and
  the wall right of it. Rows run from the screen's edge to the wall and touch each
  other, so a thumb has no gap to miss into. On a 240-unit screen the column gives way
  to JUMP's corner.
- **The wall** is `MenuWall`. It is told what hangs where, loads a picture on the
  engine's loading thread the first time it is asked for, and fades from the old one
  to the new. Nothing waits for it: the title's list is up and works while its picture
  is still being read.
- **The pictures** are frames of the game (`MenuPictures`, `assets/menu/`), taken by
  `tools/menu_pictures.sh` without HUD and without blood, since a page is read by a
  player of any age. Not live scenes: six worlds are six worlds' shaders, and the
  title has to be there at once on a phone. The chapters, the strips and the ruin are
  taken in both themes. When a place comes to look different, run the tool for it and
  look at the result.
- **Words on a picture stand on a plate** of the ground's tone. There is no wash and
  no cast shadow on a page.

The same thumb buttons lie over play and over pages. Over a page they are drawn in the
page's tones and face.

---

## The face

Alcazar is a Latin **unicase** built on square-Kufic manners. It is invented,
not traced: no real script is imitated, only the posture is borrowed.

| | |
| --- | --- |
| Square counters | O, C, G, D are rectangles. At five pixels a curve is a lie, and the reference inscriptions are rectilinear anyway. |
| Terminal bars | C, E, S, Z, L, U close on a full-width horizontal. The long baseline bar is the loudest thing about the reference lettering. |
| Raised bars | A, B, E, F, G, H, P, R carry the crossbar one row above centre, so every letter stands on a long leg. |
| Flat apexes | A, M, W, V have no points; diagonals are steps. Both a Kufic cue and the only way a diagonal survives at five pixels. |
| Barred I, footed 1 | The alif-like stem closed top and bottom. |
| Dotted zero | `0` carries a centre pixel; `O` does not. They are otherwise the same rectangle. |

### Three cuts, not one scaled face

The viewport is 180 units tall. The difference between a five-pixel cap and a
seven-pixel cap is the difference between a readable hint and a smear, and
neither one is a title scaled down. So there are three drawings:

| Cut | Cap | Atlas | Used for |
| --- | --- | --- | --- |
| `UiFont.Cut.MICRO` | 5 px | `assets/font_alcazar_micro.*` | hints, readouts, button labels, captions |
| `UiFont.Cut.TEXT` | 7 px | `assets/font_alcazar_text.*` | menu rows, counters, settings labels |
| `UiFont.Cut.DISPLAY` | 14 px | `assets/font_alcazar_display.*` | the title, level cards, overlay titles |

MICRO is its own drawing on a 5×5 body — at that size every letter has to be
square, which is conveniently the most Kufic the face ever looks. DISPLAY is
the TEXT cut at double scale with one addition: every vertical stem that
reaches the baseline is stood on a one-pixel **spur**, while anything wider
than a stem (the terminal bars of C, E, L, S, Z, the bowl of D) stays flat.
That is what makes it a display cut rather than the small face enlarged.

There is no fourth size and there is no scaling. Asking for a point size that
is not a cut is how a bitmap face turns to mud.

### What is in it, and what is not

Present: `A–Z`, `0–9`, space, and `. , : ; - / ( ) ' " ! ? % +` plus the two
typographic marks the UI leans on, the middle dot `·` (U+00B7) and the em dash
`—` (U+2014). Lowercase is mapped onto the capitals in the `.fnt`, so a string
that forgot its `.to_upper()` still renders.

**Left out, deliberately:** true lowercase, accented letters, `@ # $ & * = _
| ~ ^ < > [ ] { } \`` and every currency symbol, and kerning pairs. Nothing in
the game prints them. `tests/ui_layout_test.gd` asserts that every character in
the documented set exists in all three cuts — a missing glyph renders as
nothing at all, which is invisible in a diff and obvious only to a player.

---

## The font pipeline

```
tools/generate_font.py          glyph tables -> atlas PNG + BMFont .fnt
    |
    v
assets/font_alcazar_{micro,text,display}.{png,fnt}
    |
    v   godot --headless --path . --import
FontFile resources
    |
    v
scripts/ui/ui_font.gd           the only thing that names those files
```

To rebuild:

```sh
python3 tools/generate_font.py
godot --headless --path . --import
```

Both the `.png` and the `.fnt` are committed, along with their `.import`
files. The `.fnt` is BMFont's text flavour, which Godot imports to a `FontFile`
with no further configuration.

> One trap, since it cost an hour: the `common` line must say
> `alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4` — the glyph lives in the alpha
> channel and the colour channels are "one". Declare the glyph as living in the
> colour channels and Godot builds each glyph out of a texture that is white
> everywhere, so every letter renders as a solid filled block.

### Adding a glyph

1. Open `tools/generate_font.py`. Add the character to the `TEXT` table as a
   list of seven `#`/`.` rows (eight if it descends below the baseline, like
   `,` and `Q`), and to the `MICRO` table as five rows (six with a descender).
   Widths are free; the advance is the drawn width plus one.
   The DISPLAY cut is derived from `TEXT`, so it needs nothing.
2. `python3 tools/generate_font.py` — it re-packs the atlas and rewrites the
   metrics. The atlas grows to the next power of two by itself.
3. `godot --headless --path . --import`.
4. Add the character to the `used` string in
   `tests/ui_layout_test.gd::_test_font_covers_the_game_strings`, so it stays
   present.
5. Look at it: `python3 tools/specimen_sheet.py docs/typography.png …` (see
   below) and read the sheet at 1:1.

Keep it rectilinear. A diagonal is a step, not a line, and the only diagonals
in the face are in `K N R V W X Y Z / %`.

---

## Layout rules

In `scripts/ui/`:

- `ui_font.gd` — Alcazar: the faces, measurement, and the only text-drawing call in
  play. `ui_type.gd` is the same three calls for a page.
- `ui_layout.gd` — every rectangle the interface is allowed to use.
- `ui_marks.gd` — the drawn parts: rules, lozenges, tallies, gauges, carets.
- `ui_page.gd`, `ui_tone.gd`, `menu_wall.gd`, `menu_pictures.gd` — a page's frame, tones
  and pictures (*The navigation*, above).

### Safe areas

`DisplayServer.get_display_safe_area()` reports **physical pixels**; the canvas
is in units. `UiLayout.safe(view)` does the conversion and returns the usable
rectangle. Chrome goes inside `UiLayout.content(view)`, which is that
rectangle pulled in by a 7-unit gutter.

Three things it does that a naive conversion does not:

- It clamps negative insets to zero. On desktop the "safe area" is the whole
  desktop, not the window, so the right inset comes out as a large negative
  number. Believing it pushed the touch buttons clean off the right edge.
- It refuses any single inset larger than `MAX_INSET` (22%) of the screen.
- It ignores a report with no area. Headless, Godot 4.8 gives a 64-pixel window
  and an empty safe area, which read as the largest inset allowed on two sides.

Never write a literal offset from a screen edge. `10.0` from the corner is
underneath the notch on half the phones sold since 2017.

### Variable width

The viewport is fixed-height with an **aspect-derived width**. In practice the
engine floors the canvas at the 320-unit base width — a 4:3 screen is
letterboxed rather than narrowed — and widens it from there, so the real range
is **320 to about 440 units** (21:9). Height is always 180.

Consequences:

- Centre on `UiLayout.safe(view)`, never on `160`.
- A page's list is `UiPage.column(view)`, on the left, and what a wider screen adds
  goes to the picture. A 440-unit-wide line of menu text is not a menu.
- A sentence that fits at 440 may not fit at 320. `UiFont.fit()` takes a list
  of phrasings, longest first, and returns the first that fits (`UiType.fit()` on a page). Use it for
  every hint line.
- `tests/ui_layout_test.gd` exercises the layout at 240, 320 and 440 units and
  asserts that the two extremes do not produce the same numbers.

### The reserved band

`UiLayout.banner(view)` is a 48-unit band across the middle of the safe area.
**It is the only place an overlay may put words.** Level title cards,
ESCAPED, round results, match results, the duel's round openings (with the
guard's hint under them) and the desync warning all live there and nowhere
else.

This is a promise to the level art: nothing will be written outside that band,
so the floor can be a row of spikes. `PAUSE TO QUIT` used to be printed across
them. Persistent duel hints now sit at the top centre, under the network line,
for the same reason.

What is said while a fight goes on is the exception, and is said at the top. The
duel's words (CAUGHT, TURNED, YOU REACH THE GATE) stand under the rope and its
hint. `UiLayout.lesson(view)` is the adventure's: a strip under the health marks,
for what a boss's phase says while the fight goes on (`Hud.show_lesson`). Across
the middle it covered the eyes it was telling the player to watch.

The title card and the complete overlay share the band, so only one is ever
drawn. The pause menu is not an overlay: it is a page (*The pause menu*,
below). Four rows do not fit in 48 units, and while it is open nothing of the
level is being read.

### The light

In play, everything obeys the same lighting law as the world (`docs/art-direction.md`):
the sun rakes in low from the left. So:

- Text takes a cast shadow one unit right and down, in ink —
  `UiFont.draw_text(..., shadow: 0.8)`. That is what lets a caption sit over a
  bright sky without a box behind it.
- A raised mark throws the same shadow (`UiMarks.CAST`).
- A carved recess is lit along its **lower and right** inner walls
  (`UiMarks.recess`), because those are the faces the sun reaches.

### Pixel grid

`UiFont.draw_text` rounds its origin to whole canvas units. A bitmap glyph on a
half unit samples between pixels and goes soft. If you draw type by any other
route, round it yourself.

---

## The screens

| Screen | File |
| --- | --- |
| Title screen | `scripts/ui/menu.gd`, `scenes/menu.tscn` |
| Settings | `scripts/ui/settings_panel.gd` |
| The first start's note: 18+, and how much blood | `scripts/ui/gore_note.gd` |
| Wardrobe | `scripts/ui/wardrobe_screen.gd`, `scripts/ui/figure_preview.gd`, `scenes/wardrobe.tscn` |
| Chapter select: the worlds, and the levels of one | `scripts/ui/chapter_select.gd`, `scenes/chapter_select.tscn` |
| Duel page | `scripts/ui/duel_select.gd`, `scripts/ui/duel_choice.gd`, `scenes/duel_select.tscn` |
| Level HUD, title and chapter cards, complete overlay | `scripts/ui/hud.gd` |
| The pause menu, in a level and in a duel | `scripts/ui/pause_menu.gd`; a level's rows and when it opens, `scripts/core/game_pause.gd` |
| The dawn's words | `scripts/campaign/ending_card.gd`, over `scripts/campaign/dawn_frame.gd` |
| Touch controls | `scripts/ui/touch_controls.gd`, `scripts/ui/touch_surface.gd` |
| Duel HUD | `scripts/duel/match_hud.gd` |

### Title screen

The name, one line about the chosen row, the list, and on the wall the place the row
leads to: the strip DUEL is set to, the built worlds of the ADVENTURE side by side, The
Last Light first, a ruin, China and the Comic for ENDLESS. A row that is no place -- the
wardrobe, the settings -- keeps the last one in less light, and a small gap sets those
rows apart from the ways to play.

The line about the chosen row has one slot, so moving the selection does not reflow
anything. Eight rows each with a caption is a wall of small type.

**Every row opens a page.** The title screen once had a row for each way to
duel — DUEL, DUEL VS CPU with EASY, MEDIUM and HARD stepped with left and
right in the caption slot, and DUEL ONLINE — three of eight rows for one mode,
and the only row on the screen that did two things. Now there is one DUEL, and
the way and the level are chosen on its own page, as the Adventure's chapter
is (*Duel page*, below). Left and right choose nothing on this screen; what they do
do is the title's own business (`scripts/ui/title_word.gd`, and
[`secrets.md`](secrets.md), which spoils it).

**The row pitch** is eighteen units at most and closes up when there are more rows
than that leaves room for (`MenuScene.ROW_HEIGHT`, `MIN_ROW_HEIGHT`).

**Rows can be tapped**, as on every page: a tap selects, a tap on the selected
row opens it. The list ignored every touch once, on the one screen a phone
always shows first. Only the touch counts, not the mouse click Godot emulates
from it, and a touch that is a thumb button's is the button's alone
(`TouchControls.claims()`); `tests/unit/test_title_taps.gd` holds all three,
and that no row lies under a thumb button.

**FEEL LAB is not on it in an exported build.** It is a tuning bench
(`docs/character.md`, *The feel lab*), and it sat between DUEL and WARDROBE
on the phone. `ModeRegistry` marks it `bench` and lists benches only on the
editor's own binary (`OS.has_feature("editor")`), not on a debug build: the
APK the owner plays is CI's debug export. So FEEL LAB is not on the phone,
and screenshots taken with the editor binary show it.

DUEL is the first row, where the cursor starts.

**CREDITS** is a page over the title like the settings
(`scripts/ui/credits_page.gd`): who made the game, and what the engine's
licence and the game's own ask to have named. The maker's line is the one that
does something: JUMP, or a tap on it, opens the site. Under it stands a long thank-you, and the
list rolls slowly to its end; up and down roll it by hand.

The hint stands on a plate at the foot of the picture, and not at all when the thumb
buttons are up: they are lettered and are the instruction at that point.

**The update plaque.** A development build (and only one: see
[`docs/ci.md`](ci.md#the-dev-channel-one-tap-updates-on-the-phone)) asks the
dev channel's `version.json` whether it has been superseded. If it has, a red
plate reading `UPDATE AVAILABLE · BUILD n` stands at the top left of the picture:
neither the list nor a touch button is there, and it is the one plate on the screen in
that colour. `MenuScene.CORNER_BUTTONS` keeps it clear of the pause and mute buttons, and
`UiType.fit()` shortens it to `UPDATE · BUILD n` or `BUILD n` if a screen is too narrow.
The version stands on a small plate in the same corner, under the notice when there is
one.

It is the one thing on the title screen that is **only touched**, never chosen
with the stick: it is not a way into the game and does not belong in the list
the stick walks. It is `PLAQUE_TOUCH` (24) units tall, about 9 mm on a phone held
sideways. Only the touch
event counts, not the mouse click Godot emulates from it, so one tap opens the
browser once. `tests/unit/test_menu_update.gd` holds both properties.

### The HUD answers

A count that silently changes in the corner is a count nobody saw change. So
the corner answers for `Hud.PULSE_TIME` (0.45 s): a relic gained pops the
lozenge two units larger and steps it back in whole units, the count lit; a
health mark lost stays lit and burns white for a few blinks before it goes
dark. A heart regained answers the same way, mirrored: the mark burns white
for the same blinks at the same rate and then stays lit, so the blink says
which mark changed and what is left afterwards says which way. Only a gain
pops and only a change burns — a restart or a respawn at a torch refills
health and resets counts, and `Game` reports it to `Hud.update_model()` as a
refill, which sets off nothing (`tests/unit/test_pickup_feedback.gd`,
`tests/unit/test_relic_heals.gd`).

A relic is worth a heart. At full health it is only a relic: it still counts
toward the tally on the complete screen, and at the door each is worth three
coins (below). The heart is never stored: a heal you could keep would make every
relic a reason to stand still in front of a guard. The heart comes back
through `Player.heal()`, which emits `healed`; `Game` refreshes the corner on
that and on `hurt`. Before, the corner heard only about deaths, so a hit that
did not kill left three marks lit and the loss flash never fired in play.

The relic itself answers in the world: it bursts into a star and six sparks for
`Relic.BURST_TIME` instead of vanishing, and is no longer collectable from the
moment it is taken, so standing in the burst cannot count it twice. Still no
hitstop on a pickup — `docs/feel.md` explains why.

### The coins in the corner

A coin and a number stand after the relics while the prince has any in his hand
(`Hud.update_coins()`), and not otherwise: there is nothing to read until there is
something to lose. One more lights the number for `PULSE_TIME`; a death blinks it
out; at a torch it becomes "23 SAFE", what is in the purse now, for
`BANKED_TIME`. The complete screen gets a line for
them only when the level paid something, and its band opens by twelve units to
hold a third line. The first coin of all is explained, once, in the lesson's
place: SAFE AT A TORCH OR A DOOR.

### No word for a kill

Nothing is written at a kill or because of one: no name for it, no praise, no number over
the body (the owner, 2026-12-24). What it paid flies out as coins and is counted in the
corner. After that count come two or three small squares while there is a row of different
kills (`KillWays`), and a small lit blade in their place when the next blow is an execution;
the prince's own blade burns as long. The one exception is the Comic, whose words are part of
its picture. `tests/unit/test_kill_is_silent.gd` listens to every line drawn while people die
(`UiFont.listener`) and fails for one with a letter in it.

### The tone

Sober and short, in every text outside the Comic: a caption says what a thing does, a hint is
true, a count is a count. No jokes.

### Between two ruins

TAKE ONE (`GiftPage`): the pause menu's list with other rows, so it is moved, tapped and
chosen from in the same way. Each row has a nine-pixel mark, a name and up to 21 letters of
what it does, which is what fits beside JUMP on a 240-unit screen. JUMP takes, SWORD goes
on without one, and so do PAUSE and Android's Back. What he holds stands down the left edge
here, and over the ruin's number while he plays. A cursed one is cut out of a lit plate and
has CURSED in its name. A mark does not say what it does, so the pause menu tells the gifts he
holds under its caption, one after the other.

### The armoury

`ArmouryPage`, a row on the title screen. The seven swords lie in a rack under the title,
each with its price, OWNED or WORN; LEFT and RIGHT (or UP and DOWN) go along it, a tap
chooses, and a tap on the chosen one is JUMP. The chosen one is shown as large as the page
is wide, over its own shadow, all of them at one scale: a flamberge is longer than a falchion
here because it is in the hand. It hangs a little, and every four seconds a light runs along
the blade. Under it GIVES and TAKES, always both. The foot of the page says what JUMP would
do, or how many coins are missing. With the thumbs up the words move to the left edge and
the purse moves in from the corner, because BACK, BUY, sound and pause are on the right.

### Chapter cards

A chapter of *The Last Light* opens on its card (`Hud.show_card()`, fed by
`Campaign.card()`), set in the reserved band over the picture, never in a
box:

```
            THE MIRROR TOWER          DISPLAY, paper, cast
        ◆════════  IV  ════════◆      the rule, broken for the numeral (TEXT)
           CATCH THE LAST LIGHT       TEXT, paper, cast
```

The numeral is set into a break in the rule, the way a book sets a
chapter's number into its ornament; drawn as a fourth line above the name it
read as a stray mark at 1:1, and two free-floating lozenges beside it read
as two more. The epigraph is paper, not gold: in `LIGHT` it vanished into the
Sun Terrace's balustrade, which is exactly the band it is set over.

**It is set in three strokes**, because a card that appears whole is a label
and one that arrives is a title: the rule opens from the middle as the wipe
lifts (`CARD_RULE_AT`, `CARD_RULE_OPEN`), the numeral and the name come up on
it, and the epigraph follows a beat later (`CARD_EPIGRAPH_AT`) as a line of
its own — read last, so it is the line that stays with you. It holds to
`CARD_HOLD` (4.4 s) and fades.

**The first press of any verb takes it away** (`SKIP_FADE`, a quarter of a
second, from wherever its fade had got to). The band is the middle of the
screen and so where the prince is; a card held over him through his first
jump would be covering the game to show its name. The press itself is never
taken — the jump happens, and the card is gone before the jump is at its
height (`tests/unit/test_title_cards.gd` times both). A press counts at once
and a hold does not — the jump that chose the chapter may still be down when
the card opens, and that one was not aimed at it — until the card has been
read (`CARD_READ`, 2.2 s): then a verb still held is play, so a player who ran
in through the wipe is not run under the card for its whole hold. A plain
level title (Endless, a
level played on its own) is the same card with only its name, timed as it
always was, and skippable the same way.

**The finale has its own card.** The Eclipse has no numeral of its own and
no epigraph — it is chapter V's last room, and what it is about is not said —
so its rule carries the one silhouette in the game that is a ring of light, a
black disc ringed with fire, where the numeral would be.

### A world's own display

A world may bring a `HudSkin`: it draws the corner, the opening card
and the lessons, or leaves any of them to the game. The pause menu and the complete screen
stay the game's own in every world so far. The Comic puts the hearts in a caption box and its
lessons in two more; the captions of its panels are set into the ground, because at the top
they lay under the hearts.

### Duel HUD

The rope hangs from the top of the content rectangle: five zone pips, the
initiative arrow in the leader's colour, and under them one MICRO line that
says what the arrow says (`ONE PUSHING WEST`, or `NEUTRAL`). That line is set
in paper, not in the seat's colour — crimson type on a crimson sky is
illegible, and the arrow already carries the colour. Under it, for an online
match, the network line, then the persistent hint; a hint wider than the safe
area breaks at its `  ·  ` separators rather than running off a 4:3 screen.

**Who is who, against the computer.** In VS CPU each end of the rope
carries a tag on the side of that seat's gate: `YOU` beside the west gate, and
`CPU` with its level under it beside the east, each with a lozenge in the
seat's colour on a rim of light (a crimson mark on a crimson sky is otherwise
no mark). The tags hug the rope, outside the arrow's tip, rather than the
screen's corners, because the top right corner is the pause and mute buttons'
on a phone; the second line is how the longest level, MEDIUM, still fits
inside them at 320 units. With tags up the line under the rope says only who
leads — `YOU LEAD`, `CPU LEADS` — since the arrow now points at the leader's
own tag, and a longer line runs into the tags' second lines. The band and the
result speak to the player: `YOU REACH THE GATE`, `YOU WIN`; the computer is `CPU`. The one-keyboard duel sets no tags and reads
as before.

What an event throws up — a catch, a turned sword, the gate — is set under the rope
at the text cut, never across the two fighters. A death throws up nothing, nor does
the initiative or the return that follows from it: the body, the arrow on the rope
and the column of light say those. `MatchHud.flash(text, terse)` takes a second, shorter
phrasing for the narrow screen. The result is the band plate with title, rule, how the
match was won and the hint. A desync takes the band over. The only things
drawn at the bottom are the two respawn rings, which are marks, not words.

### Settings

A sub-screen of the menu, not a mode: it is not something you play, and
`ModeRegistry` is the list of things you play. **`scripts/core/mode_registry.gd`
is unchanged.** The row and the page are called SETTINGS; they were SOUND
until the page gained a switch that is not about sound.

Master / music / SFX volume and mute, written through
`AudioDirector.set_volume()` and `AudioDirector.toggle_mute()`, both of which
persist to `user://audio.cfg` for themselves. The panel subscribes to
`AudioDirector.settings.changed`, so a change made elsewhere — the `M` key, the
touch mute button — is on screen immediately.

**Two pages, SOUND and GAME.** Their names are the first row of both, the
open one lit and underlined: left, right and JUMP turn the page, and one tap
on a name goes to it. SOUND is the volumes and MUTE; GAME is everything that is
not a sound. The cursor starts on the row under the names. BACK and SWORD
leave from either: a page is not a way in, so there is no way out of it first.

The panel takes its director through an injected `audio` property rather than
reaching for the global, so `tests/ui_layout_test.gd` can drive it with a stub
and not touch the real mixer or write to `user://`.

Under the list, small and dim, is the running build: its version name, build
number and commit (`0.3.0-DEV+4F2C9E1 · BUILD 57`; a build nobody stamped says
`LOCAL`). The title screen has only the version (`V0.3.0`, or `V0.3.0-DEV`), small, on
a plate; the rest is here because only someone reporting a bug needs it.

Volume is a ten-cell gauge, and a step snaps to the grid. Driven by the same
four actions as the menu: up/down to choose, left/right to set, jump to
confirm, sword to go back. Rows can be tapped, as the title screen's can: a
tap selects, a tap on the selected row does what JUMP does there, and a tap
on a gauge's cells sets the volume to the cell tapped — the first cell,
tapped when it is all that is lit, is silence.

**BLOOD** is how much of it: OFF, STANDARD or BRUTAL, the default
(`scripts/core/gore.gd`). STANDARD is what a kill spilled before there was a
choice. It is only a picture, so two players online may choose differently.
Saved as it is stepped through to `user://gore.cfg` and read at boot. **The
first start asks it** before the title screen shows, on a page of its own
(`scripts/ui/gore_note.gd`): 18+, one line, three rows and the cursor on
BRUTAL. An answer that cannot be read is asked for again.

**Before that it asks the year the player was born**
(`scripts/ui/age_note.gd`, `scripts/core/player_age.gd`), and the answer caps
the blood, there and on this page: BRUTAL from 18, STANDARD from 16, OFF below,
where the blood question is skipped. Only the year is asked, and the lower of
the two ages it allows counts. The page does not say what hangs on it, opens on
the current year and takes no answer until that has been moved. It is a
question, not a check of anybody's papers; the year stays on the device in
`user://age.cfg`, and there is no second try in the game.

**HAPTICS** switches the buzz on landings and hits (`Flow.haptic()`), which
is on by default on a phone and could not be switched off anywhere before it.
It writes through `Flow.set_haptics_enabled()` to `user://feel.cfg` and buzzes
once when switched on.

**LONGER WARNINGS** is the one assist (`scripts/core/assist.gd`): every foe's
tell, and every timed window that guards a death, lasts half as long again.
It is here rather than on a page of its own because this is where a player
looks for anything they can set. Off by default, saved at once to
`user://assist.cfg`, and loaded at boot only — so a test or a tool that never
boots the game plays unassisted, whatever a developer last chose.

**THEME** chooses the place the game is in (`GameTheme`, `docs/roadmap.md`).
It is the page's one row that is neither a gauge nor a switch: left, right,
JUMP and a tap each step through the catalogue, and the row shows the theme
by name -- lit while it is not the theme the title is standing in. That
distinction is the whole design. A theme is set before a scene is built and
never under one, and this page is drawn over a standing title, so the row
only chooses; closing the page is what uses the choice, by taking the title
down and building it again (`MenuScene._close_settings()`), at once, so the
standing title is never drawn in a ramp it was not built in. The choice is
saved to
`user://theme.cfg` when it is used and read at boot; `-- --theme <id>` on the
command line outranks it without changing it. At eight rows
the page was as tight as seven-unit capitals go; BLOOD would have been a
ninth, which is why there are two pages, of six rows at a pitch of 20. The picture beside
the list is shown in the theme the row stands on, so a theme is chosen by looking at it.

### Chapter select

The title screen's ADVENTURE opens this page (`scripts/ui/chapter_select.gd`): the worlds of
*The Long Way Home* side by side along the top, and the levels of the chosen one in a list under
them, beside the chosen level's picture.

**Along is the world, up and down is the level.** Each direction is one question, on the keys
and under a finger. It was two pages, worlds and then parts, both chosen along; a second tap on
a world went into it, so whoever wanted the next world kept opening the one he was on. Now a
world is only ever switched to, and its levels are there at once. Nothing but a level is played.
Every world keeps its place in its list while the page is up.

**Only what can be played hangs here** (`Campaign.worlds()`). A world still being built is in
[`journey.md`](journey.md), and comes to the page with its first level.

**A finger is understood when it is lifted** (`scripts/ui/ui_swipe.gd`). A swipe comes down
on whatever is there, so a page that answers the touch going down takes every swipe for a tap. A
swipe of 20 units to the side switches the world, a drag up or down goes through the list a row at a
time, and only a finger lifted where it came down is a tap. A tap chooses; on the chosen
level, or the chosen way in, it plays. The big picture and the chosen world do nothing. The page
has no floating stick (`TouchControls.has_stick`), or the finger would be one as well. Endless is
swiped the same way.

A row says the level's name and the best time, NEW, or a lock. On the picture stand the hour (or
the year) with the epigraph, and what the player has done there -- BEST, RELICS, SECRETS -- or
why it cannot be played (CLEAR THE SUN TERRACE TO OPEN IT). Each line falls back to a shorter
phrasing at narrow widths. A closed level is still visited by the cursor -- what is ahead is part
of the reason to go on -- and jump on it is the back sound and nothing else. A world cleared to the
last level has a tick.

**The cursor starts where the player was last**, in whichever world, while there is something
left to do there; otherwise in the first world and on the first level that is open and not yet
cleared, one already begun before the rest (`CampaignProgress.continue_index()`). Carrying on is
jump. On a level with a torch reached in it there are two plates on the picture, CONTINUE
(from the torch, where the cursor is) and START OVER, which forgets the torch
([`feel.md`](feel.md), *Checkpoints: the torches*); down goes to the second and then to the
next level.

Jump plays, sword or pause go back to the title screen.
`tests/unit/test_chapter_select.gd` holds the gestures, the size of everything that is tapped
and the fit of every line, at 240, 320 and 420 units.

After The Last Light's last entry comes the dawn: one still lit from the east
(`DawnFrame`, `docs/world.md`, "The dawn"), held, with DAWN over THE SUN
REMEMBERS set on it in the reserved band like a chapter card
(`scripts/campaign/ending_card.gd`). The picture is seen alone first; the
title comes up at `EndingCard.WORDS_AT` (1.2 s) and the epigraph a second
later, and their cast shadow falls down and to the **left**, the one place
in the interface it does, because the light does. There is no scrim: the
picture is the point. It holds for `EndingCard.HOLD` (3.4 s) before jump,
sword or a tap returns to the page of worlds: a card a held jump skips is a
card nobody saw, and this one is the last.

### Duel page

The title screen's DUEL opens a second step (`scripts/ui/duel_select.gd`):
**ONE KEYBOARD**, **VS CPU**, **ONLINE**, and **STRIP**, in rows of 25 units, with the
strip the duel will be fought on beside them: stepping STRIP walks past the places
themselves, and RANDOM shows all five.

On the right each row says what it is: TWO PLAYERS, TWO PHONES, and on VS CPU
the computer's level. With that row selected the level sits between carets
that say which way it can go — EASY points only right, HARD only left — and
left and right step it, stopping at the ends; the hint says
`LEFT / RIGHT: HOW HARD`. A tap selects a row, a tap on the selected row plays
it, and a tap on either side of the level steps it that way. With the thumbs
up the list keeps out of JUMP's corner and the caption out of SWORD's reach;
`tests/unit/test_duel_select.gd` holds every row's hit rectangle clear of
both buttons.

**Where.** A fourth row, **STRIP**, says where the duel is fought: TUG OF WAR,
CLOCKWORK WELL, FLOODGATES, AQUEDUCT, ROOFTOPS, then RANDOM, stepped with left
and right between carets exactly as the level is, stopping at either end
(`DuelStrips.step()`), with the hint `LEFT / RIGHT: WHERE`. The caption under the list, on that row, says what the
strip does to a duel in one line, longest phrasing first —
`SCYTHES ON THE BEAT, SLOTS ON THE OFF-BEAT · NIGHT` down to `BLADES ON THE
BEAT` (`DuelStrips.CAPTIONS`). It is a setting rather than a way to duel, so
jump on it plays the way last played. One row rather than a page of its own,
for the level's reason: the way and the place are the choice made most often,
and both are one look at this page. Online the host's strip is the match's;
the guest's row is only what its screen shows until it is seated
([`netplay.md`](netplay.md), "The strip").

**It remembers.** Starting a duel writes the way, the level and the strip to
`user://duel.cfg` (`DuelChoice`), as words, and the page opens on them next
time: someone who plays the computer every evening presses DUEL and then
jump. Browsing saves nothing. A missing file, one that does not parse, a key
that is not there, a value of the wrong type or a word that names nothing
falls back for exactly that field — ONE KEYBOARD, EASY, TUG OF WAR — and a
broken way never costs the level or the strip. A file from before the strips
has no `strip` and opens on the Tug of War, which is the duel it was saved
from; `random` is kept as RANDOM and drawn when a match is built. Tests and `tests/ui_screens.gd` take the file through
an injected `store_path` (and the VS CPU scene through `choice_path`).

Back is sword or pause, to the title screen; quitting a match from any of the
three ways comes back here, as quitting a chapter goes to the chapter select.

**On a phone there is no ONE KEYBOARD.** Its scene reads the two keyboard
seats and carries no thumb buttons, so a phone that opened the page on it —
the first-launch default — started a match nobody could move in on its first
JUMP. Where `UiLayout.handheld()` says there is no keyboard to count on (an
Android or iOS export, or the web export opened on one), the page offers VS
CPU, ONLINE and STRIP, opens on VS CPU, and a saved ONE KEYBOARD opens on VS
CPU too. The online lobby leaves out LOCAL TWO-PLAYER, the same scene, for
the same reason; its wait no longer says SWORD plays locally, which it never
did — SWORD gives up and puts the list back. `handheld()` asks the export's
feature tags rather than `DisplayServer.is_touchscreen_available()`, which is
true on every touch laptop; the page and the lobby take its answer through a
`handheld` seam, which `tests/unit/test_duel_handheld.gd` sets both ways.

### Wardrobe

`scripts/ui/wardrobe_screen.gd`, `scenes/wardrobe.tscn`: choose the colours
each player's figure wears. There is one figure, the stick
(`docs/character.md`, *The stick: the one figure*), so there is nothing else
to choose. Like SETTINGS it is not a mode, so it is a row of the title screen
(`WARDROBE`) and not an entry in `ModeRegistry`; unlike SETTINGS it is its own
scene, because it carries two live figures and the title screen should not.

![the wardrobe at 320 units (player one) and at 440 (player two, the sea-green seat, in a sand head)](wardrobe.png)

Three rows on the left, the figure on the right:

| Row | Choices | Notes |
| --- | --- | --- |
| FOR | PLAYER ONE, PLAYER TWO | one is the adventure, Endless, the feel lab and the crimson duel seat; two is the sea-green seat, whoever sits in it: the second player on one keyboard, or the computer |
| ROBE | CRIMSON, EMBER, SAFFRON, WINE | the body's colour, and the adventure's: closed and shown as SEA-GREEN for player two |
| SKIN | CRIMSON, SAND, AMBER, COPPER, UMBER | the head's colour, in the adventure and in a duel; open for both players, and the first reads SEA-GREEN for player two |
| HAT | NONE, GERALD'S, THE GOOSE | not on the page until it is found (`Deeds`; `tests/unit/test_hat.gd`); worn everywhere, by both players |

The rows kept the names the robed figures gave them: ROBE is the stick's body
and SKIN its head. There were six -- FIGURE (prince or heroine), SASH and HAIR
went with the figures that had them.

Every option is a ramp of `Palette` steps, never a free colour: the figure
has to keep its tones against gold and crimson terrain, and a colour from
outside the palette would be the one thing in the frame not lit by the same
sun (`CharacterLook`'s docstring argues it in full).

**A row that changes nothing is shown dimmed and skipped**, not hidden, so the
list does not reflow between the two players and the dimmed value says why the
row is not there to change. Player two's ROBE is the one such row.

**What a duel shows of it: the head.** The body is the seat's
(`FighterArt.seat`), so ROBE is played in the adventure, Endless and the feel
lab, which are player one's, and nowhere else. SKIN is played everywhere: a
duel draws the head a player chose, on whichever seat they sit in. The seat
used to claim the head as well, and player two's SKIN -- open, previewed as a
crimson head on a sea-green body -- was a choice no duel drew.

The first SKIN is the exception, because it is no skin: it is the head in its
side's colour, the stick all of one cloth (`CharacterLook.skins`, `team`). The
adventure's side is crimson. A duel's is the seat's, so that head is crimson
in one seat and sea-green in the other -- which is what the row reads for
player two, and what the swatch and the preview show. The four skins are no
team's colour, so they can be drawn on either seat, and between the two rules
a head is its own team's or nobody's, never the other's. The preview is
dressed by the rule the duel uses (`FighterArt.wear_seat()`), and
`tests/unit/test_wardrobe_screen.gd` holds the two to the same colours for
every head there is.

"No team's colour" is exact, not generous: the skins are steps of the world's
own ramp, and in the reference palette UMBER is a red two steps from the
crimson seat's. On the sea-green seat it is a red head on a teal body. Judged
on rendered duels in both themes, the body is what tells the seats apart and
it does so with any head; a skin is also a thing a player chose to be, and
none is closed to either seat.

**The caption** under the rows speaks for the selected one, stops short of the wall and
falls back to a shorter wording (`UiType.fit`). `fit` draws a caption's last wording
whatever the room, so the last of each is written for the narrowest screen.
SKIN's line says what a duel does with the head -- `KEPT IN A DUEL` for a skin, `THE
SEAT'S IN A DUEL` for the side's colour. `tests/unit/test_wardrobe_screen.gd` holds every
row of both players clear of the figure at 240, 320 and 440 units.

**The preview** is the real figure — `FigurePreview` is a `PlayerArt` driven
through the same body seam as `FighterArt`, posed by a clock instead of a
`Player`, so it has no physics, no footstep audio and no dust — standing
in front of a picture of the Sun Terrace in little light, because a look is judged
against the colours it will be played against. It cycles idle, run, jump,
fall, land, swing and hang, at three times its size (a whole multiple, so the
edges stay hard) and again at its true size beside it,
because that is the size that has to read.

**Touch.** Driven by the same four actions as every page — up/down to choose,
left/right to change, jump to step forward, sword or pause to go back — so the
stick works. Rows can also be tapped: the left half of a value steps it back,
the right half forward. The list is on the **left** because the JUMP and SWORD
buttons own the bottom right; `tests/unit/test_wardrobe_screen.gd` asserts no
row's hit rectangle reaches a thumb button's. A tap holds the stick off for a
moment, since the same thumb has just started a stick.

**Saving.** Every change is written at once to `user://wardrobe.cfg`
(`scripts/player/wardrobe.gd`), as ids rather than positions. A missing file,
a file that does not parse, an unknown id or a value of the wrong type falls
back to the default for exactly what is missing — the stick in crimson. A
file from before there was one figure still loads: `prince` and `heroine`
name no figure now and fall back to the stick, and the `sash` and `hair` it
carries are not read. `tests/unit/test_wardrobe_save.gd` holds the round trip
and each of those fallbacks. The page takes its file through an
injected `store_path`, so tests and `tests/ui_screens.gd` never touch the real
one.

**The duel's seats stay apart.** In a duel the stick's body is the seat's
team colour, put on after the look (`FighterArt.dress`) and again when the
art binds to its fighter, and a head in a side's colour is repainted with it,
so seat one can never carry teal and seat two never crimson.
`tests/unit/test_duel_seats_distinct.gd` holds it for both seats, for every
body and head a look can name, and for a look that arrived over the wire,
whatever it claims. Online, each phone still dresses its own seat in player
one's look and the other seat in the look the other phone sent
(`docs/netplay.md`, *The looks*): the seat's colour on the body, and each
player's own head.

### Touch

`scripts/ui/touch_controls.gd` lays its buttons out against `UiLayout.safe()`.
It carries a **mute** button next to pause, drawn as a horn with a bar struck
through it when the game is silent — not lettered, because `SOUND` and `MUTED`
are the same width at five pixels and nobody reads a label on a button they
are hitting with a thumb. It is the only touch-reachable way to silence the
game short of the settings screen.

**One touch presses one button.** Each button's hit circle is its ring plus
`HIT_PADDING`, so a thumb that lands just outside still counts — and
neighbours' paddings overlap: mute's and pause's by about a fifth of mute's
area, JUMP's and SWORD's by ten units. The first button in the list used to
take every overlap, so the edge of the mute button paused the game.
`TouchControls.button_at()` now gives a touch to the button whose ring it is
nearest, among those whose padding holds it — nearest ring rather than
nearest centre, so a touch inside a drawn ring is never handed to a bigger
neighbour.

**THROW is one of them.** The duel drew its own THROW in a node of its own
(`DuelTouchGuard`) with its own hit test, and its circle overlapped JUMP's by
ten units: one tap pressed JUMP and THROW together. Every scene that plays —
the adventure, the computer's duel, the online one — now sets
`throw_button` on its TouchControls, so every thumb button is in one list and
one hit test. THROW sits straight above JUMP (`THROW_AT`), at the screen's
edge in the column the right thumb already works, where it used to sit up and
to the left of JUMP over the stretch of floor the camera leads the prince
into. `tests/unit/test_touch_controls.gd` touches a grid over every button at
320 and 440 units and fails a touch that presses two actions, or one that
goes to anything but the nearest ring.

A page whose rows can be tapped asks `TouchControls.claims(screen, point)`
first: a tap that presses a thumb button is that button's, not also a tap on
a row under it.

And the whole of such a page's `_input()` is one call,
`TouchControls.tapped(page, event, tap)`: a touch going down is handed to
`tap` in the page's coordinates, and one that landed is marked handled. It
asks for the viewport *before* the tap. A tap may open another scene, which
takes the page out of the tree at once, and a page that has left the tree has
no viewport to tell -- each page used to ask afterwards, in six lines of its
own, and every mode opened by a thumb was a script error
(`tests/unit/test_title_taps.gd`).

### What the buttons say

The two thumb buttons always said JUMP and SWORD, over the pause screen, the
complete screen and every page, where they meant *choose* and *leave*. A
thumb reads the button it is about to press, not the hint line under a list,
so the owner and a second player on phones asked for the words to follow the
function. They do, through one call every screen makes:

```gdscript
TouchControls.label(screen, "CONTINUE|NEXT", "QUIT")  # or controls.set_labels(...)
controls.play_labels()                                # JUMP and SWORD
```

A label is phrasings, longest first, split on `|`; the button shows the first
that fits inside its ring (`TouchControls.fit_label()`), as `UiFont.fit()`
shortens a hint. The rings do not grow with the screen, so a word that fits
at 320 units fits at 440: JUMP's ring holds six MICRO letters and SWORD's
five — SWORD itself, with a unit to spare. CONTINUE (53 units) and REMATCH
(48) are wider than JUMP's ring, which is why those buttons say NEXT and AGAIN
where their hint lines say the long word. An empty label letters the button
with nothing: on that screen it does nothing. THROW, which has no menu
meaning, is hidden whenever the labels are not play's (`TouchControls.is_play()`), in
a level and in a duel alike.

| Screen | JUMP | SWORD |
| --- | --- | --- |
| Play, a level or a duel | JUMP | SWORD |
| A title card over play | JUMP | SWORD |
| The pause menu (every mode) | SELECT | BACK (into the game) |
| The death beat | RETRY (skips it to the torch) | — |
| The complete screen | NEXT / DONE / DAWN / REPLAY | QUIT |
| The duel's result | AGAIN | QUIT |
| The online duel's result | — | LEAVE |
| Title screen | OPEN | OPEN |
| Settings | LOUDER / SWITCH / NEXT / TURN / BACK, by row | BACK |
| The first start's note | CHOOSE | PICK |
| Chapter select | PLAY (— on a locked row) | BACK |
| Duel page | PLAY | BACK |
| Wardrobe | NEXT | BACK |
| Duel lobby | SELECT | BACK, and BACK while waiting |
| Looking for a duel | SELECT (fight the computer) | BACK |
| The dawn | RETURN, once it can be left | BACK |
| A ruin that would not generate | BACK | BACK |

**A title card keeps the play words.** The first press of any verb takes a
card away, but the press is play too — the jump happens (*Chapter cards*,
above). A button lettered SKIP that also jumps would be a lie about the one
thing the player is about to do. The dawn's card, whose press does nothing
but leave, says so.

**The lobby looks like the page before it.** The frame, the marked row, the
strip on the wall and a caption for the row under the cursor are the duel page's, in
UiType's cuts. Its rows are Buttons that draw themselves (`DuelLobby.Row`), so
focus, taps and the phone's keyboard still come from the GUI. The match's HUD
is hidden while the lobby is up, and the page sits under the thumb buttons'
layer rather than over it. `tests/unit/test_lobby_page.gd` holds all of it,
and that every word on it is in the face: the typeface has no ellipsis.

**The lobby is driven by the stick now.** Its rows are real Buttons, moved and
pressed by the GUI's `ui_*` actions, which the touch stick and JUMP never
send; on a phone the only way in was to tap a row. `DuelLobby.drive()` reads
the game's actions and steps the focus and presses the focused row, but only
for a press the GUI did not get too, since Space is both `jump` and
`ui_accept`.

`tests/unit/test_touch_labels.gd` letters every screen through its own frame
and fails a word that does not fit; its guard fails any scene with thumb
buttons that it does not visit.

### The pause menu

`scripts/ui/pause_menu.gd`, one list for every mode that plays, opened by
PAUSE — the touch pause button, Escape or P, a pad's Start — and closed by it.
Up and down choose, JUMP chooses, SWORD goes back into the game; rows can be
tapped (a tap selects, a tap on the selected row chooses, as on the chapter
select), and with the thumbs up the list keeps clear of JUMP's corner and the
caption of SWORD's reach. Under the list, one line says where you are: the
clock, the relics and the secrets.

It is set as every page is, with the game itself where a page has its picture: the list on
the wall at the left, and the level beside it, stopped and a little darker. A resume chosen with JUMP or SWORD waits for the
button to come up, so the press is not also the prince's first jump or swing
(`GamePause.resume()`); the duel holds its step the same way.

| Mode | Rows | Why |
| --- | --- | --- |
| A level on its own, the feel lab | RESUME · RESTART FROM TORCH · RESTART LEVEL · QUIT TO TITLE | |
| A chapter of the campaign, the boss | RESUME · RESTART FROM TORCH · RESTART CHAPTER · QUIT TO CHAPTERS | the campaign is a place: leaving goes to its chapter select |
| Endless | RESUME · RESTART FROM TORCH · RESTART RUIN · QUIT TO TITLE | the same ruin, never a new one: a roll is reported by its seed |
| One keyboard, VS CPU | RESUME · RESTART MATCH · LEAVE MATCH · QUIT TO TITLE | no torch and nothing to keep; the match stops |
| Online | KEEP FIGHTING · LEAVE MATCH · QUIT TO TITLE | the match cannot stop |
| The computer, while a duel is looked for | RESUME · RESTART MATCH · BACK TO WAITING · QUIT TO TITLE | leaving is one step, and the search goes on under all of it |

RESUME is first and under the cursor, so a stray pause costs one press.
RESTART FROM TORCH is what a death does, without the death — the clock runs,
latches hold, the fallen stay down — for a player who has walked into a state
they would rather not play out; before any torch is taken it is dimmed and
skipped, not hidden. RESTART is the level from nothing. QUIT is last and
furthest from the thumb: the old pause screen quit on SWORD, the button the
player had been swinging a moment before.

**A duel has two ways out.** LEAVE MATCH goes to the duel page, for another
duel: a different way, level or strip. QUIT TO TITLE goes to the title, for
another mode. The title used to be reached only by way of the duel page, one
SWORD past it, and the owner, in a duel, asked where the modes are switched.
The answer is the row a level already had, in the same words and the same
place, so the way to the other modes does not depend on which one is being
played.

**Online the match goes on.** The other phone is stepping it, so the menu's
heading says THE MATCH GOES ON, the scrim is lighter, and while it is up this
phone sends no input: the fighter stands where he was, as if the phone were
put down. LEAVE MATCH and QUIT TO TITLE are both `NetSession.shutdown()`
first, which sends BYE before the socket closes, so the other phone hears
*the other player left* and goes back to its lobby instead of timing out. A
finished online match has no rematch to offer — both phones would have to
agree — so its SWORD and PAUSE leave.

### Ways back

Every screen shows a way back, and `tests/unit/test_quit_routes.gd` leaves
each one the way a player would, through the scene's own frame; its guard
fails any scene that is in neither its routes nor its exemptions. The audit
behind it found three dead ends and two traps:

- **A ruin that would not generate** left a screen with no game on it — no
  pause menu, no buttons. It now says SWORD OR PAUSE TO GO BACK, with buttons
  lettered BACK.
- **The online result screen** offered JUMP FOR A REMATCH, which nothing
  answered.
- **The dawn** had no buttons on a phone and said how to leave only once it
  could be left; it now has both.
- **Pause, then SWORD** quit a level at once, and **online PAUSE** left the
  match with no question asked. Both are now the menu's last row.

The title screen is the one screen with no way back: it is the root. Its
buttons say OPEN.

**Android's Back.** Godot quits on Back unless told not to, so the phone
build closed from every screen — mid-level, mid-match, from the wardrobe —
with nothing saved since the last chapter clear.
`application/config/quit_on_go_back` is off (`tools/configure_project.gd`),
and Back arrives as `NOTIFICATION_WM_GO_BACK_REQUEST`, which each screen
answers as the button it already has for going back:

| Where | Back does |
| --- | --- |
| Play: a level, a chapter, Endless, the feel lab, a duel on one device | PAUSE: opens the pause menu, and closes it again |
| The complete screen, a finished duel | its SWORD / PAUSE: leaves |
| An online match | opens and closes the menu that does not stop the match |
| A page: chapter select, duel page, wardrobe, settings | SWORD: one page back |
| The lobby | a text page to the list, the list to the duel page |
| Looking for a duel, and one found but not begun | gives up, to the list |
| The dawn, a ruin that would not generate | its buttons: back |
| The credits | SWORD: closes the page |
| The title screen, and the first start's notes over it | closes the app |

Only one node per screen answers — the screen, not a panel on it — because
the engine sends the notification to every node from the root down, and a
page and its panel both stepping back would be two presses.
`tests/unit/test_back_button.gd` sends it that way, through each scene's own
frame, and its guard fails any scene in neither its routes nor its
exemptions.

**When the app goes away.** A call, a switch to another app or the
notification shade pulled down sends `NOTIFICATION_APPLICATION_PAUSED` or
`NOTIFICATION_APPLICATION_FOCUS_OUT`, and wherever the game can stop it
opens the pause menu: a level, a chapter, Endless, a duel on one device. The
player comes back to a menu, not to a prince who died while the phone was at
an ear. An online match does nothing: the other phone is stepping it, and the
host's simulation never waits on this one. Neither Back nor going away acts
inside the notification: both are held for the next physics step and read
there with the buttons, since they are input, and a request that lands behind
a wipe or in the death beat waits for play rather than being dropped.

---

## Looking at it

Text is judged at actual size. A 1280×720 screenshot is a **four times
magnification** of the 320×180 canvas; judging type on it is judging a
different typeface.

```sh
# One frame per interface state, including the ones you cannot reach by
# playing: pause, settings, a finished match, the wardrobe for each player
# and with the thumbs up (wardrobe, wardrobe_two, wardrobe_touch), and
# the duel page on a first launch, opened on VS CPU at HARD with the
# thumbs up, and on a phone (duel_select, duel_select_cpu,
# duel_select_phone), and that match (match_cpu). `--theme city_night` for the other
# theme, `--only NAME` for one.
xvfb-run -a godot --path . --rendering-driver opengl3 \
  --script tests/ui_screens.gd -- --out /tmp/ui/after --window 1280x720

# The wardrobe live, as it opens on the saved look (`--resolution 1760x720`
# for 440 units wide).
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 \
  --script tools/screenshot.gd -- --scene res://scenes/wardrobe.tscn \
  --out /tmp/wardrobe --shots 0.8,2.4

# The same at a wide-phone aspect: a 440x180 canvas. A window wider than
# xvfb's default 1280-pixel screen reports that screen as its safe area and
# everything centred slides left, so give it a wider screen.
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver \
  opengl3 --script tests/ui_screens.gd -- --out /tmp/ui/wide --window 1760x720

# Back down to 1:1, or a magnified crop in canvas units.
python3 tools/crop_1to1.py /tmp/ui/after/menu.png /tmp/menu.png
python3 tools/crop_1to1.py /tmp/ui/after/menu.png /tmp/title.png \
  --rect 60,20,200,70 --zoom 5

# The pictures on the pages, all of them or by name (docs above, "The navigation").
xvfb-run -a tools/menu_pictures.sh
xvfb-run -a tools/menu_pictures.sh moon strip_tug

# The specimen sheet.
python3 tools/specimen_sheet.py docs/typography.png \
  before=/tmp/ui/before after=/tmp/ui/after wide=/tmp/ui/wide
```

`tests/ui_screens.gd` is deliberately **not** named `*_test.gd`:
`.github/scripts/run_tests.sh` collects that suffix and would try to run the
harness as an assertion suite. The suite is `tests/ui_layout_test.gd`.
