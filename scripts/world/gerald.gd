class_name Gerald
extends Node2D
## One guard's head goes on talking after he is killed. He is calm about it, and
## mildly disappointed.
##
## He is the first guard of the first chapter and until he dies he is only that:
## nothing marks him. Then his body, which has not understood, goes home without
## him, and he would like to follow. The way is the level's own, walked
## backwards: off the high terrace, over the spikes, over the cistern, to the
## first torch. A head goes where it is kicked (LooseHeads), so that is how.
##
## ## Two endings, and no way to fail
##
## At home the body finds him by feel and puts him on back to front. Down the
## cistern he stays, and would like to be left. Either is a deed (Deeds) and
## either can be had another day: starting the chapter over puts him back on his
## beat. Anywhere else he cannot be fetched from -- the spikes, the water, the
## far side of the terrace -- he comes back from by himself, and does not say
## how. Whoever leaves him lying has lost nothing: no door, count or clock in the
## level knows about him.
##
## Afterwards the guard with his head on backwards stands at the start of the
## next four chapters and salutes. If it was the cistern and never home, then he
## lies at the bottom of the Sun Well when the prince gets there.
##
## ## Only at BRUTAL
##
## It is the one amount of blood at which heads come off (Gore). At the others he
## dies like anybody and the player is not told what they are missing.
##
## Twelve lines are all he has. He says them near the prince and to nobody else,
## in the smallest cut, over his own head rather than on the HUD: it is not the
## game talking. Stepped by Game once a playing frame, so a pause and a held
## frame hold him too.

const TITLE := "The Sun Terrace"
const POST := "patrol@38,11"

## Where the parts of the way are, in tiles of `levels/level_01.txt`; the test
## holds each to the level's own marks.
const TERRACE_ENDS := 45
const GROUND_ROW := 16
const WELL := Vector2i(13, 16) ## Its first and last column.
const HOME := Vector2(152.0, 256.0)
## The body's way there: along the terrace, down over the spikes, along, over the
## cistern, and along. Every other one is a hop.
const WAY: Array[Vector2] = [
	Vector2(499.0, 192.0), Vector2(450.0, 256.0), Vector2(278.0, 256.0),
	Vector2(202.0, 256.0), HOME,
]
const HOPS: Array[bool] = [false, true, false, true, false]

const UNNECESSARY := "THAT WAS UNNECESSARY."
const THERE_IT_GOES := "THERE GOES MY BODY."
const ASKS := "KICK ME AFTER IT. LEFT."
const NAME := "GERALD. HOW DO YOU DO."
const FELL := "I SAW THAT COMING."
const SPIKES := "SPIKES. OF COURSE."
const MIND_THE_WELL := "THE WELL. KICK HARDER."
const WRONG_WAY := "MY BODY WENT LEFT."
const BACK := "NOT A WORD OF THIS."
const IN_THE_WELL := "IT IS QUIET. LEAVE ME."
const AT_HOME := "BACKWARDS. IT WILL DO."
const CONNECTED := "IT ALL CONNECTS."
const LINES: Array[String] = [
	UNNECESSARY, THERE_IT_GOES, ASKS, NAME, FELL, SPIKES, WRONG_WAY, BACK, MIND_THE_WELL,
	IN_THE_WELL, AT_HOME, CONNECTED,
]

## Where he stands to see the prince off: pixels from the spawn, by level.
const SEES_OFF := {
	"The Long Arcade": -26.0, "The Aqueduct": -26.0, "The Mirror Tower": -26.0,
	"The Sun Well": -22.0,
}
const WELL_BELOW := "The Sun Well"
## Where his head lies there, from the spawn.
const LIES_BELOW := 40.0

## How long a line stands, and the breath before the next.
const LINE_TIME := 2.2
const BREATH := 0.35
## How near the prince has to be to be spoken to.
const EARSHOT := 170.0
## How long he stays where he cannot be fetched from.
const SULK := 2.4
## A fall worth remarking on.
const FALL := 40.0
## How far over his mouth the words stand: head and shoulders over the prince.
const STALK := 20.0
## How near the cistern he brings it up.
const WELL_NEAR := 150.0
## How high over the higher end he comes back, and how much floor there has to be
## behind him so that a foot fits there.
const ARC := 28.0
const FOOTROOM := 24.0

