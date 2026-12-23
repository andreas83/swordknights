extends GutTest
## The doves hold it against him (DoveGrudge, DoveQuarrel).
##
## Held here: running at a flock is remembered once a flock and walking is not,
## and nor is what a cat does; a dove cut down counts for more; it is on disk
## and comes in three stages; a dropping finds a prince who stands still and
## costs him nothing; one relic a level is carried off, and a quick hand is
## quicker; the funeral stands on clear floor near the start of every chapter
## that has daylight and in none that has not; and a relic left kneeling ends
## all of it, while kneeling without one does not.

const GAME_SCENE := "res://scenes/game.tscn"
const YARD := """; Dove Yard





  @          v       *              D
######################################
"""
const DUSK := """;! time dusk
; Dusk Yard





  @          v       *              D
######################################
"""
const DAYLIGHT: Array[String] = ["level_01", "chapter_02", "chapter_03"]
const EVENING: Array[String] = ["chapter_04", "chapter_05"]


class ScriptedInput extends PlayerInput:
	var bits := 0

	func poll() -> void:
		apply_bits(bits)


var _game: Game
var _input: ScriptedInput


func _play(data: AsciiLevel) -> DoveQuarrel:
	_game = (load(GAME_SCENE) as PackedScene).instantiate() as Game
	_game.level_source = data
	add_child_autofree(_game)
	_input = ScriptedInput.new()
	_game.player.input = _input
	await wait_physics_frames(3)
	return _game.get_node("DoveQuarrel") as DoveQuarrel


func _yard(text: String = YARD) -> DoveQuarrel:
	var data := AsciiLevel.new()
	data.parse(text)
	return await _play(data)


func _find(kind: Script) -> Node:
	for node: Node in _game.entities().get_children():
		if is_instance_of(node, kind) and not node.is_queued_for_deletion():
			return node
	return null


## At `flock`, holding `bits`, until it goes up or he is past it.
func _approach(flock: DoveFlock, bits: int) -> void:
	_game.player.put_at(flock.spot() - Vector2(96.0, 0.0))
	await wait_physics_frames(2)
	_input.bits = bits
	for _frame: int in 300:
		await wait_physics_frames(1)
		if not flock.is_settled() or _game.player.position.x > flock.spot().x:
			break
	_input.bits = 0


func test_running_at_them_is_remembered_once_a_flock() -> void:
	await _yard()
	var flock := _find(DoveFlock) as DoveFlock
	await _approach(flock, PlayerInput.BIT_RIGHT | PlayerInput.BIT_WALK)
	assert_eq(DoveGrudge.points(), 0, "a walker is nobody")
	flock.startle(flock.spot().x)
	assert_eq(DoveGrudge.points(), 0, "and what a cat does is the cat's")
	for time: int in 2:
		for _frame: int in 600:
			if flock.is_settled():
				break
			await wait_physics_frames(1)
		assert_true(flock.is_settled(), "they came down again")
		await _approach(flock, PlayerInput.BIT_RIGHT)
		assert_false(flock.is_settled(), "and he put them up")
		assert_eq(DoveGrudge.points(), DoveGrudge.STARTLED, "once")


func test_a_dove_cut_down_counts_for_more_and_is_gone() -> void:
	await _yard()
	var flock := _find(DoveFlock) as DoveFlock
	var before := flock.count
	var contact := Contact.new()
	contact.feet = flock.spot()
	contact.body = Rect2(flock.spot() - Vector2(4.0, 20.0), Vector2(8.0, 20.0))
	contact.blade = Rect2(flock.spot() - Vector2(60.0, 6.0), Vector2(120.0, 7.0))
	flock.meet(contact)
	assert_lt(flock.count, before, "there are fewer of them")
	assert_eq(DoveGrudge.points(), (before - flock.count) * DoveGrudge.KILLED)


