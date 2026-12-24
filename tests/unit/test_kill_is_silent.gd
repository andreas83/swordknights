extends GutTest
## No words at a kill, anywhere but in the Comic. The owner's rule: what a kill earns, its
## sound and its blood stay, and nobody comments on it.
##
## Held here by listening to every line that is drawn (UiFont.listener) while people die
## in more than one way, FURY is made and FURY is spent: in the city, in China, at the
## Lake, on the Moon and in a duel. Numbers are counts and may change. The Comic is the check
## on the check: it has words for a kill, and if they are not heard, nothing here is worth
## anything.

const GAME := preload("res://scenes/game.tscn")
const DUEL := "res://scenes/duel_match.tscn"
const ROOM := """;! panel x=0-39 y=0-6 look=dawn HERE
; Room



 @              p     p    p     p    D
#######################################
#######################################
"""
## As long as anything said of a kill was ever on the screen, and a little more.
const AFTER := 100
## The line under the rope that names its arrow. It stands there all match.
const ROPE := ["ONE PUSHING WEST", "TWO PUSHING EAST"]

var _heard: Dictionary = {}


func before_each() -> void:
	Gore.use(Gore.Amount.BRUTAL)


func after_each() -> void:
	UiFont.listener = Callable()
	GameTheme.reset()


## From here on, every line with a letter in it.
func _listen() -> void:
	_heard.clear()
	var letter := RegEx.create_from_string("[A-Za-z]")
	UiFont.listener = func(text: String) -> void:
		if letter.search(text) != null:
			_heard[text] = true


## Three ways and an execution in a level drawn as `theme`, the prince far off.
func _kill_four(theme: StringName) -> void:
	if theme != &"":
		assert_true(GameTheme.use(theme))
	var data := AsciiLevel.new()
	data.parse(ROOM)
	var game := GAME.instantiate() as Game
	game.level_source = data
	add_child_autofree(game)
	await wait_physics_frames(6)
	game.hud._title_time = 999.0
	if game.world is MoonDesign:
		(game.world as MoonDesign).voice.said.clear()
	await wait_process_frames(3)
	_listen()
	var foes := Weight.foes(game.entities())
	assert_eq(foes.size(), 4)
	for blow: Foe.Blow in [Foe.Blow.SWORD, Foe.Blow.PLUNGE, Foe.Blow.THROWN, Foe.Blow.SWORD]:
		var foe: Foe = foes.pop_back()
		for _i: int in 9:
			if foe.is_alive():
				game.ways.land(foe, blow, foe.global_position.x - 5.0)
		assert_false(foe.is_alive())
		await wait_physics_frames(AFTER)
	assert_eq(game.ways.row().size(), 0, "the last was an execution")
	UiFont.listener = Callable()


func test_nothing_is_written_at_a_kill() -> void:
	for theme: StringName in [&"", &"city_night", &"china", &"lake", &"moon"]:
		await _kill_four(theme)
		assert_eq(_heard.keys(), [], "in %s" % (theme if theme != &"" else &"the city"))
		GameTheme.reset()


func test_the_comic_still_does_and_is_heard() -> void:
	await _kill_four(&"comic")
	assert_has(_heard, "COMBO")
	assert_has(_heard, ComicDesign.FURY_LINE)


func test_nor_in_a_duel() -> void:
	var scene := (load(DUEL) as PackedScene).instantiate()
	scene.set("choice_path", UserData.at("user://test_kill_is_silent.cfg"))
	add_child_autofree(scene)
	var fight := scene.get("fight") as DuelMatch
	var hud := scene.get_node(^"HudLayer/Hud") as MatchHud
	await wait_until(func() -> bool: return fight.phase == DuelMatch.Phase.FIGHTING, 10.0)
	hud.announce_round(0)
	_listen()
	await wait_process_frames(3)
	var before := _heard.keys()
	assert_gt(before.size(), 0, "the rope is heard")
	for victim: int in [1, 0]:
		fight.seats[victim].kill(1 - victim)
		await wait_physics_frames(ceili(DuelMatch.RESPAWN_DELAY * 60.0) + 30)
		assert_true(fight.is_fighter_alive(victim), "down, and back")
	for text: String in _heard:
		assert_true(before.has(text) or ROPE.has(text), "said at a kill: %s" % text)
