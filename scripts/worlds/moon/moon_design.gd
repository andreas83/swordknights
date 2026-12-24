class_name MoonDesign
extends WorldDesign
## The Moon, 3000: white, black, and somebody watching who has read about humans.
##
## It floats (Realm): a jump is eight tiles long and three high, and no fall kills. What
## comes out of people is round and hangs where it slowed down.

const ZOOM := 1.05
const RISE := 26.0

var ground: MoonGround
var voice := MoonVoice.new()

var _costume: WorldCostume
var _still := 0.0


func blood_style() -> WorldBlood.Style:
	return WorldBlood.Style.BALLS


func set_the_stage() -> void:
	ground = MoonGround.new()
	ground.name = "Ground"
	add_child(ground)
	ground.setup(self)


func furnish() -> void:
	var prince := game.player
	_costume = WorldCostume.dress(prince.get_node(^"PlayerArt") as PlayerArt, _suit(true))
	_costume.crack = Palette.ink
	game.camera.zoom = Vector2.ONE * ZOOM
	game.camera.rise = RISE
	game.camera.setup(prince, level.world_size())
	game.hud.skin = voice
	voice.say(MoonVoice.START, 1)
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
	return art


func dress_prop(node: Node) -> void:
	if node is Torch or node is Relic:
		(node as CanvasItem).self_modulate.a = 0.0
		var mark := MoonMark.new()
		mark.of = node
		node.add_child(mark)
		if node is Relic:
			(node as Relic).collected.connect(func() -> void: voice.say(MoonVoice.STONE, 1))


func wait_at_the_mirror() -> WorldGerald:
	return MoonGerald.new()


func on_kill(_foe: Foe, _way: KillWays.Way, _teeth: int) -> void:
	voice.killed()


func geralds_lines() -> Array[String]:
	return ["I CAN SEE MY HOUSE.", "WELL. MOST OF ME LIVES THERE.", "HIT ME HOME, OR LEAVE ME."]


func _process(delta: float) -> void:
	if _costume == null:
		return
	voice.step(delta)
	_costume.wounds = maxi(0, game.player.max_health - game.player.health)
	var moving := game.player.velocity.length() > 2.0 or game.phase != Game.Phase.PLAYING
	_still = 0.0 if moving else _still + delta
	if _still > MoonVoice.IDLE_AFTER:
		_still = 0.0
		voice.idle()


func speak(on: CanvasItem, at: Vector2, words: String) -> void:
	Lettering.write(on, words, at - Vector2(Lettering.width(words, Lettering.Cut.THIN, 8) * 0.5,
		8.0), Lettering.Cut.THIN, 8, Palette.paper, 2.6, Palette.ink)
