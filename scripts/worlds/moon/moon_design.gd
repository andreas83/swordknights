class_name MoonDesign
extends WorldDesign
## The Moon, 3000: white, black, and a voice instead of a display.
##
## It floats (Realm): a jump is eight tiles long and three high, and no fall kills. What
## comes out of people is round and hangs where it slowed down.

const ZOOM := 1.05
## How far he has to go up or down before that is where he is going.
const TURNS_AFTER := 40.0
var ground: MoonGround
var voice := MoonVoice.new()
var look := MoonLook.new()
## The same tripod turned up or down, in a place that is climbed.
var tall := MoonLook.upright()

var _costume: WorldCostume
## The floor he was on last, or how far he has been carried or has fallen from it.
var _floor_y := 0.0
var _turned_y := 0.0


func blood_style() -> WorldBlood.Style:
	return WorldBlood.Style.BALLS


func set_the_stage() -> void:
	ground = MoonGround.of(level.data)
	ground.name = "Ground"
	add_child(ground)
	ground.setup(self)


func furnish() -> void:
	var prince := game.player
	_costume = WorldCostume.dress(prince.get_node(^"PlayerArt") as PlayerArt, _suit(true))
	_costume.crack = Palette.ink
	game.camera.zoom = Vector2.ONE * ZOOM
	game.camera.rise = ground.rise
	look.setup(prince.position.x, prince.facing, _half_across(), level.world_size().x)
	_stand_upright()
	game.camera.drag_left_margin = 0.0
	game.camera.drag_right_margin = 0.0
	game.camera.station = look.at
	game.camera.setup(prince, level.world_size())
	game.hud.skin = voice
	if not ground.greeting.is_empty():
		voice.say(ground.greeting, 1)
	prince.hurt.connect(func(left: int) -> void: voice.hurt(left))
	prince.died.connect(voice.died)
	if mirror != null:
		mirror.tone = Palette.paper
		mirror.glass = Palette.ink


## White inside a black line, or the other way round: the prince and everybody else. Each
## reads on the ground by one of the two and in the sky by the other.
static func _suit(his: bool) -> FigureStyle:
	var style := FigureStyle.new()
	style.casing = 1.0
	style.limb = 3.6
	style.trunk = 5.4
	style.head = 3.6
	style.sleeves = true
	style.pack = true
	style.hat = FigureStyle.Hat.BUBBLE
	style.blade = 1.9
	style.trail = FigureStyle.Trail.LINED
	var lit := Palette.paper if his else Palette.ink
	style.ink = Palette.ink if his else Palette.paper
	style.body = lit
	style.body_shade = lit
	style.skin = lit
	style.skin_shade = lit
	style.steel = Palette.paper
	style.steel_shade = Palette.paper
	return style


func foe_art(foe: Foe) -> FoeArt:
	if foe != null and not foe is Patrol:
		return null
	var art := WorldFoeArt.new()
	art.style = _suit(false)
	if foe is Keeper:
		_equip(art, foe as Keeper)
	return art


## The Keeper has been here longest: a crest on his helmet, bands round his chest, and when his
## blade is out going round, nothing in his hands.
static func _equip(art: WorldFoeArt, keeper: Keeper) -> void:
	var blade := art.style.blade
	art.extra = func(on: WorldFoeArt) -> void:
		on.style.blade = blade if keeper.has_his_blade() else 0.0
		var top := on._head + Vector2(0.0, -(on.style.head - 3.0))
		for i: int in 3:
			var from := top + Vector2.from_angle(-PI * 0.5 + (i - 1) * 0.55) * (on.style.head + 1.0)
			on.draw_line(from, from + (from - top).normalized() * 4.0, Palette.paper, 1.5)
		for i: int in 2:
			var at := on._chest.lerp(on._belt, 0.15 + i * 0.6)
			on.draw_line(at - Vector2(2.6, 0.0), at + Vector2(2.6, 0.0), Palette.paper, 1.1)


func dress_prop(node: Node) -> void:
	if node is Torch or node is Relic:
		(node as CanvasItem).self_modulate.a = 0.0
		var mark := MoonMark.new()
		mark.of = node
		node.add_child(mark)
		if node is Relic:
			# Game was connected when the relic was made, so it has counted it by now.
			(node as Relic).collected.connect(func() -> void:
				voice.found(game.relics, game.relics_total))


## Behind the last mirror of the world nothing is his, so there he waits; from every one
## before it he goes on ahead, as in the other worlds.
func wait_at_the_mirror() -> WorldGerald:
	return MoonGerald.new() if MoonGround.is_the_end(level.data) else WorldGerald.new()


func geralds_lines() -> Array[String]:
	return MoonGerald.LAST_WORDS.duplicate() if MoonGround.is_the_end(level.data) else ground.farewell


func on_kill(foe: Foe, _way: KillWays.Way, _coins: int) -> void:
	ground.startle(foe.global_position)


func _process(delta: float) -> void:
	if _costume == null:
		return
	voice.step(delta)
	_costume.wounds = maxi(0, game.player.max_health - game.player.health)


## The frame decides who is seen and so who acts, so it moves on the simulation's clock.
func _physics_process(delta: float) -> void:
	if _costume == null or Flow.is_hitstopped() or game.phase != Game.Phase.PLAYING:
		return
	var cut := look.step(delta, game.player.position.x, game.player.facing, _half_across())
	game.camera.station = look.at
	if ground.tall:
		cut = _climb(delta) or cut
	if cut:
		game.camera.cut()


func _stand_upright() -> void:
	if not ground.tall:
		return
	_floor_y = game.player.position.y
	_turned_y = _floor_y
	tall.setup(_floor_y, ground.heading, _half_down(), level.world_size().y)
	game.camera.storey = tall.at


## Up or down is where he is on his way to, and a jump is neither.
func _climb(delta: float) -> bool:
	var y := game.player.position.y
	if game.player.is_grounded() or game.player.is_hanging():
		_floor_y = y
	elif ground.is_lifted() or y > _floor_y:
		_floor_y = y
	if absf(_floor_y - _turned_y) > TURNS_AFTER:
		ground.heading = 1 if _floor_y > _turned_y else -1
		_turned_y = _floor_y
	elif (_floor_y - _turned_y) * ground.heading > 0.0:
		_turned_y = _floor_y
	var cut := tall.step(delta, _floor_y, ground.heading, _half_down())
	game.camera.storey = tall.at
	return cut


func _half_down() -> float:
	return get_viewport_rect().size.y * 0.5 / ZOOM


func _half_across() -> float:
	return get_viewport_rect().size.x * 0.5 / ZOOM


func speak(on: CanvasItem, at: Vector2, words: String) -> void:
	var half := Lettering.width(words, Lettering.Cut.THIN, 8) * 0.5
	Lettering.write(on, words, Vector2(in_view(on, at.x, half) - half, at.y - 8.0),
		Lettering.Cut.THIN, 8, Palette.paper, 2.6, Palette.ink)
