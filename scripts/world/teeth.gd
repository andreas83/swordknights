class_name Teeth
extends Node2D
## What a killed foe leaves for the prince: teeth, which fly, land, lie there and are
## picked up by walking over them (docs/loop.md). At blood OFF they are coins.
##
## Every foe with a post pays what it is worth (Foe.worth), more or less by how it
## died (KillWays), once. A boss's summons has no post and pays nothing, or he would
## be a purse with a crown on.
##
## ## In the hand, and safe
##
## A tooth picked up is carried. A torch or the level's door makes what is carried
## safe (Purse), and any torch will do, one already taken too: that is the question
## the teeth put -- go on, or walk back? A death loses what is carried. What still
## lies on the floor stays there, as the blood does.
##
## ## Nothing here can be felt in the legs
##
## It reads the prince and the stone, and writes to the purse and to the corner of the
## screen. No foe, no mechanism and no jump knows of it, which is why a recorded clear
## run is the same run with it.

## A tooth cannot be picked up in its first moment, or a kill at arm's length would
## pay before anybody saw it fly.
const FRESH := 0.3
const GRAVITY := 520.0
const BOUNCE := 0.35
## Below this a bounce is a tremble: it lies.
const LIES := 45.0
## Seconds of its first speed a tooth travels before it lies, bounces and all.
const TRAVEL := 0.75
## Around the prince's body.
const REACH := 3.0
## On the floor at once; past it the oldest goes.
const MOST := 96
## With a gift that calls them: from how far they come, and how fast.
const DRAWN_FROM := 120.0
const DRAWN_AT := 170.0
## At the door: for each relic, and from guards who were let sit (Picket).
const A_RELIC := 3
const AN_ENVELOPE := 10

## How much of its worth a foe pays: half in a chapter already finished.
var rate := 1.0
## What the purse calls this run, or "" when it cannot be picked up again.
var run := ""
var carried := 0
## Made safe since the level was started.
var earned := 0
var had_envelope := false

var _game: Game
## Posts that paid in this attempt, and those whose teeth are safe.
var _spilled: Dictionary = {}
var _settled: Dictionary = {}
var _door_paid := false
## {at, velocity, age, lies}, oldest first.
var _lying: Array[Dictionary] = []


static func install(game: Game) -> Teeth:
	var teeth := Teeth.new()
	teeth.name = "Teeth"
	teeth._game = game
	game.add_child(teeth)
	return teeth


## Whose run it is: what has paid before pays nothing.
func open_account(of_run: String, of_rate: float) -> void:
	run = of_run
	rate = of_rate
	for post: String in Purse.paid(run):
		_settled[post] = true


func _ready() -> void:
	z_index = 1
	# Something to find reads at full light at any hour (WorldGrade).
	add_to_group(MatchDusk.LIT)


func at_rate(teeth: int) -> int:
	return ceili(teeth * rate)


## `foe` leaves `teeth`, before the chapter's rate. Answers how many it threw: none for
## one that has paid, or that has no post.
func spill(foe: Foe, teeth: int) -> int:
	if foe.post == "" or _spilled.has(foe.post) or _settled.has(foe.post):
		return 0
	_spilled[foe.post] = true
	var body := foe.hurt_rect()
	var from := body.get_center() if body.has_area() else foe.global_position - Vector2(0.0, 12.0)
	var away := signf(from.x - _game.player.global_position.x)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(foe.post)
	var thrown := at_rate(teeth * _game.rules.pays())
	for i: int in thrown:
		if _lying.size() >= MOST:
			_lying.pop_front()
		_lying.append({
			"at": from, "age": 0.0, "lies": false,
			"velocity": Vector2(_toward_floor(from, away * rng.randf_range(-15.0, 60.0)),
				-rng.randf_range(90.0, 170.0)),
		})
	queue_redraw()
	return thrown


## `along`, or the other way, or straight up: whichever comes down on something. A
## guard is often killed at an edge, and his teeth in the pit are nobody's.
func _toward_floor(from: Vector2, along: float) -> float:
	for way: float in [along, -along]:
		if _has_floor(from + Vector2(way * TRAVEL, 0.0)):
			return way
	return 0.0


func _has_floor(at: Vector2) -> bool:
	for step: int in 4:
		if _is_floor(Vector2(at.x, (floorf(at.y / Level.TILE) + step) * Level.TILE + 1.0), 1.0):
			return true
	return false


func on_the_floor() -> int:
	return _lying.size()


## --- the hand and the purse ---------------------------------------------------

## A torch was reached.
func bank() -> void:
	if carried <= 0 or not _game.rules.torch_banks():
		return
	_put_away(carried)
	carried = 0
	_tell(Hud.News.BANKED)


## The level's door: everything in the hand, and what the door itself is good for.
func leave() -> void:
	var due := carried
	carried = 0
	if not _door_paid:
		_door_paid = true
		due += at_rate(_game.relics * A_RELIC)
		had_envelope = _game.picket != null and not _game.picket.sitting().is_empty()
		if had_envelope:
			due += at_rate(AN_ENVELOPE)
	if due > 0:
		_put_away(due)
	Purse.forget(run)
	_tell(Hud.News.SILENT)


## `teeth` of what is carried, gone for something (GiftRules).
func pay(teeth: int) -> void:
	carried = maxi(0, carried - teeth)
	_tell(Hud.News.LOST)


func lose() -> void:
	if carried <= 0:
		return
	carried = 0
	_tell(Hud.News.LOST)