enum Place { FLOOR, WELL, SPIKES, ASTRAY }

var body: GeraldBody
var head: Severed

var _game: Game
var _over := false
## Where he was last kicked from, or killed: the prince could stand there.
var _last := Vector2.ZERO
var _settled := false
var _met := false
var _sulk := 0.0
var _greeted := false
var _said: Dictionary = {}
var _queue: Array[String] = []
var _line := ""
var _line_time := 0.0
## What the HUD says of an ending, once he has finished: the words, and under them.
var _closing := PackedStringArray()
## The words are drawn over everything in the world and no hour dims them.
var _words := Node2D.new()


## Puts him in `game`, on no beat but his own. Heard after the blood is, so a
## head that comes off is already in the air when he looks for it.
static func install(game: Game, entities: Node, heads: LooseHeads) -> Gerald:
	var gerald := Gerald.new()
	gerald.name = "Gerald"
	gerald._game = game
	game.add_child(gerald)
	# Behind the prince, who has the business here.
	game.move_child(gerald, game.player.get_index())
	entities.child_entered_tree.connect(gerald._watch)
	heads.kicked.connect(gerald._on_kicked)
	game.restarted.connect(gerald._begin)
	gerald._begin()
	return gerald


func _ready() -> void:
	_words.name = "Words"
	_words.z_index = Level.FOREGROUND_Z + 1
	_words.add_to_group(MatchDusk.LIT)
	_words.draw.connect(_draw_words)
	add_child(_words)


## The level is starting over, or starting.
func _begin() -> void:
	if body != null:
		body.queue_free()
	body = null
	head = null
	_over = false
	_settled = false
	_met = false
	_greeted = false
	_sulk = 0.0
	_said.clear()
	_queue.clear()
	_line = ""
	_closing.clear()
	_words.queue_redraw()
	var title := _game.level.data.name
	var spawn := _game.level.spawn_world_position()
	if SEES_OFF.has(title) and Deeds.has(Deeds.GERALD_HOME):
		_embody(spawn + Vector2(float(SEES_OFF[title]), 0.0), 1)
		body.wear_head()
		body.stand()
	elif title == WELL_BELOW and Deeds.has(Deeds.GERALD_WELL) and Gore.is_brutal():
		var art := PatrolArt.new()
		art.only = Severed.Part.HEAD
		head = _game.blood.lay_head(art, spawn + Vector2(LIES_BELOW, 0.0))
		_over = true
		_say(CONNECTED)


func _embody(at: Vector2, facing: int) -> void:
	body = GeraldBody.new()
	body.position = at
	body.facing = facing
	add_child(body)
	body.cue.connect(func(voice: StringName, options: Dictionary) -> void:
		GameAudio.cue(voice, options))


## The guard on his post, whenever one is put there.
func _watch(node: Node) -> void:
	var guard := node as Patrol
	if guard == null or guard.post != POST or _game.level.data.name != TITLE:
		return
	guard.loses = Severed.Part.HEAD
	guard.defeated.connect(_on_killed.bind(guard))


func _on_killed(guard: Patrol) -> void:
	var pieces := _game.blood.remains().pieces()
	if not Gore.is_brutal() or pieces.is_empty():
		return
	head = pieces.back()
	_last = guard.position
	_embody(guard.position, guard.facing)
	body.send_home(WAY.duplicate(), HOPS.duplicate())
	guard.visible = false
	_queue.assign([UNNECESSARY, THERE_IT_GOES, ASKS])


func _on_kicked(what: Severed) -> void:
	if what != head or _over:
		return
	_last = head.position + Vector2(0.0, Severed.RADIUS[Severed.Part.HEAD])
	_settled = false
	_sulk = 0.0
	if not _met:
		_met = true
		_queue.push_front(NAME)


