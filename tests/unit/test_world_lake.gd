extends GutTest
## The Lake, 2026 (scripts/worlds/lake/, docs/world-lake.md): what this world does that no
## other does. It is made of finished pictures, so most of what can go wrong in it is a
## picture that no longer says what the game is doing, and that is what is held here.
##
## What it owes the game as every world does is in test_world_designs.gd.

const GAME := preload("res://scenes/game.tscn")
const LEVEL := "res://levels/world_lake.txt"
## Root of the summed squares over a rig's fourteen weighted numbers, in units: a picture
## this near to a pose shows that pose. Without its own pictures the dive kick is 12 away; the
## worst there is now is a parry on its second frame, at 6.
const LIKE := 7.0
## docs/journey.md, "Limits": in megabytes.
const MOST_MEGABYTES := 20.0
const ROOM := """; Room
;! mark N crumbling



 @         *    p      D
########NNN##############
########   ##############
"""


func after_each() -> void:
	GameTheme.reset()
	Gore.use(Gore.Amount.BRUTAL)


func _enter(text: String = "") -> Game:
	GameTheme.use(&"lake")
	var game := GAME.instantiate() as Game
	if text == "":
		game.level_source = AsciiLevel.from_file(LEVEL)
	else:
		var data := AsciiLevel.new()
		data.parse(text)
		game.level_source = data
	add_child_autofree(game)
	return game


## tools/lake/pack.py writes the same word beside the pictures (level_print()).
func _print_of(path: String) -> String:
	var rows: PackedStringArray = []
	for row: String in FileAccess.get_file_as_string(path).split("\n"):
		if row.begins_with(";"):
			continue
		var kept := ""
		for letter: String in row:
			kept += letter if letter in "#=NX" else " "
		rows.append(kept.rstrip(" "))
	return "\n".join(rows).rstrip(" \n").sha256_text().left(16)


func test_the_ground_was_photographed_from_the_level_as_it_is() -> void:
	var game := _enter()
	assert_eq((game.world as LakeDesign).place.made_for, _print_of(LEVEL),
		"a stone was moved: film the ground again (docs/world-lake.md)")


func test_the_panorama_fills_the_view_everywhere() -> void:
	var game := _enter()
	var place := (game.world as LakeDesign).place
	await wait_process_frames(2)
	var size := game.level.world_size()
	for zoom: float in [LakeLook.FAR, LakeLook.HOME, LakeLook.NEAREST]:
		place.low = LakeLook.FIGHT_LOW if zoom > LakeLook.HOME else 0.0
		for turn: float in [deg_to_rad(LakeLook.ROUND), 0.0, deg_to_rad(LakeLook.SWINGS[-1].z)]:
			place.turn = turn
			_check_panorama(place, Vector2(180.0 * 21.0 / 9.0, 180.0) / zoom, size)


func _check_panorama(place: LakePlace, view: Vector2, size: Vector2) -> void:
	for x: float in [0.0, 0.5, 1.0]:
		for y: float in [0.0, 0.4, 0.75]:
			var seen := Rect2((size - view) * Vector2(x, y), view)
			place._place_panorama(seen, size)
			var sky := place._panorama
			var shown := Rect2(sky.position - sky.texture.get_size() * sky.scale * 0.5,
				sky.texture.get_size() * sky.scale)
			var needed := seen
			# Below the waterline it is the near water that is seen.
			needed.size.y = maxf(1.0, minf(seen.end.y, LakePlace.WATERLINE) - seen.position.y)
			assert_true(shown.encloses(needed), "at %s, %s: %s in %s" % [x, y, needed, shown])


func _apart(film: LakeFilm, points: PackedVector2Array, yaw: float) -> float:
	var wanted := PackedFloat32Array()
	for i: int in points.size():
		wanted.append(points[i].x * LakeFilm.WEIGHTS[i * 2])
		wanted.append(points[i].y * LakeFilm.WEIGHTS[i * 2 + 1])
	return sqrt(film._apart(film.nearest(points, yaw, -1), wanted,
		Vector2.from_angle(yaw) * LakeFilm.YAW_WEIGHT, INF))


