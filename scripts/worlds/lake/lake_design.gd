class_name LakeDesign
extends WorldDesign
## The Lake, 2026: forest, mountain and lake at dawn, as a film would show them.
##
## Nothing here is drawn. The place and the people in it were built as solid things, lit by
## one low sun and filmed (docs/world-lake.md); the level lays the pictures where the tiles
## are and picks, sixty times a second, the picture of him that stands as the game stands
## him. What moves by itself is water, mist, breath and light.
##
## The one rule: the ice (LakeIce). There is no display; how he is, is on him and at the
## edges of the picture.

## How far the camera looks over his head: up into the trees while he is high in the wood,
## and less on the shore, where what is under him is the lake.
const RISE_HIGH := 26.0
const RISE_LOW := 18.0
const HIGH := 150.0
const LOW := 250.0
## The camera is on a shoulder: this far from still, in units.
const SWAY := 0.7
const CARD_FADE := 0.8
## It goes with him from his first step instead of catching up with him.
const FOLLOW := 5.0
const LEAD := 2.2
## His step on wet moss, under everything else that is heard.
const TREAD := {"pitch": 0.78, "volume_db": -7.0}

## Where a film cuts in, in columns of levels/world_lake.txt: on the shore before the first
## ice, or else on the rock before the long one, for him who had somebody at his heels; and
## where he has come off the last of it with two waiting.
const BEFORE_THE_ICE: Array[Vector2i] = [Vector2i(105, 107), Vector2i(119, 122)]
const AFTER_THE_ICE := Vector2i(151, 159)
## Nobody has been near him for this long, in seconds: a fight is seen to its end.
const QUIET := 0.4
## How far off those who wait may be, and still be the ones in the film.
const WAITING := 230.0
## From how far off somebody has the camera stand square to the level again.
const COMING := 130.0

var place: LakePlace
var breath: LakeBreath
## Where the camera stands, and how it gets there.
var look := LakeLook.new()

var _prince: LakePrince
var _seconds := 0.0
var _above_water := true
var _quiet := 0.0
var _shown: Array[LakeReel.Film] = []


func blood_style() -> WorldBlood.Style:
	return WorldBlood.Style.FILM


func set_the_stage() -> void:
	place = LakePlace.new()
	place.name = "Place"
	add_child(place)
	place.setup(self)


func furnish() -> void:
	_prince = LakePrince.dress(game.player.get_node(^"PlayerArt") as PlayerArt)
	breath = LakeBreath.new()
	breath.name = "Breath"
	breath.design = self
	breath.z_index = 5
	add_child(breath)
	var ice: Array[Vector2i] = []
	for node: Node in game.entities().get_children():
		if node is CrumblingStone:
			ice.append_array((node as CrumblingStone).cells)
	look.setup(ice)
	game.camera.zoom = Vector2.ONE * look.zoom
	game.camera.rise = _rise()
	game.camera.drag_left_margin = 0.0
	game.camera.drag_right_margin = 0.0
	game.camera.position_smoothing_speed = FOLLOW
	game.camera.look_ahead_smoothing = LEAD
	var heard := game.player.get_node_or_null(^"PlayerAudio") as PlayerAudio
	if heard != null:
		heard.footfall = LakeGait.footfall
		heard.tread = TREAD
	game.camera.setup(game.player, level.world_size())
	game.hud.skin = LakeHud.new()
	game.level_completed.connect(func(_t: float, _r: int, _n: int) -> void:
		_show(LakeReel.Film.GLASS))
	if gerald != null:
		# In front of the water: it would write his words a second time, upside down.
		gerald.z_index = LakePlace.WATER_Z + 1


func foe_art(foe: Foe) -> FoeArt:
	if foe != null and not foe is Patrol:
		return null
	return LakeGuard.new()


func dress_prop(node: Node) -> void:
	if node is CrumblingStone:
		LakeIce.over(node as CrumblingStone, place)
	elif node is Torch or node is Relic:
		LakeMark.over(node)


func hang_the_mirror() -> WorldMirror:
	return LakeMirror.new()


func on_kill(foe: Foe, _way: KillWays.Way, _coins: int) -> void:
	place.startle(foe.global_position)
	look.killed(_whom_he_fights(foe) != INF)


