class_name MatchHud
extends Control
## What the rope is doing: who has initiative, which way, and how far.
##
## Drawn rather than built out of Control nodes, for the same reason
## scripts/ui/hud.gd is: it shares the palette and the shapes with everything
## else on screen. Typography, safe areas and the reserved overlay band all come
## from scripts/ui (docs/ui.md), so this screen and the adventure HUD cannot
## drift apart -- and nothing here touches ThemeDB.fallback_font.
##
## WHERE THINGS GO
## Chrome hangs from the top of `UiLayout.content()`: the rope, the line that
## names it, the network line, then the persistent hint, and under those the
## words thrown up by an event (a death, the initiative, the gate). Those used to
## be set large across the middle, in `UiLayout.banner()`: one is up for a third
## of a match, and it lay over the two it was about while they fought. The band is
## for when nobody does: a round's opening, its result, the match's. The bottom of
## the screen is the floor the fight is on, and a zone's floor can be a row of
## spikes; the only things drawn down there are the two respawn rings, which are
## marks, not words.
##
## THE INITIATIVE INDICATOR
## The specification calls for showArrowUI(currentLeader), and an arrow is right
## — but it has to say three things at once, because a player glancing up mid-
## sprint needs all three: WHO is leading (the colour), WHICH WAY the world is
## open (the direction it points), and HOW FAR along the rope is (the zone
## pips). Neutral is drawn as neither arrow rather than as a dimmed one: nobody
## is leading is a real state, not a missing value, and the usual bug in a mode
## like this is a screen that implies someone is pushing when nobody is.
##
## WHO IS WHO
## Against the computer the seats have names, and the screen says which is
## which where the eye already is: a tag at each end of the rope, on the side
## of that seat's gate, with a lozenge in the seat's colour -- YOU beside the
## west gate, CPU and its level beside the east. The tags hug the rope rather
## than the screen's corners, because the top right corner is the pause and
## mute buttons' on a phone. The names then carry through the line under the
## rope and the result. The one-keyboard duel sets no tags: ONE and TWO are
## the arrow's colours, and the arrow says it.
##
## THE SERIES
## A duel is a best of three (DuelMatch.SERIES_WINS). When a gate is reached the
## band gets a plate for the beat the crowd takes the winner away: who took the
## round, and the score -- YOU 1 - 0 CPU, ONE 2 - 1 TWO -- cut into the rule
## under it. When the series is won the same plate says who won the duel, and
## what to press. The score is read from the match's `series`, which is
## simulation state: on a client it is the host's, corrected like everything
## else, so the HUD keeps no count of its own that could disagree.
##
## THE ROUND
## Every round opens with its own beat in the band (announce_round()): ROUND 2,
## or FINAL ROUND when the next gate decides the duel, the score cut into the
## rule under it, and under that `stance_hint` -- how this screen's player holds
## the LOW guard and how the duck differs from it, which is the one control
## people do not find on their own. It shows through the countdown, when the
## fighters are held on their marks and nobody needs the band for anything
## else, and fades as the fight starts. The match's `round_started` rings it;
## the scene rings round one itself, since no round starts a match.

## Each seat's mark on the rope, the arrow, the tags and the rings: the bright
## step of the colour it is dressed in (FighterArt.seat_cloth). These were the
## blood's colours until blood became red for both seats; the HUD keeps them,
## because the HUD is where a seat is told apart and blood is not.
static var seat_colours: Array[Color]:
	get:
		return [Palette.cloth, Palette.water]
const PIP := 4.0
const PIP_GAP := 13.0
const ARROW := 13.0
## How far beyond an end pip a seat's lozenge sits: past the arrow's tip, which
## is ARROW + 8 out, by a few units more than the lozenge is wide.
const TAG_OFFSET := ARROW + 14.0
## Seconds a flashed word stays up.
const FLASH_TIME := 1.1
## How far under the last line of chrome it is set.
const FLASH_DROP := 4.0
## Seconds a round's plate stays up: the countdown (DuelRules.COUNTDOWN_TIME)
## and a little of the fight, fading over the last of it.
const ROUND_TIME := 2.4
## A hint wider than the safe area is broken at its separators instead of
## running off both edges of a 4:3 screen.
const HINT_BREAK := "  ·  "
## Half a fighter's width, in world pixels: how far inside the screen's edge a
## spot has to be before the HUD calls it on screen (pointer_for()).
const HALF_BODY := 4.5