func step(delta: float) -> void:
	if body != null:
		body.step(delta)
	if head != null and not is_instance_valid(head):
		head = null
	if head != null and not _over:
		_mind_the_head(delta)
	if body != null and not _over:
		_mind_the_body()
	_greet()
	_talk(delta)


## --- the head ---------------------------------------------------------------

func _mind_the_head(delta: float) -> void:
	if _sulk > 0.0:
		_sulk -= delta
		if _sulk <= 0.0:
			_come_back()
		return
	var lost := head.position.y > _game.level.world_size().y + 48.0
	if _settled or not (head.lies_still() or lost):
		return
	_settled = true
	match place_of(head):
		Place.WELL:
			_say(IN_THE_WELL)
			_end(Deeds.GERALD_WELL, "GERALD LIVES DOWN THE WELL NOW", "")
		Place.SPIKES:
			_say(SPIKES)
			_sulk = SULK
		Place.ASTRAY:
			_say(WRONG_WAY)
			_sulk = SULK
		_:
			_remark()


## Somewhere he can be kicked from. A fall is worth a word once, and so is the
## cistern: only a dive kick or a sweep sends him over it (LooseHeads.BOOT), and
## only from near its lip.
func _remark() -> void:
	var beyond := head.position.x - (WELL.y + 1) * Level.TILE
	if head.position.y - _last.y > FALL and not _said.has(FELL):
		_say(FELL)
	elif _said.has(MIND_THE_WELL) or beyond < 0.0 or beyond > WELL_NEAR:
		return
	elif head.position.y > (GROUND_ROW - 1) * Level.TILE:
		_say(MIND_THE_WELL)


## What kind of place `piece` has come to lie in.
func place_of(piece: Severed) -> Place:
	var at := piece.position
	var column := floori(at.x / Level.TILE)
	if _game.level.kind_at_world(at) == Tiles.Kind.SPIKES:
		return Place.SPIKES
	if piece.gone or column >= TERRACE_ENDS or column < 0:
		return Place.ASTRAY
	if column >= WELL.x and at.y > GROUND_ROW * Level.TILE:
		# The cistern, or the room behind its false wall.
		return Place.WELL
	return Place.FLOOR


## Up out of wherever it is, in one arc, to where the prince last had him -- a
## step further west if there was no room there to get behind him. Through the
## stone, if there is stone: he does not say how.
func _come_back() -> void:
	var to := _with_footroom(_last)
	var rise := Vector2(to.x, to.y - Severed.RADIUS[Severed.Part.HEAD])
	var from := head.position
	var top := minf(from.y, rise.y) - ARC
	var up := sqrt(2.0 * Severed.GRAVITY * (from.y - top))
	var time := up / Severed.GRAVITY + sqrt(2.0 * (rise.y - top) / Severed.GRAVITY)
	var way := signf(to.x - from.x)
	var stone := _game.blood.remains().kind_at
	var through := func(at: Vector2) -> Tiles.Kind:
		return stone.call(at) if (at.x - to.x) * way > -12.0 else Tiles.Kind.EMPTY
	_game.blood.send(head, Vector2((to.x - from.x) / time, -up), through)
	_settled = false
	_say(BACK)


## `at`, or the nearest place west of it with a foot's width of its own floor on
## the right: he has to be kicked left, and somebody has to stand there.
func _with_footroom(at: Vector2) -> Vector2:
	var out := at
	for _step: int in 3 * Level.TILE:
		var under := out + Vector2(FOOTROOM, 2.0)
		if _game.level.is_solid_at(under) and not _game.level.is_solid_at(under - Vector2(0.0, 6.0)):
			return out
		out.x -= 1.0
	return at


## --- the body ---------------------------------------------------------------

func _mind_the_body() -> void:
	if body.doing == GeraldBody.Doing.FITTING:
		_fit()
		return
	if head == null:
		return
	if body.doing != GeraldBody.Doing.WAITING and body.doing != GeraldBody.Doing.SEEKING:
		return
	var arrives := head.rect().intersects(body.bounds())
	if arrives or (_is_home(head) and body.is_beside(head.position.x)):
		body.fit()
	elif _is_home(head):
		body.seek(head.position.x)
	else:
		body.wait()


