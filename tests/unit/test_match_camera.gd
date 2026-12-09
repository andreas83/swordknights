extends GutTest
## The duel camera on a match (scripts/duel/match_camera.gd), standing in front
## of a phone's screen through its seam: 2400 x 1080, six pixels a unit.
##
## Held here: through matches of biased random play -- runs, swings, kills,
## respawns ahead, the window dragged along the strip -- every living fighter
## inside the playable window is inside the view on every frame; while a
## fighter is down the frame stands back to the far level; a fighter who comes
## back is on screen from its first frame, in the window or just beyond it,
## and the scale does not cut on that frame; and the camera is presentation: a
## match framed every frame and one never framed step to the same bytes.
##
## The owner's words for what the return tests hold were "respawn is often
## outside the visible area". Each was seen to fail: with the lead put back to
## a screen and a half, every return is off the screen; with the camera
## holding only what is in the window, a fighter back just beyond it is out of
## the view, and one back inside it walks out of the view through the window's
## open leading edge as they give ground; and with nothing awaited, the scale
## cuts on the frame of a return wherever the far level does not already hold
## both (a tablet, at 9 pixels a texel, and every return beyond the window).
##
## On the match's placeholder fighter, as the match's own suites are: these
## test the camera against the rope, and need no physics space.

const Support := preload("res://tests/duel_support.gd")
const DT := 1.0 / 60.0
const PHONE := Vector2(2400.0, 1080.0)
## Screens a return is judged on, with their pixels per unit: a phone, a
## desktop, a small window, and a 4:3 tablet -- whose far level shows 227 px,
## less than a respawn's lead, so it is the one that has to stand back.
const SCREENS: Array[Array] = [
	[PHONE, 6.0], [Vector2(1920.0, 1080.0), 6.0], [Vector2(1280.0, 720.0), 4.0],
	[Vector2(2048.0, 1536.0), 1536.0 / 180.0],
]
## The most the scale may move in one frame without it being a cut: an eased
## step is under one percent a frame at its quickest.
const SMOOTH := 0.02

var _strip: ZoneStrip


func before_all() -> void:
	_strip = Support.load_strip()


func _match(strip: ZoneStrip = null) -> DuelMatch:
	var fight := DuelMatch.new()
	add_child_autofree(fight)
	assert_true(fight.build(strip if strip != null else _strip), "the match builds")
	return fight


func _camera(fight: DuelMatch, screen: Vector2 = PHONE, per_unit: float = 6.0) -> MatchCamera:
	var camera := MatchCamera.new()
	camera.screen_pixels = screen
	camera.pixels_per_unit = per_unit
	add_child_autofree(camera)
	camera.setup(fight)
	return camera


## The fighters that must be on screen and are not, as text; empty when none.
func _lost(fight: DuelMatch, camera: MatchCamera) -> String:
	var view := camera.view_rect()
	var out := ""
	for slot: int in 2:
		if not fight.is_fighter_alive(slot):
			continue
		var at := fight.fighter_position(slot)
		if at.x < fight.scroll or at.x > fight.scroll + _strip.zone_width():
			continue # outside the window: a respawn ahead, not yet reachable
		var body := Rect2(at.x - 4.5, at.y - 22.0, 9.0, 22.0)
		if not view.encloses(body):
			out += "seat %d at %s outside %s; " % [slot, at, view]
	return out


