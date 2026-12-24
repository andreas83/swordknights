extends GutTest
## The cabinet behind the title, and what fills it (CabinetPage, CabinetShelf,
## Deeds, Obituaries, TitleWord, TeaBreak).
##
## Held here: every secret in the game is on the shelf -- a deed that is declared
## and not listed, listed and not carded, or never recorded by anything, fails --
## and every line fits the narrowest screen; the word on the title opens when it
## is held and not when it is tapped; the code and nothing like it makes blows
## honk; the cat comes on a Friday the 13th and on no other day; every foe there
## is has an obituary and every way to die is counted under its own; and two
## fighters who do nothing for thirty seconds are brought tea, once, without the
## match being any different for it.

const DeathWatch := preload("res://tests/death_watch.gd")
const MENU := preload("res://scenes/menu.tscn")
## The content of a 4:3 tablet, 240 units wide.
const NARROW := 222.0
const FRIDAY := {"year": 2026, "month": 11, "day": 13, "weekday": Time.WEEKDAY_FRIDAY}
const THURSDAY := {"year": 2026, "month": 8, "day": 13, "weekday": Time.WEEKDAY_THURSDAY}
const ROOM := """; Room





  @                       D
############################
"""


func before_each() -> void:
	_forget()


func after_each() -> void:
	for action: String in ["move_left", "move_right", "jump", "attack"]:
		Input.action_release(action)
	_forget()


func _forget() -> void:
	if FileAccess.file_exists(UserData.at(Deeds.PATH)):
		DirAccess.remove_absolute(UserData.at(Deeds.PATH))


## --- the shelf ---------------------------------------------------------------

func test_every_secret_stands_on_the_shelf() -> void:
	var declared: Array[String] = []
	var constants := (load("res://scripts/core/deeds.gd") as Script).get_script_constant_map()
	for name: String in constants:
		if not name in ["PATH", "SECTION", "ALL"]:
			declared.append(name)
			assert_has(Deeds.ALL, constants[name], "Deeds.%s is in Deeds.ALL" % name)
	assert_eq(Deeds.ALL.size(), declared.size(), "and nothing else is")
	assert_gte(declared.size(), 10)
	var scripts := _all_scripts("res://scripts")
	for name: String in declared:
		var deed: String = constants[name]
		assert_true(CabinetShelf.CARDS.has(deed), "%s has a card" % name)
		var uses := RegEx.create_from_string("Deeds\\.%s\\b" % name)
		assert_true(scripts.any(func(path: String) -> bool:
			return not path.ends_with("cabinet_shelf.gd") and not path.ends_with("character_look.gd") \
				and uses.search(FileAccess.get_file_as_string(path)) != null),
			"%s is recorded by something" % name)


func test_nothing_is_recorded_by_a_bare_name() -> void:
	var literal := RegEx.create_from_string("Deeds\\.record\\(\\s*\"")
	for path: String in _all_scripts("res://scripts"):
		assert_null(literal.search(FileAccess.get_file_as_string(path)), path)


func _all_scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for name: String in DirAccess.get_files_at(dir):
		if name.ends_with(".gd"):
			out.append(dir.path_join(name))
	for name: String in DirAccess.get_directories_at(dir):
		out.append_array(_all_scripts(dir.path_join(name)))
	return out


func test_every_line_fits_the_narrowest_screen() -> void:
	for deed: String in CabinetShelf.CARDS:
		for line: String in ["says", "hint"]:
			var text: String = CabinetShelf.CARDS[deed][line]
			assert_lte(UiType.width(text, UiFont.Cut.MICRO), NARROW, text)
	for cause: String in Obituaries.CAUSES:
		assert_eq((Obituaries.CAUSES[cause]["says"] as Array).size(), 3, cause)
		for text: String in Obituaries.CAUSES[cause]["says"]:
			assert_lte(UiType.width(text, UiFont.Cut.MICRO), NARROW, text)


func test_a_card_is_a_hint_until_the_secret_is_found() -> void:
	var menu := await _menu()
	var page := menu.get_node(^"CabinetPage") as CabinetPage
	page.open()
	var goose := Deeds.ALL.find(Deeds.GOOSE)
	page.move(Vector2i(goose, 0))
	assert_eq(page.chosen(), Deeds.GOOSE)
	assert_eq(page.card()[1], CabinetShelf.CARDS[Deeds.GOOSE]["hint"])
	Deeds.record(Deeds.GOOSE)
	page.open()
	page.move(Vector2i(goose, 0))
	assert_eq(page.card()[1], CabinetShelf.CARDS[Deeds.GOOSE]["says"])