## Lying on the floor the body can walk on.
func _is_home(piece: Severed) -> bool:
	return (piece.lies_still() and not piece.gone and piece.position.x < WELL.x * Level.TILE
		and absf(piece.position.y - HOME.y) < Level.TILE)


func _fit() -> void:
	if body.has_head():
		if body.since >= GeraldBody.FIT_TIME:
			_say(AT_HOME)
			body.salute()
			_end(Deeds.GERALD_HOME, "GERALD IS HIMSELF AGAIN",
				"HE LEFT A HELMET IN THE WARDROBE")
	elif body.since >= GeraldBody.PICKED_AT:
		_game.blood.remains().take_out(head)
		body.wear_head()
		GameAudio.cue(&"bonk", {"pitch": 0.8, "volume_db": -8.0})


func _end(deed: String, words: String, under: String) -> void:
	_over = true
	_queue.clear()
	Deeds.record(deed)
	_closing = PackedStringArray([words, under])


## In a later chapter: one salute, as the prince sets off.
func _greet() -> void:
	if _greeted or _over or body == null or not body.has_head() or head != null:
		return
	if body.doing == GeraldBody.Doing.STANDING and body.since > 0.7:
		_greeted = true
		body.salute()


## --- the talking ------------------------------------------------------------

## What he is saying, or "".
func line() -> String:
	return _line


## At once, over whatever he was saying. What he still means to say waits.
func _say(words: String) -> void:
	_said[words] = true
	_line = words
	_line_time = 0.0
	GameAudio.cue(&"mutter")
	_words.queue_redraw()


func _talk(delta: float) -> void:
	if _line != "":
		_line_time += delta
		if head != null:
			var talking := _line_time < float(_line.length()) * 0.045
			head.nod(absf(sin(_line_time * 22.0)) * 0.9 if talking else 0.0)
		if _line_time >= LINE_TIME:
			_line = ""
			_line_time = 0.0
		_words.queue_redraw()
		return
	if not _closing.is_empty():
		GameAudio.cue(&"secret")
		_game.hud.show_lesson(_closing[0], _closing[1])
		_closing.clear()
	_line_time += delta
	if _queue.is_empty() or _line_time < BREATH or head == null:
		return
	if head.lies_still() and _in_earshot():
		_say(_queue.pop_front())


func _in_earshot() -> bool:
	return _game.player.is_alive() and _game.player.position.distance_to(head.position) < EARSHOT


## His mouth, wherever it is now.
func _mouth() -> Vector2:
	if head != null and is_instance_valid(head) and not (body != null and body.has_head()):
		return head.position - Vector2(0.0, 6.0)
	return body.position - Vector2(0.0, 18.0) if body != null else Vector2.ZERO


## Paper on ink with a hard edge, kept inside the frame, and on a stalk: high
## enough to clear the prince, who is usually standing over him.
func _draw_words() -> void:
	if _line == "":
		return
	var wide := UiFont.width(_line, UiFont.Cut.MICRO)
	var size := Vector2(wide + 6.0, UiFont.cap(UiFont.Cut.MICRO) + 6.0)
	var mouth := _mouth()
	var seen := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	var left := clampf(mouth.x - size.x * 0.5, seen.position.x + 3.0,
		maxf(seen.position.x + 3.0, seen.end.x - size.x - 3.0))
	var top := minf(mouth.y - size.y - STALK, seen.end.y - size.y - 6.0)
	var box := Rect2(Vector2(left, top).round(), size.round())
	_words.draw_rect(box, Palette.ink)
	var tip := roundf(clampf(mouth.x, box.position.x + 4.0, box.end.x - 4.0))
	var stalk := maxf(0.0, mouth.y - box.end.y - 3.0)
	_words.draw_rect(Rect2(tip - 1.0, box.end.y, 2.0, stalk), Palette.ink)
	UiFont.draw_text(_words, _line, box.position + Vector2(3.0, 3.0), UiFont.Cut.MICRO,
		Palette.paper)