var fight: DuelMatch
## The view and the respawn columns, for pointing at a column the view does
## not show. Either null leaves the rings in the corners, as they were.
var camera: MatchCamera
var beacon: RespawnBeacon
## Optional. Set for an online match; left null for a local one.
var session: NetSession
## Which seat this screen is driving, or -1 for a local match with both.
var your_slot := -1
## Per seat, a name and an optional second line -- ["YOU"], ["CPU", "HARD"] --
## or empty for seats known only as ONE and TWO. See WHO IS WHO above.
var seat_tags: Array[PackedStringArray] = []
var footer := ""
## How the LOW guard and the duck are held on this screen's controls, for the
## round's plate. Set by the scene, which knows whether it is a stick or keys.
var stance_hint := ""

var _time := 0.0
var _flash := 0.0
var _flash_options := PackedStringArray()
## Where the last word drawn ended, down the screen: what a test holds against the
## band the fight is seen through.
var word_bottom := 0.0
## The round on the plate, and seconds left on it; 0 for none.
var _round := 0
var _round_left := 0.0

## "YOU 2 - 1 CPU": seat one's name and rounds, then seat two's, in strip order.
func series_text() -> String:
	if fight == null:
		return ""
	return "%s %d - %d %s" % [seat_name(0), fight.series[0], fight.series[1], seat_name(1)]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(queue_redraw)


## A short line thrown up under the rope. `terse` is said instead when
## `text` will not fit across the safe area.
func flash(text: String, terse: String = "") -> void:
	_flash_options = PackedStringArray([text])
	if terse != "":
		_flash_options.append(terse)
	_flash = FLASH_TIME


## Opens round `number` with its plate in the band; 0 takes any plate down.
func announce_round(number: int) -> void:
	_round = number
	_round_left = ROUND_TIME if number > 0 else 0.0


## The plate's title: ROUND n, or FINAL ROUND when either gate now ends it.
func round_title() -> String:
	if fight != null and _round > 1 and fight.series_wins > 1 \
			and fight.series[0] == fight.series_wins - 1 \
			and fight.series[1] == fight.series_wins - 1:
		return "FINAL ROUND"
	return "ROUND %d" % _round


## Whether a round's plate is up.
func is_announcing() -> bool:
	return _round > 0 and _round_left > 0.0


## Takes `text` off the band if it is still showing. For a word that a network
## correction has made untrue -- "ONE DOWN" over a fighter the host says is
## standing -- and only for that one: a newer flash is left alone.
func withdraw(text: String) -> void:
	if not _flash_options.is_empty() and _flash_options[0] == text:
		_flash = 0.0


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta)
	_round_left = maxf(0.0, _round_left - delta)
	queue_redraw()


func _draw() -> void:
	if fight == null or fight.strip == null or size.x <= 0.0:
		return
	var content := UiLayout.content(size)
	var band := UiLayout.banner(size)

	var y := _draw_rope(content)
	y = _draw_status(content, y)
	_draw_respawns(content)
	var between := fight.phase == DuelMatch.Phase.CONSUMED and fight.series_wins > 1
	if fight.phase == DuelMatch.Phase.MATCH_OVER or between:
		_draw_result(band)
		return
	y = _draw_hint(content, y)
	if session != null and session.desync_count > 0:
		_draw_desync(band)
	elif is_announcing():
		_draw_round(band)
	else:
		_draw_flash(content, y)