func test_every_fighter_in_the_window_is_always_on_screen() -> void:
	for screen: Array in [[PHONE, 6.0], [Vector2(1920, 1080), 6.0], [Vector2(1280, 720), 4.0]]:
		for stream_seed: int in [5, 17]:
			var fight := _match()
			var camera := _camera(fight, screen[0], screen[1])
			var stream := Support.input_stream(3600, stream_seed)
			var first := ""
			var kills := 0
			var closest := 0
			for frame: int in stream.size():
				var deaths := fight.kills[0] + fight.kills[1]
				fight.step(stream[frame].x, stream[frame].y)
				if fight.kills[0] + fight.kills[1] > deaths:
					kills += 1
					camera.kill_beat(fight.fighter_position(1 if fight.respawn[1] > 0.0 else 0))
				camera._process(DT)
				closest = maxi(closest, camera.framing.level)
				var lost := _lost(fight, camera)
				if first == "" and lost != "":
					first = "frame %d: %s" % [frame, lost]
			assert_eq(first, "", "%s, seed %d: nobody framed out" % [screen[0], stream_seed])
			assert_gt(kills, 0, "%s, seed %d: the play had kills in it" % [screen[0],
				stream_seed])
			assert_lte(closest, camera.framing.far_level(),
				"%s, seed %d: and never came in closer than far: the scale is fixed"
					% [screen[0], stream_seed])
			fight.queue_free()
			camera.queue_free()


func test_a_kill_stands_the_frame_back_and_the_respawn_is_in_it() -> void:
	var fight := _match()
	while fight.phase == DuelMatch.Phase.COUNTDOWN:
		fight.step(0, 0)
	var camera := _camera(fight)
	var middle := fight.scroll + _strip.zone_width() * 0.5
	for slot: int in 2:
		var x := middle + (-16.0 if slot == 0 else 16.0)
		fight.seats[slot].respawn_at(Vector2(x, _strip.ground_row(floori(x / 16.0)) * 16.0),
			1 if slot == 0 else -1)
	for _frame: int in 240:
		fight.step(0, 0)
		camera._process(DT)
	assert_eq(camera.framing.level, camera.framing.close_level(), "close together: close")

	var fell := fight.fighter_position(1)
	fight.seats[1].kill(0)
	fight.step(0, 0)
	camera.kill_beat(fell)
	for _frame: int in roundi((MatchFraming.KILL_HOLD - 0.1) / DT):
		fight.step(0, 0)
		camera._process(DT)
	assert_eq(camera.framing.level, camera.framing.close_level(), "held on the kill")
	assert_true(camera.view_rect().has_point(fell), "with the body's spot in frame")
	for _frame: int in 60:
		fight.step(0, 0)
		camera._process(DT)
	assert_eq(camera.framing.level, camera.framing.far_level(),
		"then stood back while seat two is down")

	# Seat one stands, leading west; seat two is back two seconds after it fell,
	# in the window, and on the screen on that frame.
	var seen_at := -1
	var back_at := -1
	for frame: int in 60 * 3:
		fight.step(0, 0)
		camera._process(DT)
		if not fight.is_fighter_alive(1):
			continue
		if back_at < 0:
			back_at = frame
		if camera.view_rect().has_point(fight.fighter_position(1) + Vector2(0.0, -11.0)) \
				and seen_at < 0:
			seen_at = frame
		if back_at >= 0 and seen_at >= 0:
			break
	assert_gte(back_at, 0, "the respawned fighter came back")
	assert_eq(seen_at, back_at, "and was on the screen on that frame")


## --- a fighter comes back on screen ----------------------------------------------

func _on_screen(camera: MatchCamera, at: Vector2) -> bool:
	return camera.view_rect().encloses(Rect2(at.x - 4.5, at.y - 22.0, 9.0, 22.0))


## A place in the middle zone for seat one to kill from, leading west: the one
## whose respawn lands furthest ahead, in the window (`beyond` false) or past
## its leading wall. Returns the leader's feet, or INF when the strip has none.
func _kill_spot(strip: ZoneStrip, beyond: bool) -> Vector2:
	var left := strip.zone_left(strip.zone_count() / 2)
	var best := Vector2.INF
	var most := 0.0
	for x: int in range(int(left) + 24, int(left + strip.zone_width() * 0.5), 4):
		var column := floori(float(x) / ZoneStrip.TILE)
		if not strip.is_open_ground(column) or not strip.is_open_ground(column - 1):
			continue
		var plan := MatchPlacement.ahead_of(strip, float(x), -1, DuelMatch.RESPAWN_LEAD,
			DuelMatch.RESPAWN_NEAREST)
		var ahead := float(x) - (plan["position"] as Vector2).x
		if (ahead > DuelMatch.RESPAWN_LEAD) == beyond and ahead > most:
			most = ahead
			best = Vector2(float(x), float(strip.ground_row(column) * ZoneStrip.TILE))
	return best


