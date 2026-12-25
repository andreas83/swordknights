class_name ComicDesign
extends WorldDesign
## The Comic, 2006: a page you fight your way across.
##
## The page and its panels are ComicPage's, the words that stand where somebody
## fell are ComicWord's. This is the rest: who is drawn how, what they say, the
## star that counts, and the frame that stops when a blow lands.

## A floor is three tiles thick and the page under it is white.
const RISE := 26.0
## How far he may go before the page goes with him, as in the city (GameCamera).
const GIVE := 0.18
## Kills closer together than this are one combo.
const COMBO_TIME := 7.0
const STAR_TIME := 1.7
## How long the page holds its breath over a kill, in frames.
const FREEZE := 6
const BALLOON_TIME := 1.6
## How long a shout stands where it stuck.
const SHOUT_STAYS := 7.0
## What the last thing sounded like that somebody heard.
const WORDS := {
	KillWays.Way.CUT: "SPLUTCH", KillWays.Way.AIR: "SHWIPP", KillWays.Way.PLUNGE: "KRONCH",
	KillWays.Way.STOMP: "SKWUSH", KillWays.Way.SHOT: "PTANNG", KillWays.Way.THROW: "THWUNK",
	KillWays.Way.RIPOSTE: "CLANG", KillWays.Way.KICK: "WHUMPF", KillWays.Way.HEAD: "BONNK",
	KillWays.Way.FALL: "AAARGH", KillWays.Way.EXECUTION: "SPLADOOSH", KillWays.Way.HEEL: "PUNT",
}
const ON_SIGHT: Array[String] = [
	"HE IS DRAWN BETTER THAN ME", "WRONG PAGE, FRIEND", "I ONLY HAVE ONE LINE", "EN GARDE!",
	"IS THAT RED? HERE?", "MIND THE GUTTER",
]
## What the narrator says of FURY (KillWays), once a level and when the word of the kill
## that made it has been read. No other world says it.
const FURY_LINE := "FURY. NO TWO DIED ALIKE."
const FURY_NOTE := "THE NEXT BLOW FINISHES ANYBODY"
const FURY_AFTER := 1.1
const ON_LOSS: Array[String] = ["NOT AGAIN, GERALD", "HE HAD A SEQUEL PLANNED", "THAT WAS IN INK"]

var page: ComicPage
## Where the camera stands: there or here, and nothing between.
var look := ComicLook.new()
var words: Array[ComicWord] = []
var combo := 0
var star_left := 0.0

var _since_kill := INF
## {foe, words, left}
var _balloons: Array[Dictionary] = []
var _spoke: Dictionary = {}
## Below zero while there is nothing to explain.
var _explain_in := -1.0
var _explained := false


func set_the_stage() -> void:
	page = ComicPage.for_level(level.data)
	page.name = "Page"
	add_child(page)
	page.setup(self)
	painter("Balloons", Level.FOREGROUND_Z, _draw_balloons)


func furnish() -> void:
	WorldCostume.dress(game.player.get_node(^"PlayerArt") as PlayerArt, _prince())
	game.camera.zoom = Vector2.ONE * look.zoom
	game.camera.rise = RISE
	game.camera.setup(game.player, level.world_size())
	var display := ComicHud.new()
	display.design = self
	game.hud.skin = display
	game.ways.fury_changed.connect(_on_fury)
	if mirror != null:
		mirror.line = 2.2
		_turn_the_mirror()


## Where the last row is read to the left, he comes from the other side: Gerald waits
## there, and rolls the other way.
func _turn_the_mirror() -> void:
	var door := mirror.get_parent() as Node2D
	if gerald is ComicGerald and page.order.way_at(level.cell_of(door.global_position
			- Vector2(0.0, 4.0))).x < 0:
		(gerald as ComicGerald).wait_on_the_right()


func wait_at_the_mirror() -> WorldGerald:
	return ComicGerald.new()


## --- people -------------------------------------------------------------------

static func book() -> FigureStyle:
	var style := FigureStyle.new()
	style.ink = Palette.ink
	style.casing = 1.05
	style.limb = 3.3
	style.trunk = 5.2
	style.head = 3.7
	style.skin = Palette.light_soft.lerp(Palette.mid, 0.36).lerp(Palette.paper, 0.38)
	style.skin_shade = style.skin.darkened(0.3)
	style.steel = Palette.steel
	style.steel_shade = Palette.steel_dark
	style.blade = 2.7
	return style