## The zone pips, with the arrow of initiative over them, and the line that
## names what the arrow says. Reads left to right as the strip does: seat one is
## pulling toward the left pip, seat two the right. Returns the y below it.
func _draw_rope(content: Rect2) -> float:
	var zones := fight.zone_count()
	var span := float(zones - 1) * PIP_GAP
	var cx := roundf(content.position.x + content.size.x * 0.5)
	var origin := Vector2(roundf(cx - span * 0.5), content.position.y + PIP)
	var leader := fight.leader_slot()

	for zone: int in zones:
		var at := origin + Vector2(float(zone) * PIP_GAP, 0.0)
		var is_here := zone == fight.zone_index
		var is_gate := zone == 0 or zone == zones - 1
		var colour := Palette.light_soft if is_here else Palette.with_alpha(
			Palette.light, 0.30
		)
		if is_here:
			draw_circle(at, PIP, colour)
		else:
			draw_arc(at, PIP, 0.0, TAU, 16, colour, 1.0)
		if is_gate:
			# The two ends are gates, not stops: a thicker ring says so.
			var seat := 0 if zone == 0 else 1
			draw_arc(at, PIP + 2.4, 0.0, TAU, 20,
				Palette.with_alpha(seat_colours[seat], 0.75), 1.2)

	var below := origin.y + PIP + 4.0
	_draw_tags(origin, span, below)
	if leader < 0:
		UiFont.draw_text(self, "NEUTRAL", Vector2(cx, below), UiFont.Cut.MICRO,
			Palette.with_alpha(Palette.paper, 0.6), UiFont.Align.CENTER, 0.6)
		return below + UiFont.line(UiFont.Cut.MICRO)

	# The arrow: the leader's colour, pointing the way the world is open.
	var direction := float(ZoneStrip.goal_direction(leader))
	var tip := origin + Vector2(
		roundf(span * 0.5 + direction * (span * 0.5 + ARROW + 8.0)), 0.0
	)
	var colour := seat_colours[leader]
	var arrow := PackedVector2Array([
		tip,
		tip - Vector2(direction * ARROW, -ARROW * 0.52),
		tip - Vector2(direction * ARROW, ARROW * 0.52),
	])
	var cast := PackedVector2Array()
	for point: Vector2 in arrow:
		cast.append(point + UiMarks.CAST)
	draw_colored_polygon(cast, Palette.with_alpha(Palette.ink, 0.6))
	draw_colored_polygon(arrow, colour)

	# The words are paper, not the seat's colour: crimson type on a crimson
	# sky is the arrow's job to carry, and a line nobody can read says nothing.
	var way := "WEST" if direction < 0.0 else "EAST"
	var said := "%s PUSHING %s" % [seat_name(leader), way]
	if leader == your_slot:
		said = "YOU ARE PUSHING %s" % way
	if not seat_tags.is_empty():
		# With tags up the arrow points at the leader's own tag -- each seat's
		# gate is on its own side -- so the line need only say who, and it has
		# to: a longer one runs into the tags' second lines at 320 units.
		said = "YOU LEAD" if leader == your_slot else "%s LEADS" % seat_name(leader)
	UiFont.draw_text(self, said, Vector2(cx, below), UiFont.Cut.MICRO,
		Palette.paper, UiFont.Align.CENTER, 0.8)
	return below + UiFont.line(UiFont.Cut.MICRO)


## What the band and the rope call a seat: its tag's name, or ONE and TWO.
func seat_name(slot: int) -> String:
	if slot >= 0 and slot < seat_tags.size() and not seat_tags[slot].is_empty():
		return seat_tags[slot][0]
	return DuelRules.slot_label(slot)


## A tag at each end of the rope, outside the arrow: the seat's lozenge in its
## colour, its name on the pip row, its second line under it, dimmer. Seat one
## is the west end and reads leftward from the rope; seat two the east.
func _draw_tags(origin: Vector2, span: float, below: float) -> void:
	if seat_tags.size() < 2:
		return
	var cut := UiFont.Cut.MICRO
	var name_y := roundf(origin.y - UiFont.cap(cut) * 0.5)
	for slot: int in 2:
		var tag := seat_tags[slot]
		if tag.is_empty():
			continue
		var side := -1.0 if slot == 0 else 1.0
		var end := origin.x + (0.0 if slot == 0 else span)
		var mark := Vector2(roundf(end + side * TAG_OFFSET), origin.y)
		# A rim of light under the seat's colour: crimson on a crimson sky is
		# otherwise a mark nobody can find.
		UiMarks.lozenge(self, mark, 4.4, Palette.with_alpha(Palette.light_soft, 0.85), 0.8)
		UiMarks.lozenge(self, mark, 3.0, seat_colours[slot])
		var at := Vector2(mark.x + side * 6.0, name_y)
		var align := UiFont.Align.RIGHT if slot == 0 else UiFont.Align.LEFT
		UiFont.draw_text(self, tag[0], at, cut, Palette.paper, align, 0.8)
		if tag.size() > 1:
			UiFont.draw_text(self, tag[1], Vector2(at.x, below), cut,
				Palette.with_alpha(Palette.light_soft, 0.85), align, 0.6)