## Seat one kills seat two from `feet` and stands; the camera watches the wait
## and the return. Returns what the frame of the return looked like.
func _a_return(strip: ZoneStrip, feet: Vector2, screen: Array) -> Dictionary:
	var fight := _match(strip)
	while fight.phase == DuelMatch.Phase.COUNTDOWN:
		fight.step(0, 0)
	fight.seats[0].respawn_at(feet, -1)
	fight.seats[1].respawn_at(feet + Vector2(-16.0, 0.0), 1)
	var camera := _camera(fight, screen[0], screen[1])
	for _frame: int in 120:
		fight.step(0, 0)
		camera._process(DT)
	fight.seats[1].kill(0)
	fight.step(0, 0)
	camera.kill_beat(fight.fighter_position(1))
	var before := camera.framing.shown
	var out := {"back": false}
	for _frame: int in 200:
		before = camera.framing.shown
		fight.step(0, 0)
		camera._process(DT)
		if fight.is_fighter_alive(1):
			break
	if not fight.is_fighter_alive(1):
		return out
	var at := fight.fighter_position(1)
	out["back"] = true
	out["ahead"] = fight.fighter_position(0).x - at.x
	out["in_window"] = at.x >= fight.scroll
	out["seen"] = _on_screen(camera, at) and _on_screen(camera, fight.fighter_position(0))
	out["cut"] = absf(camera.framing.shown - before) / before
	out["level"] = camera.framing.level
	# And it stays in view: while both stand; while the one who came back gives
	# ground, away from the leader, which only the hard rule follows -- the
	# frame that stood back for the spot was sized for the spot; and while the
	# leader comes on. Once out of the leader's reach nothing is claimed.
	out["kept"] = true
	var held := true
	for frame: int in 600:
		var retreat := PlayerInput.BIT_LEFT if frame >= 120 and frame < 180 else 0
		fight.step(PlayerInput.BIT_LEFT if frame >= 300 else 0, retreat)
		camera._process(DT)
		if not fight.is_fighter_alive(0) or not fight.is_fighter_alive(1):
			break
		var gap := absf(fight.fighter_position(1).x - fight.fighter_position(0).x)
		out["widest"] = maxf(float(out.get("widest", 0.0)), gap)
		if gap > DuelMatch.RESPAWN_REACH:
			held = false
		if held and not _on_screen(camera, fight.fighter_position(1)):
			out["kept"] = false
	return out


func test_a_fighter_comes_back_on_screen_in_the_window() -> void:
	for id: String in DuelStrips.IDS:
		var strip := DuelStrips.open(id)
		var feet := _kill_spot(strip, false)
		assert_ne(feet, Vector2.INF, "%s has a kill with the respawn in the window" % id)
		if feet == Vector2.INF:
			continue
		for screen: Array in SCREENS:
			var back := _a_return(strip, feet, screen)
			var name := "%s, %s" % [id, screen[0]]
			assert_true(bool(back["back"]), "%s: seat two came back" % name)
			assert_true(bool(back.get("in_window", false)), "%s: inside the window" % name)
			assert_true(bool(back.get("seen", false)),
				"%s: on screen, with the leader, on the frame it is back (%.0f px ahead)"
					% [name, float(back.get("ahead", 0.0))])
			assert_lt(float(back.get("cut", 1.0)), SMOOTH,
				"%s: and the frame was already standing back for it: no cut" % name)
			assert_true(bool(back.get("kept", false)),
				"%s: kept in view while it stands, gives ground and is come for" % name)
			gut.p("%s: back %.0f px ahead at level %d, %.0f px apart at the widest"
				% [name, float(back.get("ahead", 0.0)), int(back.get("level", 0)),
					float(back.get("widest", 0.0))])


