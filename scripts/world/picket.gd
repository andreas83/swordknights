class_name Picket
extends Node2D
## A sit-down strike of the palace guards, with signs (Strike).
##
## Sentinels and Bastions (Foe.joins_strike()): each sits at his post and
## lets the prince pass. The cats and the owls were not asked, and a
## Glassbearer works on, because doors open to his light. A foe on strike
## is not stepped and sets nothing against anybody (GameReferee), so a chapter
## on strike is the chapter with less in it, and whatever was proved of it holds.
##
## The first blow to reach one of them, from a sword, a foot or a kicked head,
## ends it for all of them at once, and it lands like any other. The signs fall and
## stay there, which is all that says so: the blow may have been a kill, and no words
## go up at one.

const SIGNS: Array[String] = [
	"ON STRIKE", "NO MORE DEAD", "ENOUGH", "LET HIM PASS",
]
## How near he comes before it is explained to him.
const EARSHOT := 110.0
const POLE := 17.0
## The signs are tiny, so that none of them hides a man.
const SMALL := 0.6
## Beside the man, on the side he is not looking to.
const ASIDE := 9.0
const DROP_TIME := 0.35

var over := false

var _game: Game
var _told := false
## foe post -> {at, text}: a sign belongs to the post and outlives its owner.
var _signs: Dictionary = {}
var _fallen := 0.0
var _time := 0.0


static func install(game: Game, entities: Node) -> Picket:
	var picket := Picket.new()
	picket.name = "Picket"
	picket._game = game
	picket.add_to_group(MatchDusk.LIT)
	game.add_child(picket)
	game.move_child(picket, game.player.get_index())
	entities.child_entered_tree.connect(picket._ask)
	return picket


## A guard was posted, at the start or after a respawn.
func _ask(node: Node) -> void:
	var foe := node as Foe
	if over or foe == null or foe.post == "" or not foe.joins_strike():
		return
	foe.on_strike = true
	# Not here: the engine switches a node's physics on again when it is ready.
	foe.ready.connect(func() -> void: foe.set_physics_process(not foe.on_strike))
	foe.roused.connect(end, CONNECT_ONE_SHOT)
	if not _signs.has(foe.post):
		var facing := float(foe.get("facing"))
		_signs[foe.post] = {
			"at": foe.position - Vector2(ASIDE * facing, 0.0),
			"text": SIGNS[_signs.size() % SIGNS.size()],
		}


func sitting() -> Array[Foe]:
	var out: Array[Foe] = []
	for node: Node in _game.entities().get_children():
		var foe := node as Foe
		if foe != null and foe.on_strike and not foe.is_queued_for_deletion():
			out.append(foe)
	return out


## Back to work, all of them.
func end() -> void:
	if over:
		return
	over = true
	Strike.broken()
	for foe: Foe in sitting():
		foe.on_strike = false
		foe.set_physics_process(true)


func step(delta: float) -> void:
	_time += delta
	if over:
		_fallen = minf(1.0, _fallen + delta / DROP_TIME)
	elif not _told:
		for foe: Foe in sitting():
			if foe.position.distance_to(_game.player.position) < EARSHOT:
				_told = true
				Deeds.record(Deeds.STRIKE)
				_game.hud.show_lesson("THE GUARDS ARE ON STRIKE", "YOU SPARED THE OTHERS")
				break
	queue_redraw()


func _draw() -> void:
	for post: String in _signs:
		_draw_sign(_signs[post]["at"], _signs[post]["text"])


func _draw_sign(at: Vector2, text: String) -> void:
	var sway := sin(_time * 1.7 + at.x) * 0.04 * (1.0 - _fallen)
	var width := UiFont.width(text, UiFont.Cut.MICRO) + 6.0
	var cap := UiFont.cap(UiFont.Cut.MICRO)
	var board := Rect2(-width * 0.5, -cap - 5.0, width, cap + 5.0)
	if _fallen < 1.0:
		draw_set_transform(at, sway)
		draw_rect(Rect2(-0.6, -POLE, 1.2, POLE), Palette.shadow_warm)
	# Dropped, the board lands on its edge and leans there.
	draw_set_transform(at + Vector2(sway * -POLE, -POLE * (1.0 - _fallen * _fallen)),
		sway + _fallen * 0.07, Vector2(SMALL, SMALL))
	draw_rect(board.grow(1.0), Palette.ink)
	draw_rect(board, Palette.light_soft)
	UiFont.draw_text(self, text, Vector2(0.0, board.position.y + 2.5), UiFont.Cut.MICRO,
		Palette.ink, UiFont.Align.CENTER)
	draw_set_transform(Vector2.ZERO)