## The connection, for an online match. Returns the y below it.
func _draw_status(content: Rect2, y: float) -> float:
	if session == null:
		return y
	var cx := content.position.x + content.size.x * 0.5
	UiFont.draw_text(self, session.status_line(), Vector2(cx, y), UiFont.Cut.MICRO,
		Palette.with_alpha(Palette.light_soft, 0.8 if session.desync_count > 0 else 0.55),
		UiFont.Align.CENTER, 0.6)
	return y + UiFont.line(UiFont.Cut.MICRO)


## The persistent hint, under the rope. Broken at its separators when it is
## wider than the safe area.
## Returns the y below it.
func _draw_hint(content: Rect2, y: float) -> float:
	if footer == "":
		return y
	var cx := content.position.x + content.size.x * 0.5
	var lines := PackedStringArray([footer])
	if UiFont.width(footer, UiFont.Cut.MICRO) > content.size.x:
		lines = footer.split(HINT_BREAK, false)
	for line: String in lines:
		UiFont.draw_text(self, line, Vector2(cx, y), UiFont.Cut.MICRO,
			Palette.with_alpha(Palette.paper, 0.5), UiFont.Align.CENTER, 0.5)
		y += UiFont.line(UiFont.Cut.MICRO)
	return y


## A ring closing on each fighter who is down, so the leader can see how long
## they have before the other one is standing in front of them -- and, when
## the spot they will stand on is off the screen, where: the ring moves to the
## edge nearest the spot with an arrow pointing out at it. On screen the spot
## is its own column of light (RespawnBeacon), and the ring there is enough.
## A fighter who is alive and out of the view -- gone on ahead of the window,
## beyond the camera's reach -- keeps an arrow at the edge until they are in it.
func _draw_respawns(content: Rect2) -> void:
	for slot: int in 2:
		var left := fight.respawn_left(slot)
		if left <= 0.0:
			_draw_offscreen(slot, content)
			continue
		var done := 1.0 - clampf(left / DuelMatch.RESPAWN_DELAY, 0.0, 1.0)
		var at := Vector2(
			content.position.x + 8.0 if slot == 0 else content.end.x - 8.0,
			content.end.y - 8.0
		)
		var colour := seat_colours[slot]
		var radius := 8.0
		if camera != null and beacon != null:
			var pointer := pointer_for(beacon.spot(slot), content)
			if pointer.is_empty():
				continue
			at = pointer["at"]
			radius = 10.0
			_draw_arrow(at, pointer["direction"], colour)
		draw_circle(at, radius + 1.5, Palette.with_alpha(Palette.ink, 0.55))
		draw_arc(at, radius, 0.0, TAU, 24, Palette.with_alpha(colour, 0.35), 1.5)
		draw_arc(at, radius, -PI * 0.5, -PI * 0.5 + TAU * done, 24, colour, 2.5)
		if slot == your_slot:
			draw_circle(at, 2.0, Palette.paper)


## A living fighter outside the view: an arrow at the edge and a dot of their
## colour, so a fighter who came back off screen is never nowhere.
func _draw_offscreen(slot: int, content: Rect2) -> void:
	if camera == null or not fight.is_fighter_alive(slot):
		return
	var pointer := pointer_for(fight.fighter_position(slot), content)
	if pointer.is_empty():
		return
	var at: Vector2 = pointer["at"]
	draw_circle(at, 5.5, Palette.with_alpha(Palette.ink, 0.55))
	draw_circle(at, 4.0, seat_colours[slot])
	_draw_arrow(at, pointer["direction"], seat_colours[slot])


