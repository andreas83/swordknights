extends GutTest
## The Moon in its parts (levels/world_moon.txt to _6.txt, docs/journey.md, "Its six parts,
## on the Moon"): what all of them owe, wherever on it they are.
##
## Held here: every part reads clean and is proved under the Moon's own pull; every torch can
## be come back to; three relics, each within a jump of a floor the proof stands on; a place of
## its own for each; nobody gets through a part whose own thing is taken out of it; and the
## journey ends behind the last mirror and behind no other.

const GAME := preload("res://scenes/game.tscn")
const FIRST := "res://levels/world_moon.txt"
const NEEDED := {"sea": "dust", "shaft": "breath", "evening": "daylit", "far": "house",
	"last": "orbit"}


class LastHand extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


func after_each() -> void:
	GameTheme.reset()
	Realm.leave()


func _parts() -> Array[AsciiLevel]:
	var out: Array[AsciiLevel] = []
	for part: Dictionary in Campaign.entries_of(&"moon"):
		out.append(AsciiLevel.from_file(String(part["file"])))
	assert_gt(out.size(), 1, "the Moon has more than one part")
	return out


func _sheet(level: AsciiLevel) -> String:
	return String((level.directive("sheet").get("args", ["none"]) as Array)[0])


func _cells(level: AsciiLevel, kind: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for post: Dictionary in level.entities:
		if String(post["kind"]) == kind:
			out.append(post["cell"])
	return out


func test_every_part_is_proved_and_every_torch_in_it() -> void:
	for level: AsciiLevel in _parts():
		assert_eq(Array(level.problems), [], _sheet(level))
		assert_eq(Array(EntityRegistry.problems_in(level)), [], _sheet(level))
		assert_true(bool(LevelReachability.verify(level)["ok"]), "%s is proved" % _sheet(level))
		var torches := _cells(level, "torch")
		assert_gte(torches.size(), 2, "%s has torches" % _sheet(level))
		assert_eq(Game.checkpoint_cells(level).size(), torches.size(),
			"%s: every one can be come back to" % _sheet(level))


func test_every_part_has_three_relics_somebody_can_reach() -> void:
	for level: AsciiLevel in _parts():
		var stood: Dictionary = LevelReachability.survey(level)["reached"]
		var relics := _cells(level, "relic")
		assert_eq(relics.size(), 3, _sheet(level))
		for relic: Vector2i in relics:
			var near := false
			for x: int in range(-1, 2):
				for y: int in range(0, 5):
					near = near or stood.has(relic + Vector2i(x, y))
			assert_true(near, "%s: the relic at %s" % [_sheet(level), relic])


func test_every_part_is_a_place_of_its_own() -> void:
	var seen := {}
	for level: AsciiLevel in _parts():
		var script := MoonGround.of(level)
		assert_false(seen.has(script.get_script()), _sheet(level))
		seen[script.get_script()] = true
		script.free()


func test_the_journey_ends_behind_the_last_mirror_only() -> void:
	var parts := _parts()
	for at: int in parts.size():
		assert_eq(MoonGround.is_the_end(parts[at]), at == parts.size() - 1, _sheet(parts[at]))


func test_nobody_gets_over_the_plain_who_weighs_what_he_weighs() -> void:
	var heavy := AsciiLevel.new()
	heavy.parse(FileAccess.get_file_as_string(FIRST).replace(";! realm moon\n", ""))
	assert_eq(Array(heavy.problems), [])
	assert_false(bool(LevelReachability.verify(heavy)["ok"]))


func test_nobody_gets_through_without_what_the_part_is_about() -> void:
	for level: AsciiLevel in _parts().slice(1):
		var kind := String(NEEDED.get(_sheet(level), ""))
		assert_ne(kind, "", "%s says what it is about" % _sheet(level))
		var without: Array[Dictionary] = []
		for post: Dictionary in level.entities:
			if String(post["kind"]) != kind:
				without.append(post)
		assert_lt(without.size(), level.entities.size(), "%s has a %s" % [_sheet(level), kind])
		level.entities.assign(without)
		assert_false(bool(LevelReachability.verify(level)["ok"]),
			"%s without a %s" % [_sheet(level), kind])


## The end of the journey, in the part it stands in and not in a room built for it.
func test_a_blow_at_the_last_mirror_sends_him_home_and_the_mirror_still_opens() -> void:
	GameTheme.use(&"moon")
	var game := GAME.instantiate() as Game
	game.level_source = AsciiLevel.from_file("res://levels/world_moon_6.txt")
	add_child_autofree(game)
	var hand := LastHand.new()
	game.player.input = hand
	await wait_physics_frames(4)
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		node.queue_free()
	var gerald := game.world.gerald as MoonGerald
	game.player.position = Vector2(13.0 * 16.0, gerald.global_position.y)
	hand.bits = PlayerInput.BIT_LEFT
	await wait_until(func() -> bool:
		return game.player.position.x - gerald.global_position.x < 16.0, 4.0)
	assert_false(gerald.gone_home, "nobody has struck him")
	hand.bits = PlayerInput.BIT_LEFT | PlayerInput.BIT_ATTACK
	await wait_until(func() -> bool: return gerald.gone_home, 1.0)
	assert_true(gerald.gone_home)
	hand.bits = PlayerInput.BIT_LEFT
	await wait_until(func() -> bool: return game.phase != Game.Phase.PLAYING, 6.0)
	assert_ne(game.phase, Game.Phase.PLAYING, "through the mirror")
	assert_true(Deeds.has(Deeds.GERALD_EARTH))
	assert_false(Deeds.has(Deeds.GERALD_ORBIT), "one ending at a time")


## Every world's: where one comes from the right, he once waited behind the glass, and
## whoever wanted to send him home was through it first.
func test_gerald_waits_on_the_side_one_comes_from() -> void:
	for right: String in ["comic_3", "comic_5", "moon_5", "moon_6", "comic", "china_4", "moon"]:
		GameTheme.use(StringName(right.get_slice("_", 0)))
		var game := GAME.instantiate() as Game
		game.level_source = AsciiLevel.from_file("res://levels/world_%s.txt" % right)
		add_child_autofree(game)
		await wait_physics_frames(2)
		var side := 1.0 if right in ["comic_3", "comic_5", "moon_5", "moon_6"] else -1.0
		assert_eq(game.world.gerald.side, side, right)
		assert_eq(signf(game.world.gerald.position.x), side, right)
		game.queue_free()
		await wait_physics_frames(2)
		GameTheme.reset()