## --- the word ----------------------------------------------------------------

func _menu(date: Dictionary = THURSDAY) -> MenuScene:
	var menu := MENU.instantiate() as MenuScene
	menu.today = date
	add_child_autofree(menu)
	for note: String in ["AgeNote", "GoreNote"]:
		(menu.get_node(NodePath(note)) as Control).visible = false
	await wait_process_frames(2)
	return menu


func test_the_word_is_a_door_to_whoever_holds_on() -> void:
	var menu := await _menu()
	var page := menu.get_node(^"CabinetPage") as CabinetPage
	for row: Dictionary in menu.rows():
		assert_false(String(row["title"]).contains("CABINET"), "it is not listed")
	Input.action_press("move_left")
	await wait_seconds(0.3)
	Input.action_release("move_left")
	await wait_seconds(0.6)
	assert_false(page.visible, "a tap is not enough")
	assert_false(Deeds.has(Deeds.CABINET))
	Input.action_press("move_left")
	await wait_seconds(TitleWord.PUSH_TIME + 0.3)
	assert_true(page.visible, "holding on is")
	assert_true(Deeds.has(Deeds.CABINET))
	Input.action_release("move_left")
	await wait_process_frames(2)
	Input.action_press("jump")
	await wait_process_frames(3)
	Input.action_release("jump")
	assert_true(page.showing_obituaries, "JUMP turns it round")
	menu.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(page.visible, "and Back is back")


func _say(word: TitleWord, actions: Array) -> void:
	for action: String in actions:
		Input.action_press(action)
		word.listen(0.02)
		Input.action_release(action)
		await wait_process_frames(2)


func test_the_code_makes_blows_honk_and_nothing_else_does() -> void:
	var word := TitleWord.new()
	word.today = THURSDAY
	add_child_autofree(word)
	await wait_process_frames(2)
	var nearly := TitleWord.CODE.duplicate()
	nearly[4] = "move_left"
	await _say(word, nearly)
	assert_false(GameAudio.honks, "nearly is not it")
	word.listen(TitleWord.PATIENCE + 0.1)
	await _say(word, TitleWord.CODE)
	assert_true(GameAudio.honks)
	assert_true(Deeds.has(Deeds.HONK))
	assert_eq(GameAudio.voiced(&"kill"), &"honk")
	assert_eq(GameAudio.voiced(&"ui_move"), &"ui_move", "only what hurts")
	await _say(word, TitleWord.CODE)
	assert_false(GameAudio.honks, "said again, it is over")
	assert_eq(GameAudio.voiced(&"kill"), &"kill")


func test_every_blow_that_honks_is_a_voice_there_is() -> void:
	for voice: StringName in GameAudio.BLOWS:
		assert_true(Voices.specs().has(String(voice)), voice)


func test_the_cat_comes_on_an_unlucky_day() -> void:
	assert_true(TitleWord.is_unlucky(FRIDAY))
	assert_false(TitleWord.is_unlucky(THURSDAY))
	assert_false(TitleWord.is_unlucky({"day": 14, "weekday": Time.WEEKDAY_FRIDAY}))
	for date: Dictionary in [THURSDAY, FRIDAY]:
		var word := TitleWord.new()
		word.today = date
		add_child_autofree(word)
		word.place(Vector2(160.0, 24.0), 150.0)
		for _step: int in 2000:
			word.listen(0.01)
		assert_eq(word.letter_gone, date == FRIDAY, "the S")
		assert_eq(Deeds.has(Deeds.FRIDAY), date == FRIDAY)


## --- the obituaries ----------------------------------------------------------

func test_every_foe_has_an_obituary() -> void:
	for kind: String in EntityRegistry.kinds():
		var made := EntityRegistry.make(kind)
		if made is Foe:
			assert_true(Obituaries.CAUSES.has(kind), "%s has a line" % kind)
		made.free()


func test_they_are_counted_and_read_out_by_how_often() -> void:
	assert_eq(Obituaries.known(), [] as Array[String])
	Obituaries.add("water")
	assert_eq(Obituaries.epitaph("water"), "COULD NOT SWIM.")
	for _time: int in 2:
		Obituaries.add("spikes")
	assert_eq(Obituaries.epitaph("spikes"), "SPIKES. AGAIN.")
	assert_eq(Obituaries.known(), ["spikes", "water"] as Array[String], "the worst first")
	for _time: int in 8:
		Obituaries.add("spikes")
	assert_eq(Obituaries.epitaph("spikes"), Obituaries.CAUSES["spikes"]["says"][2])
	Obituaries.add("a new kind of foe")
	assert_eq(Obituaries.count(Obituaries.OTHER), 1, "and nobody is left out")