## Where the HUD points at a spot in the world -- a respawn's, or a fighter's
## feet: {at, direction} on the edge of the screen nearest it, or empty when it
## is on screen. The point aimed at is the chest, not the feet.
##
## Measured against the whole screen, not `content`: content is the column the
## words are set in, narrower than the screen, and the first cut measured
## against it put an arrow beside a fighter standing in plain view. The spot is
## carried from the world's canvas into this Control's own space, so a HUD
## laid out with a transform of its own still points true. `content` only
## keeps the arrow off the band's height at the top.
##
## On screen means the body is: half a body inside the edge, in world pixels.
## It used to mean inside the ring's own inset, twelve units, and the camera
## holds two fighters a whole view apart with six pixels beside each
## (MatchFraming.EDGE) -- so each stood in plain view with a dot stamped over
## them. Rare while only a pair at a window's two walls stood so; a fighter
## who comes back just beyond the window stands so every time.
func pointer_for(spot: Vector2, content: Rect2) -> Dictionary:
	spot += Vector2(0.0, -14.0)
	var on_canvas := camera.get_viewport().get_canvas_transform() * spot
	var on_screen := get_global_transform_with_canvas().affine_inverse() * on_canvas
	var screen := Rect2(Vector2(0.0, content.position.y), Vector2(size.x, content.end.y
		- content.position.y))
	if screen.grow(-HALF_BODY * camera.zoom.x).has_point(on_screen):
		return {}
	var inner := screen.grow(-12.0)
	var at := Vector2(
		clampf(on_screen.x, inner.position.x, inner.end.x),
		clampf(on_screen.y, inner.position.y, inner.end.y))
	return {"at": at, "direction": (on_screen - at).normalized()}


## A filled arrowhead just outside a ring, pointing `direction`.
func _draw_arrow(at: Vector2, direction: Vector2, colour: Color) -> void:
	if direction == Vector2.ZERO:
		return
	var tip := at + direction * 18.0
	var base := at + direction * 11.0
	var side := Vector2(-direction.y, direction.x) * 5.0
	draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), colour)


## A struck word under the rope, over the sky and not over the fight.
func _draw_flash(content: Rect2, y: float) -> void:
	if _flash <= 0.0 or _flash_options.is_empty():
		return
	var alpha := clampf(_flash, 0.0, 1.0)
	var said := UiFont.fit(_flash_options, content.size.x, UiFont.Cut.TEXT)
	UiFont.draw_text(self, said, Vector2(content.get_center().x, y + FLASH_DROP),
		UiFont.Cut.TEXT, Palette.with_alpha(Palette.paper, alpha), UiFont.Align.CENTER,
		alpha * 0.8)
	word_bottom = y + FLASH_DROP + UiFont.cap(UiFont.Cut.TEXT)


## Who was taken through which gate, on the carved plate the adventure HUD
## sets its overlays on. Four things in forty-eight units: title, score, how,
## and what to press. The numbers are the band's, not the screen's, so a taller
## phone does not spread them out. Between rounds the title is the round's and
## there is nothing to press: the next round comes on its own.
func _draw_result(band: Rect2) -> void:
	var winner := maxi(fight.winner, 0)
	var cx := band.position.x + band.size.x * 0.5
	var room := band.size.x - UiLayout.GUTTER * 2.0
	draw_rect(Rect2(Vector2.ZERO, size), Palette.with_alpha(Palette.ink, 0.45))
	_band_plate(band, 0.6)

	var you := winner == your_slot
	var options := PackedStringArray([
		"YOU WIN THE DUEL" if you else "%s WINS THE DUEL" % seat_name(winner),
		"YOU WIN" if you else "%s WINS" % seat_name(winner),
	])
	if fight.series[winner] < fight.series_wins:
		options = PackedStringArray([
			"YOU TAKE THE ROUND" if you else "%s TAKES THE ROUND" % seat_name(winner),
			"YOUR ROUND" if you else "%s'S ROUND" % seat_name(winner),
		])
	var title := UiFont.fit(options, room, UiFont.Cut.DISPLAY)
	UiFont.draw_text(self, title, Vector2(cx, band.position.y + 3.0),
		UiFont.Cut.DISPLAY, Palette.paper, UiFont.Align.CENTER, 0.8)
	_draw_score_rule(Vector2(cx, band.position.y + 20.0), room,
		Palette.with_alpha(seat_colours[winner], 0.9))
	var gate := "WEST" if ZoneStrip.goal_direction(winner) < 0 else "EAST"
	var how := UiFont.fit(PackedStringArray([
		"TAKEN THROUGH THE %s GATE" % gate, "THROUGH THE %s GATE" % gate,
	]), room, UiFont.Cut.TEXT)
	UiFont.draw_text(self, how, Vector2(cx, band.position.y + 27.0),
		UiFont.Cut.TEXT, Palette.light_soft, UiFont.Align.CENTER, 0.6)
	if footer != "" and fight.phase == DuelMatch.Phase.MATCH_OVER:
		var hint := UiFont.fit(PackedStringArray([
			footer, footer.replace(HINT_BREAK, "  "),
		]), room, UiFont.Cut.MICRO)
		UiFont.draw_text(self, hint, Vector2(cx, band.position.y + 39.0),
			UiFont.Cut.MICRO, Palette.with_alpha(Palette.paper, 0.8),
			UiFont.Align.CENTER, 0.6)


