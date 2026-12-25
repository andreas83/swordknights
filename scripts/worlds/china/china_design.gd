class_name ChinaDesign
extends WorldDesign
## China, 2014: brush, ink and very little of either.
##
## There is no display. How many hearts he has lost is on him, a red mark for each, and red
## is on nothing else in the world (docs/art-direction.md). The camera stands far off, so
## that he is small under the mountains, and comes to him when there is somebody to fight.

## How near a fight has to be.
const FIGHT := 74.0
const CARD_FADE := 0.8

var scroll: ChinaSheet
var gusts: Array[Gust] = []
## Where the camera stands, and how it gets there.
var look := ChinaLook.new()

var _costume: WorldCostume
## Who waits at the end of the last part, once he is there.
var _master: Master


func blood_style() -> WorldBlood.Style:
	return WorldBlood.Style.INK


func set_the_stage() -> void:
	scroll = ChinaSheet.of(level.data)
	scroll.name = "Scroll"
	add_child(scroll)
	scroll.setup(self)


func furnish() -> void:
	var robe := _hand()
	robe.body = Palette.shadow_deep
	robe.body_shade = Palette.shadow_deep
	robe.robe = true
	_costume = WorldCostume.dress(game.player.get_node(^"PlayerArt") as PlayerArt, robe)
	game.camera.zoom = Vector2.ONE * look.zoom
	game.camera.rise = scroll.rise
	game.camera.setup(game.player, level.world_size())
	scroll.frame(game.camera)
	game.camera.reset_smoothing()
	game.hud.skin = ChinaHud.new()
	game.player.landed.connect(func(impact: float) -> void:
		scroll.land(game.player.position, clampf(impact / Tuning.HARD_LAND_SPEED, 0.0, 1.0)))


## Everybody here is a few strokes: no line round them, sleeves, a thin blade.
static func _hand() -> FigureStyle:
	var style := FigureStyle.new()
	style.ink = Palette.ink
	style.casing = 0.0
	style.limb = 2.3
	style.trunk = 4.4
	style.head = 2.9
	style.skin = Palette.ink
	style.skin_shade = Palette.ink
	style.steel = Palette.steel_ink
	style.steel_shade = Palette.steel_ink
	style.sleeves = true
	style.blade = 1.4
	style.trail = FigureStyle.Trail.BRUSHED
	return style


func foe_art(foe: Foe) -> FoeArt:
	if foe != null and not foe is Patrol:
		return null
	var style := _hand()
	style.body = Palette.water_shade
	style.body_shade = Palette.water_shade
	style.hat = FigureStyle.Hat.STRAW
	style.hat_tone = Palette.ink
	style.hat_shade = Palette.ink
	var art := WorldFoeArt.new()
	if foe is Monk:
		style.hat = FigureStyle.Hat.NONE
		style.body = Palette.light_warm
		style.body_shade = Palette.light_warm
		style.robe = true
		art = MonkArt.new()
	elif foe is Lurker:
		art = LurkerArt.new()
	elif foe is Master:
		# White on white: he is the only one here with a line round him.
		style.hat = FigureStyle.Hat.NONE
		style.body = Palette.paper
		style.body_shade = Palette.paper
		style.casing = 0.9
		style.robe = true
		art = MasterArt.new()
		(art as MasterArt).red = scroll.accent
		_master = foe as Master
	elif foe is Blot:
		style.hat = FigureStyle.Hat.NONE
		style.body = Palette.ink
		style.body_shade = Palette.ink
		art = BlotArt.new()
	art.style = style
	return art


func dress_prop(node: Node) -> void:
	if node is CrumblingStone:
		RopeBridge.over(node as CrumblingStone)
	elif node is BendingStem:
		(node as BendingStem).ribbon = scroll.accent
	elif node is SealStone:
		(node as SealStone).red = scroll.accent
	elif node is Gust:
		gusts.append(node as Gust)
	elif node is Torch or node is Relic:
		(node as CanvasItem).self_modulate.a = 0.0
		var mark := ChinaMark.new()
		mark.of = node
		node.add_child(mark)


func on_kill(foe: Foe, _way: KillWays.Way, _coins: int) -> void:
	scroll.startle(foe.global_position)


## In a level made up for Endless nobody waits: there is always another after it.
func geralds_lines() -> Array[String]:
	if WorldGrammar.number_of(level.data) > 0:
		return []
	return scroll.farewell


func _process(delta: float) -> void:
	if _costume == null:
		return
	_costume.wounds = maxi(0, game.player.max_health - game.player.health)
	var here := game.player.position
	var lean := 0.0
	for gust: Gust in gusts:
		if is_instance_valid(gust) and gust.area().grow(80.0).has_point(here):
			lean = gust.strength() * gust.way
	var with_him := is_instance_valid(_master) and _master.is_engaged()
	if with_him:
		lean = _master.wind() * _master.facing
	scroll.lean = lerpf(scroll.lean, lean, 1.0 - exp(-7.0 * delta))
	scroll.frame(game.camera)


## The frame decides who is seen and so who acts, so it moves on the simulation's clock.
func _physics_process(delta: float) -> void:
	if _costume == null or Flow.is_hitstopped() or game.phase != Game.Phase.PLAYING:
		return
	var him := game.player
	# The whole court is the master's, so the frame does not come closer.
	var with_him := is_instance_valid(_master) and _master.is_engaged()
	look.step(delta, _is_fighting() and not with_him,
		him.is_grounded() and absf(him.velocity.x) < 1.0 and not with_him, him.facing)
	game.camera.zoom = Vector2.ONE * look.zoom
	game.camera.aside = look.aside
	game.camera.rise = scroll.rise + look.over


func begin() -> void:
	look.begin()
	game.camera.rise = scroll.rise + look.over
	game.camera.cut()


func _is_fighting() -> bool:
	for node: Node in get_tree().get_nodes_in_group(Foe.GROUP):
		var foe := node as Foe
		if foe == null or foe.level != level or not foe.is_alive():
			continue
		var off := foe.global_position - game.player.position
		if absf(off.x) < FIGHT and absf(off.y) < 40.0:
			return true
	return false


## No balloon and no box: the words are on the paper.
func speak(on: CanvasItem, at: Vector2, words: String) -> void:
	var half := Lettering.width(words, Lettering.Cut.THIN, 8) * 0.5
	Lettering.write(on, words, Vector2(in_view(on, at.x, half) - half, at.y - 6.0),
		Lettering.Cut.THIN, 8, Palette.ink, 2.0, Palette.paper)
