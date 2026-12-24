class_name GeneratedGame
extends Node2D
## Plays a freshly generated level.
##
## Wraps res://scenes/game.tscn rather than duplicating it: the generated level
## is handed over through `Game.level_source`, which has to be set *before*
## `add_child` because `Game._ready` is what reads it. Everything else — the
## player, camera, HUD, touch controls, parallax — is the same scene the
## hand-authored Adventure mode runs, so this mode cannot drift away from it.
##
## Every entry picks a new seed, and the seed is on screen for as long as the
## level is: a generator is only useful if a good roll can be reported and
## played again. `godot --headless --script tools/generate_level.gd --
## --seed <n> --length 170 --difficulty <d> --full` reproduces exactly what was
## played; `-- --seed <n>` on this scene plays it again, and `seed_override` pins
## one from the editor.
##
## ## The descent
##
## Escaping a ruin leads down into the next one rather than replaying it. The
## mode used to stop at the first door — jump rebuilt the same seed at the same
## 0.55 — so it had no second level, no curve and nothing to carry on toward.
## Now ruin 1 opens gentler than that (`difficulty`, 0.4) and each door down
## adds DIFFICULTY_STEP until MAX_DIFFICULTY. The generator already ramps
## *within* a ruin from 55% to 100% of what it is asked for, so the two curves
## stack: every ruin opens a little easier than the last one ended, which is
## the breather a run needs, and still opens harder than the last one opened.
##
## Ruin n's seed follows from ruin 1's (`next_seed()`), so a pinned seed pins
## the whole descent and the readout's seed is still the one to report.
##
## A ruin is built of the campaign's beats as well as the generator's first nine
## (LevelGenerator.build(), `full`): its foes, more of them the deeper it is, and
## one family of its mechanisms -- crumbling stone or gates -- a ruin. The
## deepest descent is kept (EndlessRecord) and stands beside the depth.
##
## ## Not only ruins
##
## Endless is played in one of three places (EndlessPlace), chosen before it starts. In
## China and the Comic the levels are WorldGenerator's instead of LevelGenerator's and
## the world is worn while they are played, as a chapter wears one (CampaignGame): put on
## before the first game is made and taken off behind the wipe that leaves. Seeds, the
## curve, gifts and the record are one and the same for all three.
##
## Between two ruins the prince is offered three gifts and takes one, or none (Gifts,
## GiftPage). The offer follows from the first seed too.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"
const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
## Added per ruin descended.
const DIFFICULTY_STEP := 0.1
## The top of the generator's dial, where every segment is in play and gaps
## open to their full width. Asking for more would ask for nothing new.
const MAX_DIFFICULTY := 0.95

## Target width in tiles. Long enough to be a level, short enough that the
## whole run is a couple of minutes.
@export var length: int = 170
## The first ruin's difficulty; each ruin below it adds DIFFICULTY_STEP.
@export_range(0.0, 1.0, 0.05) var difficulty: float = 0.4
## Non-zero replays one particular descent instead of rolling a fresh one.
@export var seed_override: int = 0
## Where it is played (EndlessPlace); left empty, where the page or `--place` says.
@export var place: StringName = &""

## The ruin being played, and how many doors down it is.
var seed_value: int = 0
var depth: int = 1

## Test seam: what leaving a ruin that would not generate does instead of
## changing to the title screen.
var leave := Callable()
## Test seam, set before _ready: where the deepest descent is kept.
var record_path := ""

var record: EndlessRecord
## What this descent has given him.
var gifts := Gifts.new()
## The page between two ruins, while it is up.
var page: GiftPage

var _first_seed: int = 0
## The player's own theme, for when the place's comes off.
var _home: StringName = GameTheme.current
var _stranded := false
var _game: Game
var _readout: Readout


## How hard ruin `at_depth` is, starting from `start`.
static func difficulty_at(at_depth: int, start: float) -> float:
	return minf(start + float(at_depth - 1) * DIFFICULTY_STEP, MAX_DIFFICULTY)


## The seed of ruin `at_depth` in the descent that starts at `first`.
static func next_seed(first: int, at_depth: int) -> int:
	if at_depth <= 1:
		return first
	return hash([first, at_depth]) & 0x7FFFFFFF


func current_difficulty() -> float:
	return difficulty_at(depth, difficulty)


## The level being played, or null between two.
func game() -> Game:
	return _game


func _ready() -> void:
	_first_seed = seed_override if seed_override != 0 else _asked_seed()
	if _first_seed == 0:
		_first_seed = _fresh_seed()
	if place == &"":
		place = StringName(_asked("--place", String(EndlessPlace.chosen)))
	place = EndlessPlace.named(place)["id"]
	if WorldGenerator.has(place):
		difficulty = WorldGenerator.START
		_wear(place)
	depth = maxi(1, int(_asked("--depth", "1")))
	seed_value = next_seed(_first_seed, depth)
	record = EndlessRecord.open(record_path, place)
	_readout = Readout.new()
	_readout.place = place
	_mount_readout()
	_build()