func _game(text: String) -> Game:
	var data := AsciiLevel.new()
	data.parse(text)
	assert_eq(data.problems, PackedStringArray())
	var game := (load("res://scenes/game.tscn") as PackedScene).instantiate() as Game
	game.level_source = data
	add_child_autofree(game)
	await wait_physics_frames(3)
	return game


func test_every_way_to_die_has_its_own_line() -> void:
	DeathWatch.expect_deaths(6)
	var game := await _game(ROOM.replace("  @    ", "  @  ^^"))
	game.player.put_at(Vector2(5.5 * 16.0, game.player.position.y))
	await wait_physics_frames(4)
	assert_eq(Obituaries.count("spikes"), 1)
	game = await _game(ROOM)
	game.player.put_at(Vector2(60.0, game.level.world_size().y + 80.0))
	await wait_physics_frames(4)
	assert_eq(Obituaries.count("void"), 1)
	game = await _game(ROOM)
	game.player.call("_fall_to_death", 900.0)
	assert_eq(Obituaries.count("fall"), 1)
	game = await _game(ROOM)
	(game.get("_contact") as Contact).harm(9, 0.0)
	assert_eq(Obituaries.count("scythe"), 1)
	for kind: String in ["patrol", "caracal"]:
		game = await _game(ROOM)
		var referee := game.get("_referee") as GameReferee
		var reached := _Reaching.new()
		reached.post = "%s@9,6" % kind
		add_child_autofree(reached)
		reached.at = game.player.body_rect()
		referee.resolve_foe(reached)
		assert_eq(Obituaries.count(kind), 1, kind)


## A foe whose blow is always on the prince, and takes all he has.
class _Reaching extends Foe:
	var at := Rect2()

	func is_alive() -> bool:
		return true

	func is_dangerous() -> bool:
		return true

	func bounds() -> Rect2:
		return Rect2()

	func hurt_rect() -> Rect2:
		return Rect2()

	func dangers() -> Array[FoeDanger]:
		var danger := FoeDanger.new()
		danger.rect = at
		danger.damage = 9
		danger.evadable = false
		danger.rollable = false
		return [danger]


## --- tea ---------------------------------------------------------------------

func _duel() -> Node:
	var scene := (load("res://scenes/duel_match.tscn") as PackedScene).instantiate()
	scene.set("choice_path", UserData.at("user://test_cabinet_choice.cfg"))
	add_child_autofree(scene)
	var fight := scene.get("fight") as DuelMatch
	for _frame: int in 600:
		await get_tree().physics_frame
		if fight.phase == DuelMatch.Phase.FIGHTING:
			break
	return scene


func test_two_who_do_nothing_are_brought_tea() -> void:
	var scene := await _duel()
	var fight := scene.get("fight") as DuelMatch
	var tea := scene.get("_tea") as TeaBreak
	scene.set_physics_process(false)
	var watched := TeaBreak.new()
	add_child_autofree(watched)
	var steps := 0
	while steps < TeaBreak.PATIENCE - 10:
		fight.step(0, 0)
		watched.follow(fight, 1.0 / 60.0)
		steps += 1
	assert_eq(TeaBreak.PATIENCE, 1800, "thirty seconds of frames")
	assert_false(watched.spot.is_finite(), "not a moment before")
	while steps < TeaBreak.PATIENCE + 200:
		fight.step(0, 0)
		watched.follow(fight, 1.0 / 60.0)
		steps += 1
	assert_true(watched.served)
	assert_true(Deeds.has(Deeds.TEA))
	var column := floori(watched.spot.x / ZoneStrip.TILE)
	assert_true(fight.strip.is_solid(column, floori(watched.spot.y / ZoneStrip.TILE)), "on a floor")
	var before := fight.checksum()
	watched.follow(fight, 1.0 / 60.0)
	assert_eq(fight.checksum(), before, "and the match knows nothing of it")
	for _step: int in 20:
		fight.step(PlayerInput.BIT_RIGHT, 0)
		watched.follow(fight, 1.0 / 60.0)
	assert_gte(float(watched.get("_spill")), 0.0, "until one of them moves")
	for _step: int in 90:
		fight.step(PlayerInput.BIT_RIGHT, 0)
		watched.follow(fight, 1.0 / 60.0)
	assert_false(watched.spot.is_finite(), "and that was the tea")
	assert_not_null(tea, "the scene has one of its own")