## Every state and every stroke, on frames nobody filmed, finds a picture like itself.
func test_every_pose_of_his_has_a_picture() -> void:
	var game := _enter(ROOM)
	await wait_physics_frames(3)
	var player := game.player
	var art := player.get_node(^"PlayerArt") as PlayerArt
	var film := (art.costume as LakePrince).film
	art.idle_art = null
	player.set_physics_process(false)
	var poses: Dictionary = {}
	for state: Player.State in Player.State.values():
		if state == Player.State.ATTACK or state == Player.State.AIR_SLASH:
			continue
		for t: float in [0.03, 0.11, 0.21]:
			player.state = state
			player.state_time = t
			poses["%s at %.2f" % [Player.State.find_key(state), t]] = art._posture()
	for kind: StrokePoses.Kind in StrokePoses.KEYS:
		for t: float in [0.05, 0.13, 0.24]:
			poses["%s at %.2f" % [StrokePoses.Kind.find_key(kind), t]] = art._pose(
				StrokePoses.at(kind, t))
	var worst := 0.0
	for called: String in poses:
		var pose: Dictionary = poses[called]
		var yaw := float(pose["yaw"])
		pose["yaw"] = 0.0
		pose["spin"] = 0.0
		art._rig(pose)
		var points := PackedVector2Array()
		for field: StringName in LakePrince.POINTS:
			var at: Vector2 = art.get(field)
			points.append(Vector2(at.x * art._f, at.y))
		var off := _apart(film, points, yaw)
		worst = maxf(worst, off)
		assert_lt(off, LIKE, called)
	gut.p("the least like: %.1f" % worst)
	assert_gt(poses.size(), 80)


func test_he_holds_what_he_swings_whichever_way_he_faces() -> void:
	var game := _enter(ROOM)
	await wait_physics_frames(10)
	var art := game.player.get_node(^"PlayerArt") as PlayerArt
	var costume := art.costume as LakePrince
	for way: int in [1, -1]:
		game.player.facing = way
		await wait_process_frames(3)
		var hand := costume.film.hands[costume.index]
		assert_almost_eq(art._hand_front, Vector2(hand.x * way, hand.y), Vector2(0.01, 0.15),
			"his breath moves it a little")
		assert_lt(art._hand_front.distance_to(art._shoulder), 13.0)
	assert_gt(costume.frames_drawn, 5)


## The glove is darker than the habit: a hand filmed inside the cloth is a sword that hangs
## beside him. Asked of him standing, which is where it had happened and where a player has the
## time to see it.
func test_the_hand_on_the_sword_is_outside_the_habit() -> void:
	var film := LakeFilm.of("red")
	var sheet := film.sheet.get_image()
	if sheet.is_compressed():
		sheet.decompress()
	var i := film.clips.find("idle")
	var hand := _light_at(film, sheet, i, film.hands[i])
	var habit := _light_at(film, sheet, i, film.waists[i].lerp(film.heads[i], 0.5))
	assert_gt(habit, 0.1, "there is a habit to compare with")
	assert_lt(hand, habit * 0.7, "his grip is a glove and not cloth")


## The middle one of the pixels round a point of picture `i`: the cord crosses some of them.
func _light_at(film: LakeFilm, sheet: Image, i: int, at: Vector2) -> float:
	var middle := Vector2i(film.cuts[i].position + (at - film.corners[i]) * film.ppu)
	var lights: Array[float] = []
	for x: int in range(-3, 4):
		for y: int in range(-3, 4):
			lights.append(sheet.get_pixelv(middle + Vector2i(x, y)).get_luminance())
	lights.sort()
	return lights[lights.size() / 2]


