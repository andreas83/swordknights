extends GutTest
## What was found by watching the duel back (docs/fortnight.md, day 7): the moments
## that were dull or ugly, each held here by what made it so.
##
## Two computers who stood and waited for each other counted to the same number from
## the same moment, set off on the same frame and died together. One stood at a hole
## it could jump and backed away from it for three minutes. A column in front of a
## fighter hid them. A double kill was announced as one, across the fight.

const Support := preload("res://tests/duel_support.gd")
const HARD := DuelBrain.Difficulty.HARD
const SCENE := "res://scenes/duel_match.tscn"
## Pairs of computers stood in front of each other.
const PAIRS := 12
## How long either may take to do something about it, in frames.
const SOON := 200

var _wardrobe := UserData.at("user://test_duel_playback_wardrobe.cfg")


func after_each() -> void:
	Gore.reset()


func after_all() -> void:
	if FileAccess.file_exists(_wardrobe):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_wardrobe))


## --- the computer ---------------------------------------------------------------

## Both have seen the other jump and jump, so both would rather wait under the next
## one. Neither jumps. They have to stop waiting, and not on the same frame.
func test_two_who_wait_for_each_other_do_not_set_off_together() -> void:
	await wait_physics_frames(1)
	var fight := Support.spawn_match(self)
	while fight.phase == DuelMatch.Phase.COUNTDOWN:
		fight.step(0, 0)
	var middle := fight.scroll + fight.strip.zone_width() * 0.5
	var spot: Vector2 = fight.strip.find_open_ground(middle, middle)["position"]
	fight.seats[0].respawn_at(spot, 1)
	fight.seats[1].respawn_at(spot + Vector2(60.0, 0.0), -1)
	fight.step(0, 0)
	var begun := fight.write_state()
	var together := 0
	for pair: int in PAIRS:
		fight.read_state(begun)
		var left := _first_moves(fight, pair)
		assert_true(left.x >= 0 and left.y >= 0, "pair %d both moved: %s" % [pair, left])
		if left.x == left.y:
			together += 1
	assert_lt(together, PAIRS / 4, "%d of %d pairs left on one frame" % [together, PAIRS])
	fight.free()


## The frames on which each seat's computer first asks to go anywhere, the other
## one standing still before it.
func _first_moves(fight: DuelMatch, pair: int) -> Vector2i:
	var cpus: Array[DuelCpu] = [DuelCpu.new(0, HARD, pair + 100), DuelCpu.new(1, HARD, pair)]
	var left := Vector2i(-1, -1)
	for cpu: DuelCpu in cpus:
		cpu.watch(fight)
		cpu.brain._read._leaps = 3
		cpu.brain._temper._will_stop = true
	for f: int in SOON:
		for seat: int in 2:
			var bits := cpus[seat].next_bits()
			if left[seat] < 0 and bits & (PlayerInput.BIT_LEFT | PlayerInput.BIT_RIGHT) != 0:
				left[seat] = f
		fight.step(0, 0)
		for cpu: DuelCpu in cpus:
			cpu.watch(fight)
	return left


## Its middle over the hole where a slab was, its heel on the pier: that is the lip
## of a hole and nothing about to go. While the slab still burns, it is.
func test_a_hole_where_a_slab_was_is_not_a_slab_about_to_go() -> void:
	var strip := DuelStrips.open("aqueduct")
	var hazards := strip.hazards
	var at := -1
	for i: int in hazards.stone_count():
		var cell: Vector2i = hazards.stones[i]
		if strip.kind_at(cell.x - 1, cell.y) == Tiles.Kind.SOLID \
				and hazards.stone_index(cell + Vector2i.LEFT) < 0:
			at = i
			break
	assert_gte(at, 0, "a slab with a pier west of it")
	var view := DuelView.new()
	view.strip = strip
	view.stones = hazards.fresh_stones()
	var body := DuelView.Body.new()
	body.grounded = true
	body.position = Vector2(hazards.stones[at]) * 16.0 + Vector2(2.0, 0.0)
	view.stones[at] = 10
	DuelFeet.look(view)
	assert_true(DuelFeet.doomed(strip, DuelTuning.default(), body, 30), "burning, it is")
	view.stones[at] = StripHazards.FALLEN
	view.stones[at + 1] = StripHazards.FALLEN
	DuelFeet.look(view)
	assert_false(DuelFeet.doomed(strip, DuelTuning.default(), body, 30), "gone, it is not")


