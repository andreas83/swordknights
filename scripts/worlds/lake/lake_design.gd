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

const ZOOM := 1.5
## How far the camera looks over his head: up into the trees while he is high in the wood,
## and less on the shore, where what is under him is the lake.
const RISE_HIGH := 26.0
const RISE_LOW := 18.0
const HIGH := 150.0
const LOW := 250.0
## The camera is on a shoulder: this far from still, in units.
const SWAY := 0.7
const CARD_FADE := 0.8

var place: LakePlace
var breath: LakeBreath

var _prince: LakePrince
var _seconds := 0.0
var _above_water := true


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
	game.camera.zoom = Vector2.ONE * ZOOM
	game.camera.rise = _rise()
	game.camera.setup(game.player, level.world_size())
	game.hud.skin = LakeHud.new()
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
	if him.is_grounded():
		game.camera.rise = lerpf(game.camera.rise, _rise(), 1.0 - exp(-1.5 * delta))
	var above := him.position.y < LakePlace.WATERLINE + 4.0
	if _above_water and not above:
		place.splash(him.position.x, 1.0)
		GameAudio.cue(&"land_hard", {"pitch": 0.6, "volume_db": -4.0})
	_above_water = above


func _rise() -> float:
	return lerpf(RISE_HIGH, RISE_LOW, smoothstep(HIGH, LOW, game.player.position.y))


func speak(on: CanvasItem, at: Vector2, words: String) -> void:
	Lettering.write(on, words.to_lower(), at - Vector2(
		Lettering.width(words.to_lower(), Lettering.Cut.THIN, 8) * 0.5, 8.0),
		Lettering.Cut.THIN, 8, Palette.paper, 2.0, Palette.with_alpha(Palette.ink, 0.5))