## Behind the cover of the complete screen's wipe: the next ruin down.
func _descend() -> void:
	depth += 1
	seed_value = next_seed(_first_seed, depth)
	if _game != null:
		remove_child(_game)
		_game.queue_free()
		_game = null
	var offered := gifts.offer(_first_seed, depth)
	if offered.is_empty():
		_build()
	else:
		_offer(offered)


## Still behind the cover: the page is what it lifts from.
func _offer(offered: Array[StringName]) -> void:
	var controls := _add_controls("TAKE IT", "NONE")
	var layer := CanvasLayer.new()
	layer.name = "GiftLayer"
	layer.layer = PauseMenu.LAYER
	page = GiftPage.make(offered, gifts.held(), controls)
	page.chosen.connect(_on_gift_chosen)
	layer.add_child(page)
	add_child(layer)


func _on_gift_chosen(gift: StringName) -> void:
	if Flow.busy():
		return
	gifts.take(gift)
	Flow.wipe(self, func() -> void:
		page.get_parent().queue_free()
		page = null
		var controls := TouchControls.of(self)
		remove_child(controls)
		controls.queue_free()
		_build())


func _build() -> void:
	gifts.enter_ruin()
	_readout.gifts = gifts
	var result := _generate()
	_readout.seed_value = seed_value
	_readout.difficulty = current_difficulty()
	_readout.depth = depth
	_readout.best = record.best
	_readout.queue_redraw()

	if not bool(result["ok"]):
		# The generator already pushed the detail; say enough on screen that a
		# tester can report the seed that broke it.
		_readout.failure = "GENERATION FAILED"
		push_error("GeneratedGame: %s" % String(result["reason"]))
		_strand()
		return

	var level := result["level"] as AsciiLevel
	var packed := load(GAME_SCENE) as PackedScene
	if packed == null:
		_readout.failure = "MISSING GAME SCENE"
		push_error("GeneratedGame: could not load %s" % GAME_SCENE)
		return

	_game = packed.instantiate() as Game
	# Before add_child, or Game._ready falls back to its level_path export.
	_game.level_source = level
	_game.gifts = gifts
	_game.advance = _descend
	# The pause menu starts this ruin over, never a new one: a roll is
	# reported by its seed, and the seed on screen must stay the one played.
	_game.restart_label = String(EndlessPlace.named(place)["restart"])
	if GameTheme.current != _home:
		# Behind the wipe the world comes off, and only then is the next scene made: it
		# would read its first colours in this one's.
		_game.leave = func() -> void: Flow.wipe(self, _go_back)
	elif leave.is_valid():
		_game.leave = leave
	_game.level_completed.connect(_on_escaped)
	add_child(_game)
	_game.player.died.connect(_readout.queue_redraw) # they may be gone

	_readout.level_name = level.name
	_readout.beats = (result.get("beats", []) as Array).size()
	_readout.columns = level.cols
	_readout.queue_redraw()

	print("GeneratedGame: seed %d, %d columns, %d beats, %d attempt(s), %s" % [
		seed_value, level.cols, _readout.beats, int(result["attempts"]),
		String((result["report"] as Dictionary).get("reason", "")),
	])


## The level at this depth, or why there is none.
func _generate() -> Dictionary:
	if not WorldGenerator.has(place):
		return LevelGenerator.build(seed_value, length, current_difficulty(), true)
	return WorldGenerator.build(WorldGenerator.page_for(place, _first_seed, depth), seed_value,
		current_difficulty(), depth)


## Draws what is built from here on as `theme` does.
func _wear(theme: StringName) -> void:
	if GameTheme.current != theme and not GameTheme.use(theme):
		push_error("GeneratedGame: no design '%s'" % theme)


func _exit_tree() -> void:
	_wear(_home)


## The door reached: the descent is this deep now, whatever is pressed next.
func _on_escaped(_elapsed: float, _relics: int, _relics_total: int) -> void:
	if record.escaped(depth, _first_seed):
		_readout.best = record.best
		_readout.queue_redraw()


## A ruin that would not generate leaves a screen with no game on it, so no
## pause menu and no thumb buttons: once the only dead end in the game.
## It gets the title screen's way back -- any of jump, sword or pause, or a
## tap -- said on screen, and buttons lettered with it.
func _strand() -> void:
	_stranded = true
	_readout.failure_hint = "SWORD OR PAUSE TO GO BACK"
	_add_controls("BACK", "BACK")


## Thumb buttons for a screen of this mode's own; a ruin has the game's.
func _add_controls(jump: String, sword: String) -> TouchControls:
	var controls := TOUCH_CONTROLS.instantiate() as TouchControls
	controls.name = "TouchControls"
	add_child(controls)
	controls.set_labels(jump, sword)
	return controls


func _physics_process(delta: float) -> void:
	if page == null or Flow.busy():
		return
	if Input.is_action_just_pressed("pause"):
		page.back()
	else:
		page.step(delta)


func _process(_delta: float) -> void:
	if not _stranded:
		return
	if Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("pause") \
			or Input.is_action_just_pressed("jump"):
		_go_back()


## Android's Back leaves a ruin that would not generate, as its buttons do. A
## ruin that did is the game's to answer (Game._notification()).
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _stranded:
		_go_back()
	elif page != null:
		page.back()