## At the two lips of a hole, each in the other's reach, and a thrust from either
## would end in it. Two computers put there have to do something else, and live.
func test_two_at_the_lips_of_a_hole_do_not_stand_there() -> void:
	await wait_physics_frames(1)
	for level: int in [DuelBrain.Difficulty.MEDIUM, HARD]:
		var fight := DuelMatch.new()
		add_child_autofree(fight)
		fight.fighter_scene = load("res://scenes/fighter.tscn")
		assert_true(fight.build(DuelStrips.open("aqueduct")), "the Aqueduct stands")
		while fight.phase == DuelMatch.Phase.COUNTDOWN:
			fight.step(0, 0)
		var hazards := fight.strip.hazards
		var at := -1
		for i: int in hazards.stone_count() - 1:
			var cell: Vector2i = hazards.stones[i]
			if hazards.stones[i + 1] == cell + Vector2i.RIGHT and fight.strip.zone_of_x(
					cell.x * 16.0) == fight.zone_index and hazards.stone_index(
					cell + Vector2i.LEFT) < 0:
				at = i
				break
		assert_gte(at, 0, "a pair of slabs in the middle zone")
		fight.stones[at] = StripHazards.FALLEN
		fight.stones[at + 1] = StripHazards.FALLEN
		var lip := Vector2(hazards.stones[at]) * 16.0
		fight.seats[0].respawn_at(lip + Vector2(2.0, 0.0), 1)
		fight.seats[1].respawn_at(lip + Vector2(28.0, 0.0), -1)
		var cpus: Array[DuelCpu] = [DuelCpu.new(0, level as DuelBrain.Difficulty, 5),
			DuelCpu.new(1, level as DuelBrain.Difficulty, 6)]
		var left := -1
		for f: int in SOON:
			fight.step(cpus[0].next_bits(), cpus[1].next_bits())
			for cpu: DuelCpu in cpus:
				cpu.watch(fight)
			for seat: int in 2:
				var x := (fight.seats[seat].node as Fighter).position.x
				if left < 0 and absf(x - (lip.x + 2.0 + 26.0 * seat)) > 12.0:
					left = f
		assert_gte(left, 0, "%s: one of them left the lip" % DuelBrain.level_name(level))


## --- the picture ------------------------------------------------------------------

func _scene() -> Node:
	var scene := (load(SCENE) as PackedScene).instantiate()
	scene.set("wardrobe_path", _wardrobe)
	add_child_autofree(scene)
	return scene


## The z of the canvas item as drawn, its parents' included.
func _drawn_z(item: Node) -> int:
	var z := 0
	while item is CanvasItem:
		z += (item as CanvasItem).z_index
		if not (item as CanvasItem).z_as_relative:
			break
		item = item.get_parent()
	return z


func test_no_column_stands_in_front_of_a_fighter() -> void:
	var scene := _scene()
	var view := scene.get_node(^"World/ZoneView") as ZoneView
	var fight := scene.get("fight") as DuelMatch
	var columns := 0
	for zone: int in view.realized:
		var fore := view.layer(zone, "Fore")
		columns += fore.get_used_cells().size()
		for seat: DuelSeat in fight.seats:
			var art := seat.node.get_node(^"FighterArt")
			var under := _drawn_z(fore) < _drawn_z(art) \
				or (_drawn_z(fore) == _drawn_z(art) and art.is_greater_than(fore))
			assert_true(under, "zone %d's columns are drawn before the fighter" % zone)
	assert_gt(columns, 0, "and there are columns")


func _said(hud: MatchHud) -> String:
	var options: PackedStringArray = hud.get("_flash_options")
	return options[0] if not options.is_empty() and float(hud.get("_flash")) > 0.0 else ""


func test_two_who_fall_together_are_said_as_two() -> void:
	var scene := _scene()
	var hud := scene.get_node(^"HudLayer/Hud") as MatchHud
	var fight := scene.get("fight") as DuelMatch
	(fight.seats[0].node as Fighter).kill(1)
	fight.fighter_died.emit(0, 1, Vector2.ZERO)
	assert_eq(_said(hud), "ONE DOWN", "one is one")
	(fight.seats[1].node as Fighter).kill(0)
	fight.fighter_died.emit(1, 0, Vector2.ZERO)
	assert_eq(_said(hud), "BOTH DOWN", "and two are two")
	fight.death_retracted.emit(1, fight.frame)
	assert_eq(_said(hud), "", "until the host says there was no such thing")
	fight.fighter_respawned.emit(0, Vector2.ZERO, 1)
	assert_eq(_said(hud), "ONE RETURNS")
	fight.fighter_respawned.emit(1, Vector2.ZERO, -1)
	assert_eq(_said(hud), "BOTH RETURN")


func test_a_word_is_said_over_the_fight_and_not_across_it() -> void:
	var scene := _scene()
	var hud := scene.get_node(^"HudLayer/Hud") as MatchHud
	hud.announce_round(0)
	hud.flash("ONE HAS THE INITIATIVE", "ONE LEADS")
	await wait_process_frames(3)
	assert_gt(hud.word_bottom, 0.0, "the word was drawn")
	assert_lt(hud.word_bottom, UiLayout.banner(hud.size).position.y,
		"above the band the fight is seen through")


## The last wet of a pool is a sliver. Every frame of it used to be an error: the
## engine could not cut it into triangles. GUT fails a test for an engine error, so
## drawing the whole of a pool's life is the check.
func test_blood_dries_to_nothing_without_an_error() -> void:
	Gore.use(Gore.Amount.BRUTAL)
	var strip := Support.load_strip()
	var field := GoreField.new()
	add_child_autofree(field)
	field.setup(strip)
	var middle := strip.zone_width() * 2.5
	var spot: Vector2 = strip.find_open_ground(middle, middle)["position"]
	for i: int in 6:
		field.spill(spot, i % 2, 1000 + i, 1)
	field.show_zones(PackedInt32Array([2]))
	var dry := 1000 + GoreField.WET_FRAMES + GoreField.DRY_FRAMES
	var drawn := [0]
	field.draw.connect(func() -> void: drawn[0] += 1)
	for frame: int in range(dry - 20, dry + 8):
		field.tick(frame)
		await wait_process_frames(1)
	assert_gt(drawn[0], 20, "and it was drawn while it dried")