func test_the_grudge_comes_in_three_stages_and_a_broken_file_is_none() -> void:
	assert_eq(DoveGrudge.stage(), DoveGrudge.NOTHING)
	for stage: int in DoveGrudge.STAGES.size():
		DoveGrudge.forgive()
		DoveGrudge.add(DoveGrudge.STAGES[stage] - 1)
		assert_eq(DoveGrudge.stage(), stage, "one short of it")
		DoveGrudge.add(1)
		assert_eq(DoveGrudge.stage(), stage + 1)
	var file := FileAccess.open(UserData.at(DoveGrudge.PATH), FileAccess.WRITE)
	file.store_string("[doves]\npoints=\"many\"\n")
	file.close()
	assert_eq(DoveGrudge.points(), 0)


func test_a_dropping_finds_him_and_costs_nothing() -> void:
	DoveGrudge.add(DoveGrudge.STAGES[0])
	var quarrel := await _yard()
	assert_eq(quarrel.stage, DoveGrudge.DROPPINGS)
	for _frame: int in 900:
		await wait_physics_frames(1)
		if quarrel.hits > 0:
			break
	assert_eq(quarrel.hits, 1, "within fifteen seconds of standing about")
	assert_eq(_game.player.health, Tuning.MAX_HEALTH)
	assert_false(quarrel.funeral.is_finite(), "nobody is being buried yet")


func test_a_relic_is_carried_off_from_under_his_nose() -> void:
	DoveGrudge.add(DoveGrudge.STAGES[1])
	await _yard()
	var relic := _find(Relic) as Relic
	_game.player.put_at(Vector2(relic.position.x - 50.0, _game.player.position.y))
	await wait_physics_frames(50)
	assert_true(relic.is_taken(), "it is off")
	_input.bits = PlayerInput.BIT_RIGHT
	await wait_physics_frames(50)
	assert_eq(_game.relics, 0, "and not to him")
	assert_eq(_game.relics_total, 1, "but it is still one of the level's")


func test_a_quick_hand_is_quicker() -> void:
	DoveGrudge.add(DoveGrudge.STAGES[1])
	await _yard()
	var relic := _find(Relic) as Relic
	_game.player.put_at(Vector2(relic.position.x - 50.0, _game.player.position.y))
	await wait_physics_frames(6)
	_game.player.put_at(Vector2(relic.position.x, _game.player.position.y))
	await wait_physics_frames(60)
	assert_eq(_game.relics, 1)


func test_the_funeral_stands_on_clear_floor_in_every_daylight_chapter() -> void:
	DoveGrudge.add(DoveGrudge.STAGES[2])
	for chapter: String in DAYLIGHT:
		var quarrel := await _play(AsciiLevel.from_file("res://levels/%s.txt" % chapter))
		assert_true(quarrel.funeral.is_finite(), "%s has one" % chapter)
		var under := quarrel.funeral + Vector2(0.0, 4.0)
		for x: float in [-32.0, 0.0, 32.0]:
			assert_true(_game.level.is_solid_at(under + Vector2(x, 0.0)), chapter)
		_game.free()
	for chapter: String in EVENING:
		var quarrel := await _play(AsciiLevel.from_file("res://levels/%s.txt" % chapter))
		assert_eq(quarrel.stage, DoveGrudge.NOTHING, "%s: they are asleep" % chapter)
		_game.free()
	var dusk := await _yard(DUSK)
	assert_eq(dusk.stage, DoveGrudge.NOTHING)


func test_a_relic_left_kneeling_ends_it() -> void:
	DoveGrudge.add(DoveGrudge.STAGES[2])
	var quarrel := await _yard()
	var flock := _find(DoveFlock) as DoveFlock
	_game.player.put_at(flock.spot() - Vector2(20.0, 0.0))
	await wait_physics_frames(4)
	_input.bits = PlayerInput.BIT_DOWN
	await wait_physics_frames(90)
	assert_eq(DoveGrudge.stage(), DoveGrudge.FUNERAL, "sorry is not enough")
	_game.relics = 1
	await wait_physics_frames(20)
	assert_eq(DoveGrudge.stage(), DoveGrudge.FUNERAL, "nor is a moment")
	await wait_physics_frames(60)
	assert_eq(DoveGrudge.points(), 0, "a relic is")
	assert_eq(_game.relics, 0, "and it is gone")
	assert_eq(quarrel.stage, DoveGrudge.NOTHING, "at once, and not from the next level on")
	assert_true(Deeds.has(Deeds.DOVES_FORGIVEN))