func _go_back() -> void:
	_stranded = false
	_wear(_home)
	if leave.is_valid():
		leave.call()
	elif is_inside_tree():
		get_tree().change_scene_to_file.call_deferred(MENU_SCENE)


func _mount_readout() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SeedLayer"
	# Above the HUD's own layer so the seed is never covered by the title card.
	layer.layer = 5
	layer.add_child(_readout)
	add_child(layer)


## The seed asked for on the command line, or 0.
static func _asked_seed() -> int:
	return maxi(0, int(_asked("--seed", "0")))


## What stands after `word` on the command line.
static func _asked(word: String, otherwise: String) -> String:
	var args := OS.get_cmdline_user_args()
	var at := args.find(word)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else otherwise


## Deliberately its own RandomNumberGenerator: the generator is seeded and
## reproducible, and nothing in this mode is allowed to disturb — or depend
## on — the global random state.
static func _fresh_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi() & 0x7FFFFFFF


## The seed, top right, drawn in the game's own palette rather than with a
## stock Label so it sits in the picture instead of on top of it.
class Readout extends Control:
	## A world's page is no place for the city's typeface: there it is written as the
	## world writes, in ink with the page's own paper round it.
	const HANDS := {&"china": Lettering.Cut.THIN, &"comic": Lettering.Cut.SPEECH}

	var place := EndlessPlace.RUINS
	var seed_value: int = 0
	var difficulty: float = 0.0
	var depth: int = 1
	## Ruins escaped in the deepest descent yet; 0 for none.
	var best: int = 0
	## Whether the generator's own numbers are shown under the seed: to whoever is
	## working on the game, and never to a player.
	var bench := ModeRegistry.shows_dev_tools()
	## What he has been given, as marks over the ruin's number.
	var gifts: Gifts
	var level_name: String = ""
	var beats: int = 0
	var columns: int = 0
	var failure: String = ""
	var failure_hint: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		# A Control under a CanvasLayer draws once before its anchors resolve,
		# which would put this off the left edge at size zero. Redraw when the
		# layout settles and whenever the window changes shape.
		resized.connect(queue_redraw)
		get_viewport().size_changed.connect(queue_redraw)
		queue_redraw.call_deferred()

	func _draw() -> void:
		# Measured against the viewport rather than this node's own rect, so
		# the readout is correct on the very first frame too.
		var view := get_viewport_rect().size
		if view.x <= 0.0:
			return
		# Bottom-left of the safe area: health holds the top-left corner, the
		# pause and mute buttons the top-right, the stick and the action
		# buttons the bottom-right. UiFont.draw_text casts its own shadow.
		var content := UiLayout.content(view)
		var left := content.position.x
		var bottom := content.end.y

		if failure != "":
			_say(failure, Vector2(left, bottom - 15.0), UiFont.Cut.TEXT, Palette.paper)
			_say("SEED %d" % seed_value, Vector2(left, bottom - 5.0), UiFont.Cut.MICRO,
				Palette.light_soft)
			if failure_hint != "":
				_say(failure_hint, Vector2(left, bottom - 25.0), UiFont.Cut.MICRO, Palette.paper)
			return

		if place == &"comic":
			_box(Rect2(left - 3.0, bottom - 17.0, 0.0, 20.0))
		_say(headline(), Vector2(left, bottom - 14.0), UiFont.Cut.TEXT, Palette.paper)
		_say(small_print(), Vector2(left, bottom - 5.0), UiFont.Cut.MICRO,
			Palette.with_alpha(Palette.light_soft, 0.75))
		if gifts != null:
			for i: int in gifts.held().size():
				Gifts.draw_mark(self, gifts.held()[i], Vector2(left + i * 13.0, bottom - 27.0),
					Palette.ink if HANDS.has(place) else Palette.light_soft)

	## `words` with their top left at `at`; `tone` is the ruins'.
	func _say(words: String, at: Vector2, cut: UiFont.Cut, tone: Color) -> void:
		if not HANDS.has(place):
			UiFont.draw_text(self, words, at, cut, tone, UiFont.Align.LEFT, 0.7)
			return
		var tall := 9 if cut == UiFont.Cut.TEXT else 6
		Lettering.write(self, words, at + Vector2(0.0, tall * 0.75), HANDS[place], tall,
			Palette.ink, 0.0 if place == &"comic" else 1.6, Palette.paper)

	## The Comic's page is full of words, and what is said beside it stands in a box.
	func _box(room: Rect2) -> void:
		room.size.x = 6.0 + maxf(Lettering.width(headline(), HANDS[place], 9),
			Lettering.width(small_print(), HANDS[place], 6))
		draw_rect(room, Palette.light_soft)
		draw_rect(room, Palette.ink, false, 1.3)

	func headline() -> String:
		var one := String(EndlessPlace.named(place)["one"])
		return "%s %d" % [one, depth] if best <= 0 else "%s %d  ·  BEST %d" % [one, depth, best]

	func small_print() -> String:
		var words := "SEED %d" % seed_value
		if bench:
			words += "  ·  %d COLS  %d BEATS  DIFF %.2f" % [columns, beats, difficulty]
		return words