## The round's plate: its number, the score once there is one, and how the
## guard is held, on the band the result is set on. Lighter than the result's:
## the fight is about to start under it.
func _draw_round(band: Rect2) -> void:
	var alpha := clampf(_round_left / 0.35, 0.0, 1.0)
	var cx := band.position.x + band.size.x * 0.5
	var room := band.size.x - UiLayout.GUTTER * 2.0
	_band_plate(band, 0.45 * alpha)
	UiFont.draw_text(self, round_title(), Vector2(cx, band.position.y + 3.0),
		UiFont.Cut.DISPLAY, Palette.with_alpha(Palette.paper, alpha), UiFont.Align.CENTER,
		0.8 * alpha)
	var y := band.position.y + 22.0
	if _round > 1:
		var leader := 0 if fight.series[0] >= fight.series[1] else 1
		_draw_score_rule(Vector2(cx, y), room,
			Palette.with_alpha(seat_colours[leader], 0.9 * alpha))
		y += 8.0
	if stance_hint == "":
		return
	var lines := PackedStringArray([stance_hint])
	if UiFont.width(stance_hint, UiFont.Cut.MICRO) > room:
		lines = stance_hint.split(HINT_BREAK, false)
	for line: String in lines:
		UiFont.draw_text(self, line, Vector2(cx, y), UiFont.Cut.MICRO,
			Palette.with_alpha(Palette.light_soft, alpha), UiFont.Align.CENTER, 0.6 * alpha)
		y += UiFont.line(UiFont.Cut.MICRO)


## The rule under the winner, cut in two by the series score: a rule each side
## of "YOU 2 - 1 CPU", the words on the rule's own line. With no room for both
## rules beside the words, the words alone.
func _draw_score_rule(at: Vector2, room: float, colour: Color) -> void:
	var cut := UiFont.Cut.MICRO
	var said := series_text()
	var width := UiFont.width(said, cut)
	var half := minf(room * 0.5, 72.0)
	var side := (half - width * 0.5 - 10.0) * 0.5
	UiFont.draw_text(self, said, Vector2(at.x, roundf(at.y + 1.5 - UiFont.cap(cut) * 0.5)),
		cut, Palette.paper, UiFont.Align.CENTER, 0.6)
	if side < 6.0:
		return
	for way: float in [-1.0, 1.0]:
		UiMarks.rule(self, Vector2(at.x + way * (width * 0.5 + 10.0 + side), at.y), side,
			colour)


## A match that has quietly stopped agreeing with itself is worse than one that
## admits it, so a desync gets the band to itself.
func _draw_desync(band: Rect2) -> void:
	var pulse := 0.55 + sin(_time * 7.0) * 0.2
	var strip := Rect2(0.0, band.position.y + band.size.y * 0.5 - 9.0, size.x, 18.0)
	draw_rect(strip, Palette.with_alpha(Palette.shadow_deep, pulse))
	UiFont.draw_text(self, "SIMULATIONS DIVERGED",
		Vector2(strip.position.x + strip.size.x * 0.5, strip.position.y + 6.0),
		UiFont.Cut.TEXT, Palette.paper, UiFont.Align.CENTER, 0.8)


## The carved plate an overlay is set on: the same band the adventure HUD uses.
func _band_plate(band: Rect2, opacity: float) -> void:
	draw_rect(band, Palette.with_alpha(Palette.shadow_deep, opacity))
	draw_rect(Rect2(band.position, Vector2(band.size.x, 1.0)),
		Palette.with_alpha(Palette.light_warm, 0.8))
	draw_rect(Rect2(band.position.x, band.end.y - 1.0, band.size.x, 1.0),
		Palette.with_alpha(Palette.light_warm, 0.5))