## The level starts over. Whoever has paid has paid.
func clear() -> void:
	_lying.clear()
	_spilled.clear()
	carried = 0
	earned = 0
	had_envelope = false
	_tell(Hud.News.SILENT)
	queue_redraw()


## What the complete screen says of them, or "".
func tally() -> String:
	if earned <= 0:
		return ""
	# Not all three: on the narrowest phone they do not fit one line.
	var rest := "WITH AN ENVELOPE" if had_envelope else "%d IN ALL" % Purse.balance()
	return "+%d %s  ·  %s" % [earned, noun(earned), rest]


static func noun(count: int) -> String:
	if Gore.is_off():
		return "COIN" if count == 1 else "COINS"
	return "TOOTH" if count == 1 else "TEETH"


func _put_away(teeth: int) -> void:
	earned += teeth
	_settled.merge(_spilled)
	Purse.add(teeth, run, PackedStringArray(_settled.keys()))


func _tell(how: Hud.News) -> void:
	_game.hud.update_teeth(carried, Purse.balance(), how)


func _pick_up() -> void:
	carried += 1
	GameAudio.cue(&"relic", {"pitch": 1.7 + 0.05 * (carried % 6), "volume_db": -10.0})
	_tell(Hud.News.GAINED)
	if carried == 1 and Purse.is_new():
		_game.hud.show_lesson("%s. SOMEBODY WILL WANT THOSE." % noun(2),
			"SAFE AT A TORCH OR A DOOR")


## --- per frame ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _lying.is_empty() or Flow.is_hitstopped() or _game.phase == Game.Phase.PAUSED:
		return
	var can_reach := _game.phase == Game.Phase.PLAYING and _game.player.is_alive()
	var reach := _game.player.body_rect().grow(REACH)
	var drawn := can_reach and _game.rules.draws_teeth()
	for i: int in range(_lying.size() - 1, -1, -1):
		var tooth := _lying[i]
		tooth["age"] += delta
		if drawn and tooth["age"] > FRESH and _come(tooth, reach.get_center(), delta):
			queue_redraw()
		elif not tooth["lies"]:
			_fly(tooth, delta)
			queue_redraw()
		if tooth["at"].y > _game.level.world_size().y + 48.0:
			_lying.remove_at(i)
		elif can_reach and tooth["age"] > FRESH and reach.has_point(tooth["at"]):
			_lying.remove_at(i)
			_pick_up()
			queue_redraw()


## Through stone and out of pits, straight to `to`. False from too far off.
func _come(tooth: Dictionary, to: Vector2, delta: float) -> bool:
	var at: Vector2 = tooth["at"]
	if at.distance_to(to) > DRAWN_FROM:
		return false
	tooth["at"] = at.move_toward(to, DRAWN_AT * delta)
	tooth["velocity"] = Vector2.ZERO
	tooth["lies"] = false # and if he is gone before it arrives, it falls
	return true


func _fly(tooth: Dictionary, delta: float) -> void:
	var velocity: Vector2 = tooth["velocity"]
	velocity.y += GRAVITY * Realm.share() * delta
	var at: Vector2 = tooth["at"]
	var next := at + velocity * delta
	if _game.level.is_solid_at(Vector2(next.x, at.y)):
		velocity.x *= -BOUNCE
		next.x = at.x
	if _is_floor(next, velocity.y):
		if velocity.y > 0.0:
			next.y = floorf(next.y / Level.TILE) * Level.TILE - 0.01
		else:
			next.y = at.y
		tooth["lies"] = velocity.y > 0.0 and velocity.y < LIES
		velocity = Vector2(velocity.x * 0.6, -velocity.y * BOUNCE)
	tooth["at"] = next
	tooth["velocity"] = velocity


## Stone, or the top of a one-way step for something coming down on it.
func _is_floor(at: Vector2, falling: float) -> bool:
	if _game.level.is_solid_at(at):
		return true
	return falling > 0.0 and fposmod(at.y, Level.TILE) < 6.0 \
		and _game.level.kind_at_world(at) == Tiles.Kind.PLATFORM


func _draw() -> void:
	for tooth: Dictionary in _lying:
		var at: Vector2 = tooth["at"]
		draw_one(self, Vector2(roundf(at.x), floorf(at.y)))


## One of them, standing on `foot`: a crown and two roots, or a coin. Outlined, since it
## lies on gold stone as often as on dark. No red at the roots: that tone is the blood's
## alone, and this is drawn in the corner of the screen too.
static func draw_one(into: CanvasItem, foot: Vector2) -> void:
	if Gore.is_off():
		into.draw_rect(Rect2(foot + Vector2(-3.0, -6.0), Vector2(6.0, 6.0)), Palette.ink)
		into.draw_rect(Rect2(foot + Vector2(-2.0, -5.0), Vector2(4.0, 4.0)), Palette.light)
		into.draw_rect(Rect2(foot + Vector2(-1.0, -4.0), Vector2(1.0, 2.0)), Palette.paper)
		return
	into.draw_rect(Rect2(foot + Vector2(-3.0, -6.0), Vector2(6.0, 6.0)), Palette.ink)
	into.draw_rect(Rect2(foot + Vector2(-2.0, -5.0), Vector2(4.0, 2.0)), Palette.paper)
	for x: float in [-2.0, 1.0]:
		into.draw_rect(Rect2(foot + Vector2(x, -3.0), Vector2(1.0, 2.0)), Palette.paper)