func begin() -> void:
	var opening := _show(LakeReel.Film.OPENING)
	if opening != null:
		opening.done.connect(look.arrive)


## Each is shown once, however often he comes by.
func _show(film: LakeReel.Film) -> LakeReel:
	if _shown.has(film):
		return null
	_shown.append(film)
	return LakeReel.over(game, film)


## The film that belongs where he stands now, or -1. None while he is in the air or anybody
## is near him: what he cannot see must not be able to hurt him.
func film_due() -> int:
	if (game.phase != Game.Phase.PLAYING or _quiet < QUIET or Flow.busy()
			or not game.player.is_grounded()):
		return -1
	var column := floori(game.player.position.x / Tuning.TILE)
	for shore: Vector2i in BEFORE_THE_ICE:
		if _within(column, shore) and not _shown.has(LakeReel.Film.ICE):
			return LakeReel.Film.ICE
	if (_within(column, AFTER_THE_ICE) and not _shown.has(LakeReel.Film.SHOULDER)
			and _whom_he_fights(null, WAITING) != INF):
		return LakeReel.Film.SHOULDER
	return -1


func _within(column: int, span: Vector2i) -> bool:
	return column >= span.x and column <= span.y


func geralds_lines() -> Array[String]:
	return ["THE ICE IS THIN THIS YEAR.", "I HAVE FARTHER TO GO.", "FOLLOW ME."]


func _process(delta: float) -> void:
	if _prince == null:
		return
	_seconds += delta
	var him := game.player
	_prince.wounds = clampi(him.max_health - him.health, 0, 4)
	place.show_hurt(1.0 - float(him.health) / float(maxi(1, him.max_health)))
	game.camera.offset = Vector2(sin(_seconds * 0.53) + sin(_seconds * 1.31) * 0.4,
		sin(_seconds * 0.71 + 1.0) * 0.7 + sin(_seconds * 1.7) * 0.25) * SWAY
	var above := him.position.y < LakePlace.WATERLINE + 4.0
	if _above_water and not above:
		place.splash(him.position.x, 1.0)
		GameAudio.cue(&"land_hard", {"pitch": 0.6, "volume_db": -4.0})
	_above_water = above


## The frame decides who is seen and so who acts, so it moves on the simulation's clock.
func _physics_process(delta: float) -> void:
	if _prince == null or Flow.is_hitstopped():
		return
	var fight := _whom_he_fights()
	_quiet = _quiet + delta if fight == INF else 0.0
	look.step(delta, game.player.position.x, fight, get_viewport_rect().size.x)
	look.swing(delta, game.player.position.x, _whom_he_fights(null, COMING))
	place.turn = look.turn
	place.low = look.low
	place.front = clampf(1.0 - look.low / LakeLook.FIGHT_LOW - look.out, 0.0, 1.0)
	var camera := game.camera
	camera.zoom = Vector2.ONE * look.zoom
	camera.aside = look.aside
	camera.looks = place.front
	if game.player.is_grounded():
		camera.rise = lerpf(camera.rise, look.rise(_rise()), 1.0 - exp(-2.0 * delta))
	var due := film_due()
	if due >= 0:
		_show(due as LakeReel.Film)


## How far off, and to which side, the nearest foe in a fight with him stands; INF for none.
func _whom_he_fights(but: Foe = null, reach: float = LakeLook.FIGHT) -> float:
	var nearest := INF
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		var foe := node as Foe
		if foe == null or foe == but or foe.level != level or not foe.is_alive():
			continue
		var off := foe.global_position - game.player.position
		if absf(off.x) < minf(reach, absf(nearest)) and absf(off.y) < LakeLook.FIGHT_HIGH:
			nearest = off.x
	return nearest


func _rise() -> float:
	return lerpf(RISE_HIGH, RISE_LOW, smoothstep(HIGH, LOW, game.player.position.y))


func speak(on: CanvasItem, at: Vector2, words: String) -> void:
	Lettering.write(on, words.to_lower(), at - Vector2(
		Lettering.width(words.to_lower(), Lettering.Cut.THIN, 8) * 0.5, 8.0),
		Lettering.Cut.THIN, 8, Palette.paper, 2.0, Palette.with_alpha(Palette.ink, 0.5))