## A roll ends in the very pose he stands in, with his coat still in the air.
func test_he_stands_calm_whatever_he_did_before() -> void:
	var game := _enter(ROOM)
	await wait_physics_frames(3)
	var art := game.player.get_node(^"PlayerArt") as PlayerArt
	var film := (art.costume as LakePrince).film
	game.player.set_physics_process(false)
	art.idle_art = null
	game.player.state = Player.State.IDLE
	game.player.state_time = 1.0
	art._rig(art._posture())
	var points := PackedVector2Array()
	for field: StringName in LakePrince.POINTS:
		var at: Vector2 = art.get(field)
		points.append(Vector2(at.x * art._f, at.y))
	for before: int in film.count():
		var shown := film.clips[film.nearest(points, 0.0, before)]
		assert_has(["idle", "walk"], shown, "after %s" % film.clips[before])


func test_a_guard_raises_his_sword_on_the_frame_he_always_did() -> void:
	var game := _enter(ROOM)
	await wait_physics_frames(3)
	var guard: Patrol = null
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		if node is Patrol and (node as Patrol).level == game.level:
			guard = node as Patrol
	var art := guard.get_node(^"Art") as LakeGuard
	guard.set_physics_process(false)
	var clips := {}
	for state: Patrol.State in [Patrol.State.WALK, Patrol.State.WINDUP, Patrol.State.STRIKE,
			Patrol.State.RECOVER, Patrol.State.STAGGER]:
		guard.state = state
		guard.state_time = 0.2 if state != Patrol.State.STRIKE else 0.1
		await wait_process_frames(2)
		clips[state] = art.film.clips[art.index]
	assert_eq(clips[Patrol.State.WINDUP], "windup")
	assert_ne(clips[Patrol.State.WALK], "windup")
	assert_ne(clips[Patrol.State.STRIKE], "windup")
	assert_eq(clips[Patrol.State.STAGGER], "stagger")


func test_ice_breaks_under_him_and_he_goes_in() -> void:
	var game := _enter(ROOM)
	await wait_physics_frames(10)
	var stone := get_tree().get_first_node_in_group(CrumblingStone.GROUP) as CrumblingStone
	assert_not_null(stone.get_node_or_null(^"Ice"), "it is ice that is shown")
	assert_eq(stone.self_modulate.a, 0.0, "and not the city's slab")
	var place := (game.world as LakeDesign).place
	assert_gt(place._splashed, 50.0, "still water")
	game.player.position = Vector2(9.5 * 16.0, 4.0 * 16.0)
	game.player.velocity = Vector2.ZERO
	await wait_until(func() -> bool: return place._splashed < 1.0, 4.0)
	assert_lt(place._splashed, 1.0, "a plate went in, and the water shows it")
	assert_almost_eq(place._splash.x, 9.5 * 16.0, 25.0)


func test_no_light_is_left_on_a_man_nobody_hit() -> void:
	var game := _enter(ROOM)
	await wait_physics_frames(10)
	var art := game.player.get_node(^"PlayerArt") as PlayerArt
	assert_eq(art._flash, 0.0)
	assert_eq((art.costume as LakePrince).wounds, 0)
	game.player.health = maxi(1, game.player.max_health - 1)
	await wait_process_frames(2)
	assert_eq((art.costume as LakePrince).wounds, 1, "a lost heart is on him")


func test_the_pictures_are_worth_their_download() -> void:
	var bytes := 0
	var many := 0
	for file: String in DirAccess.get_files_at("res://themes/lake"):
		if not file.ends_with(".import"):
			continue
		var from := ConfigFile.new()
		assert_eq(from.load("res://themes/lake/" + file), OK)
		var made := FileAccess.open(String(from.get_value("remap", "path")), FileAccess.READ)
		assert_not_null(made, "%s is imported" % file)
		bytes += made.get_length()
		many += 1
	# A film is not imported: the file is what is shipped.
	for which: int in LakeReel.FILMS:
		var file: String = LakeReel.FILMS[which]["file"]
		var film := FileAccess.open(file, FileAccess.READ)
		assert_not_null(film, "%s is there" % file)
		if film != null:
			bytes += film.get_length()
	gut.p("%d pictures and the films, %.1f MB" % [many, bytes / 1048576.0])
	assert_gt(many, 10)
	assert_lt(bytes / 1048576.0, MOST_MEGABYTES)