func _prince() -> FigureStyle:
	var style := book()
	style.body = Palette.cloth
	style.body_shade = Palette.cloth_dark
	return style


func foe_art(foe: Foe) -> FoeArt:
	var style := book()
	style.body = Palette.water_shade
	style.body_shade = Palette.water_ink
	style.hat = FigureStyle.Hat.CONE
	style.hat_tone = Palette.steel_dark
	style.hat_shade = Palette.steel_ink
	if foe != null and not foe is Patrol:
		return null
	var art := WorldFoeArt.new()
	if foe is Inker:
		style.body = Palette.ink
		style.body_shade = Palette.shadow_pit
		style.skin = Palette.paper
		style.skin_shade = Palette.steel_dark
		style.hat = FigureStyle.Hat.RABBIT
		style.hat_tone = Palette.paper
		style.casing = 1.3
		art = InkerArt.new()
	elif foe is Crier:
		style.body = Palette.light_warm
		style.body_shade = Palette.light_warm.darkened(0.35)
		style.hat = FigureStyle.Hat.NONE
		art = CrierArt.new()
	elif foe is Double:
		art = DoubleArt.new()
	elif foe is Sketch:
		art = SketchArt.new()
	page.dress(foe, style)
	art.style = style
	return art


func dress_prop(node: Node) -> void:
	if node is Relic or node is Torch:
		ink_round(node as CanvasItem)
	page.meet_prop(node)
	var shout := node as ShoutedWord
	if shout != null:
		shout.stuck.connect(_on_stuck)


## A shout has met a wall: it is a word on the page, for a while.
func _on_stuck(text: String, at: Vector2) -> void:
	var word := ComicWord.write(self, text, at + Vector2(0.0, Crier.MOUTH))
	if word != null:
		word.fade_after(SHOUT_STAYS)


## One line round something the city draws.
static func ink_round(item: CanvasItem) -> void:
	var material := ShaderMaterial.new()
	material.shader = FoeRim.SHADER
	material.set_shader_parameter(&"rim", Palette.ink)
	item.material = material
	RenderingServer.canvas_item_set_canvas_group_mode(item.get_canvas_item(),
		RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT, FoeRim.MARGIN, true, FoeRim.MARGIN)


## On a page made up for Endless nobody waits: there is always another after it.
func geralds_lines() -> Array[String]:
	if WorldGrammar.number_of(level.data) > 0:
		return []
	return ["I HAVE AN OUTLINE NOW.", "IT IS SLIMMING.", "THEY FORGOT TO DRAW THE REST.",
		"AFTER YOU. NO, AFTER ME."]


## --- a kill -------------------------------------------------------------------

func on_kill(foe: Foe, way: KillWays.Way, _coins: int) -> void:
	combo = combo + 1 if _since_kill <= COMBO_TIME else 1
	_since_kill = 0.0
	star_left = STAR_TIME if combo > 1 else 0.0
	page.shout(foe.bounds().get_center())
	# The last blow has a panel of its own, and the page holds its breath in it.
	if look.killed(foe.global_position.x - game.player.position.x, _at_him(foe)):
		_turn_to_the_panel()
	game.hold(FREEZE)
	if foe is PenHand:
		# Two words are standing there already, and they are the last.
		return
	var word := ComicWord.write(self, String(WORDS[way]), foe.global_position)
	if word != null:
		words.append(word)
	_mourn(foe)


func on_restart() -> void:
	super()
	for node: Node in get_children():
		if node is ComicWord:
			(node as ComicWord).erase()
	words.clear()
	page.start_over()
	combo = 0
	star_left = 0.0
	_since_kill = INF
	_balloons.clear()
	_spoke.clear()


func _physics_process(delta: float) -> void:
	if Flow.is_hitstopped() or game.phase == Game.Phase.PAUSED:
		return
	_since_kill += delta
	if look.step(delta, _at_him()):
		_turn_to_the_panel()
	game.camera.aside = look.aside
	_explain(delta)
	star_left = maxf(0.0, star_left - delta)
	for balloon: Dictionary in _balloons:
		balloon["left"] -= delta
	_balloons = _balloons.filter(func(balloon: Dictionary) -> bool:
		return balloon["left"] > 0.0 and is_instance_valid(balloon["foe"]) \
			and (balloon["foe"] as Foe).is_alive())
	_notice()
	(get_node(^"Balloons") as Node2D).queue_redraw()