func test_a_fighter_comes_back_on_screen_just_beyond_the_window() -> void:
	var tried := 0
	for id: String in DuelStrips.IDS:
		var strip := DuelStrips.open(id)
		var feet := _kill_spot(strip, true)
		if feet == Vector2.INF:
			continue
		tried += 1
		for screen: Array in SCREENS:
			var back := _a_return(strip, feet, screen)
			var name := "%s, %s" % [id, screen[0]]
			assert_true(bool(back["back"]), "%s: seat two came back" % name)
			assert_false(bool(back.get("in_window", true)),
				"%s: beyond the window's leading wall" % name)
			assert_true(bool(back.get("seen", false)),
				"%s: on screen, with the leader, on the frame it is back (%.0f px ahead)"
					% [name, float(back.get("ahead", 0.0))])
			assert_lt(float(back.get("cut", 1.0)), SMOOTH,
				"%s: and the frame was already standing back for it: no cut" % name)
			assert_true(bool(back.get("kept", false)),
				"%s: kept in view while it stands, gives ground and is come for" % name)
			gut.p("%s: back %.0f px ahead at level %d, %.0f px apart at the widest"
				% [name, float(back.get("ahead", 0.0)), int(back.get("level", 0)),
					float(back.get("widest", 0.0))])
	assert_gt(tried, 0, "some strip has a kill whose respawn is beyond the window")


## Through random play, with the leader running and the spot hopping ahead of
## them: every fighter who comes back is in view from that frame until the
## window has them, they are down again, or they have gone out of the leader's
## reach. Random play kills rarely and its returns are in the window; the ones
## beyond it are the test above's.
func test_nobody_comes_back_out_of_sight() -> void:
	var strip := _strip
	for screen: Array in SCREENS:
		var fight := _match(strip)
		var camera := _camera(fight, screen[0], screen[1])
		var watched: Array[bool] = [false, false]
		var returns: Array[int] = [0]
		fight.fighter_respawned.connect(func(slot: int, _at: Vector2, _facing: int) -> void:
			watched[slot] = true
			returns[0] += 1)
		var stream := Support.input_stream(3600, 17)
		var first := ""
		for frame: int in stream.size():
			var deaths := fight.kills[0] + fight.kills[1]
			fight.step(stream[frame].x, stream[frame].y)
			if fight.kills[0] + fight.kills[1] > deaths:
				camera.kill_beat(fight.fighter_position(1 if fight.respawn[1] > 0.0 else 0))
			camera._process(DT)
			for slot: int in 2:
				if not watched[slot]:
					continue
				var at := fight.fighter_position(slot)
				var leader := fight.leader_slot()
				var inside := at.x >= fight.scroll and at.x <= fight.scroll + strip.zone_width()
				if not fight.is_fighter_alive(slot) or inside or leader < 0 \
						or not fight.is_fighter_alive(leader) \
						or absf(at.x - fight.fighter_position(leader).x) \
							> DuelMatch.RESPAWN_REACH:
					watched[slot] = false
				elif first == "" and not _on_screen(camera, at):
					first = "frame %d: seat %d at %s outside %s" % [frame, slot, at,
						camera.view_rect()]
		assert_gt(returns[0], 0, "%s: the play had returns in it" % screen[0])
		assert_eq(first, "", "%s: nobody came back out of sight" % screen[0])
		fight.queue_free()
		camera.queue_free()


func test_the_camera_is_presentation() -> void:
	var plain := _match()
	var framed := _match()
	var camera := _camera(framed)
	var stream := Support.input_stream(1800, 5)
	var parted := -1
	var kills := 0
	for frame: int in stream.size():
		plain.step(stream[frame].x, stream[frame].y)
		var deaths := framed.kills[0] + framed.kills[1]
		framed.step(stream[frame].x, stream[frame].y)
		if framed.kills[0] + framed.kills[1] > deaths:
			kills += 1
			camera.kill_beat(framed.fighter_position(0))
		camera._process(DT)
		if parted < 0 and (plain.checksum() != framed.checksum()
				or plain.write_state() != framed.write_state()):
			parted = frame
	assert_gt(kills, 0, "through kills, holds and respawns")
	assert_eq(parted, -1, "framed every frame, the match steps to the same bytes")
