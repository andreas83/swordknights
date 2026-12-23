extends GutTest
## Every pair of gifts that can be held at once, played by a bot (docs/loop.md, U4).
##
## One room, seven foes of the kinds a ruin has, and a prince who walks at the nearest
## one and does a different thing every time: cuts, throws, kicks, parries, jumps and
## plunges. He plays badly on purpose, so that he is hurt, parries late and dies.
##
## What is asked of a pair is not that he wins but that the two do not break each other:
## the hearts stay in their bounds, a death takes what it should and nothing goes
## missing before one, teeth are never owed, and a foe that is dead stays dead. And of
## all pairs together, that the bot did play: it killed, it was hurt, it died.

const DeathWatch := preload("res://tests/death_watch.gd")
const GAME_SCENE := "res://scenes/game.tscn"
const FAST := 10
const SECONDS := 8
const ROOM := """; Pairs





  @       p     j      p    w     p    j     w    D
###################################################
"""


class Bot extends PlayerInput:
	var game: Game
	var rng := RandomNumberGenerator.new()
	var _held := 0
	var _bits := 0

	func poll() -> void:
		_held -= 1
		if _held <= 0:
			_choose()
		apply_bits(_bits)

	func _choose() -> void:
		var prince := game.player
		var near: Foe = null
		for foe: Foe in Weight.foes(game.entities()):
			if foe.is_alive() and (near == null or absf(foe.position.x - prince.position.x)
					< absf(near.position.x - prince.position.x)):
				near = foe
		if near == null:
			_bits = 0
			_held = 60
			return
		var far := near.position.x - prince.position.x
		var toward := BIT_RIGHT if far > 0.0 else BIT_LEFT
		_held = 6
		if absf(far) > 70.0:
			_bits = toward
			return
		match rng.randi_range(0, 7):
			0:
				_bits = BIT_THROW | toward
			1:
				_bits = BIT_UP | BIT_ATTACK
				_held = 14
			2:
				_bits = BIT_JUMP | toward
				_held = 16
			3:
				_bits = BIT_DOWN | BIT_ATTACK
				_held = 12
			4:
				_bits = 0
				_held = 10
			5:
				_bits = toward
			_:
				_bits = toward if _bits & BIT_ATTACK else BIT_ATTACK


var _ticks := 0
var _scale := 1.0
var _steps := 0
var _kills := 0
var _wounds := 0
var _deaths := 0


func before_all() -> void:
	_ticks = Engine.physics_ticks_per_second
	_scale = Engine.time_scale
	_steps = Engine.max_physics_steps_per_frame


func after_each() -> void:
	Engine.physics_ticks_per_second = _ticks
	Engine.time_scale = _scale
	Engine.max_physics_steps_per_frame = _steps


func test_every_pair_can_be_played() -> void:
	Engine.max_physics_steps_per_frame = 8 * FAST
	Engine.physics_ticks_per_second = _ticks * FAST
	Engine.time_scale = float(FAST)
	var played := 0
	for i: int in Gifts.ALL.size():
		for j: int in range(i + 1, Gifts.ALL.size()):
			if not Gifts.quarrels(Gifts.ALL[i], Gifts.ALL[j]):
				await _play([Gifts.ALL[i], Gifts.ALL[j]], i * 100 + j)
				played += 1
	gut.p("%d pairs: %d kills, %d wounds, %d deaths" % [played, _kills, _wounds, _deaths])
	DeathWatch.expect_deaths(DeathWatch.deaths_so_far())
	assert_eq(played, 66 - 3 - 4 - 1, "all but those that quarrel")
	assert_gt(_kills, played, "the bot fought")
	assert_gt(_wounds + _deaths, played, "and was hit")
	assert_gt(_deaths, 0, "and died of it")


func _play(pair: Array, seeded: int) -> void:
	var data := AsciiLevel.new()
	data.parse(ROOM)
	var game := (load(GAME_SCENE) as PackedScene).instantiate() as Game
	game.level_source = data
	for gift: StringName in pair:
		game.gifts.take(gift)
	add_child(game)
	var bot := Bot.new()
	bot.game = game
	bot.rng.seed = seeded
	game.player.input = bot
	game.player.hurt.connect(func(_left: int) -> void: _wounds += 1)
	var dead := {}
	for foe: Foe in Weight.foes(game.entities()):
		_count(foe, dead)
	game.entities().child_entered_tree.connect(func(node: Node) -> void:
		if node is Foe:
			_count(node as Foe, dead))
	var wrong := ""
	for _i: int in SECONDS * 60:
		DeathWatch.expect_deaths(DeathWatch.deaths_so_far() + 1) # he may, at any time
		await get_tree().physics_frame
		wrong = _wrong_with(game, pair, dead)
		if wrong != "":
			break
	assert_eq(wrong, "", "%s with %s" % pair)
	_kills += dead.size()
	_deaths += game.deaths
	game.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _count(foe: Foe, dead: Dictionary) -> void:
	foe.defeated.connect(func() -> void: dead[foe.get_instance_id()] = true)


## What is broken this frame, or "".
func _wrong_with(game: Game, pair: Array, dead: Dictionary) -> String:
	var most := 1 if game.gifts.has(Gifts.CROWN) or game.gifts.has(Gifts.EDGE) else 3
	if game.player.max_health != most or game.player.health > most:
		return "%d of %d hearts" % [game.player.health, game.player.max_health]
	if game.teeth.carried < 0:
		return "owes teeth"
	var spared := game.deaths == 0 or (game.deaths == 1 and pair.has(Gifts.MERCY))
	if game.gifts.held().size() != (2 if spared else 0):
		return "holds %s after %d deaths" % [game.gifts.held(), game.deaths]
	for foe: Foe in Weight.foes(game.entities()):
		if foe.is_alive() and dead.has(foe.get_instance_id()):
			return "%s got up again" % foe.post
	return ""