func _turn_to_the_panel() -> void:
	game.camera.zoom = Vector2.ONE * look.zoom
	game.camera.aside = look.aside
	var whole := look.zoom == ComicLook.PAGE
	game.camera.looks = 1.0 if whole else 0.0
	# Two people are framed on their middle, and not on wherever he last went.
	game.camera.drag_left_margin = GIVE if whole else 0.0
	game.camera.drag_right_margin = GIVE if whole else 0.0
	game.camera.cut()


## How far off, and to which side, the nearest of those he is level with stands; INF for none.
## The hand that draws them fills the page, and is not brought nearer.
func _at_him(but: Foe = null) -> float:
	var nearest := INF
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		var foe := node as Foe
		if (foe == null or foe == but or foe is PenHand or foe.level != level
				or not foe.is_alive()):
			continue
		var off := foe.global_position - game.player.position
		if absf(off.x) < absf(nearest) and absf(off.y) < 40.0:
			nearest = off.x
	return nearest


func _on_fury(there: bool) -> void:
	_explain_in = FURY_AFTER if there and not _explained else -1.0
	if not there and game.hud.lesson_line() == FURY_LINE:
		game.hud.show_lesson("", "")


func _explain(delta: float) -> void:
	if _explain_in < 0.0:
		return
	_explain_in -= delta
	if _explain_in < 0.0:
		_explained = true
		game.hud.show_lesson(FURY_LINE, FURY_NOTE)


## --- balloons -------------------------------------------------------------------

## Each says one thing the first time he sees him, and never while he is raising a
## sword: a balloon is over his head, and so is the sword.
func _notice() -> void:
	if not _balloons.is_empty() or not game.player.is_alive():
		return
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		var foe := node as Foe
		if foe == null or foe.level != level or _spoke.has(foe.post) or foe.is_engaged():
			continue
		var off := foe.global_position - game.player.global_position
		if absf(off.x) > 110.0 or absf(off.x) < 40.0 or absf(off.y) > 40.0:
			continue
		_spoke[foe.post] = true
		var lines := page.on_sight() if not page.on_sight().is_empty() else ON_SIGHT
		_balloons.append({"foe": foe, "left": BALLOON_TIME,
			"words": lines[(_spoke.size() - 1) % lines.size()]})
		return


## The nearest of his friends has something to say about it.
func _mourn(dead: Foe) -> void:
	var nearest: Foe = null
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		var foe := node as Foe
		if foe == null or foe == dead or foe.level != level or not foe.is_alive():
			continue
		var gap := foe.global_position.distance_to(dead.global_position)
		if gap < 170.0 and (nearest == null
				or gap < nearest.global_position.distance_to(dead.global_position)):
			nearest = foe
	if nearest != null:
		_balloons.clear()
		_spoke[nearest.post] = true
		_balloons.append({"foe": nearest, "left": BALLOON_TIME,
			"words": ON_LOSS[game.blood.kills % ON_LOSS.size()]})


func balloons() -> Array[Dictionary]:
	return _balloons


func _draw_balloons(on: Node2D) -> void:
	for balloon: Dictionary in _balloons:
		var foe := balloon["foe"] as Foe
		if foe != null and not foe.is_engaged():
			speak(on, foe.global_position - Vector2(0.0, 27.0), balloon["words"])


func speak(on: CanvasItem, at: Vector2, line: String) -> void:
	var half := Lettering.width(line, Lettering.Cut.SPEECH, 7) * 0.5 + 8.0
	var middle := at + Vector2(10.0, -14.0)
	var tail := PackedVector2Array([middle + Vector2(-9.0, 5.0), at + Vector2(1.0, 0.0),
		middle + Vector2(-1.0, 6.0)])
	var oval := PackedVector2Array()
	for i: int in 30:
		var a := TAU * float(i) / 30.0
		oval.append(middle + Vector2(cos(a) * half, sin(a) * 8.5))
	var closed := oval.duplicate()
	closed.append(oval[0])
	on.draw_polyline(closed, Palette.ink, 2.6)
	on.draw_polyline(PackedVector2Array([tail[0], tail[1], tail[2]]), Palette.ink, 2.6)
	on.draw_colored_polygon(oval, Palette.paper)
	on.draw_colored_polygon(tail, Palette.paper)
	Lettering.write(on, line, middle + Vector2(8.0 - half, 2.6), Lettering.Cut.SPEECH, 7,
		Palette.ink)
