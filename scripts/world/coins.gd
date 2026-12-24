class_name Coins
extends Node2D
## What a killed foe leaves for the prince: coins, which fly, land, lie there and are
## picked up by walking over them (docs/loop.md). The same ones under every blood setting:
## money is not blood.
##
## Every foe with a post pays what it is worth (Foe.worth), more or less by how it
## died (KillWays), once. A boss's summons has no post and pays nothing, or he would
## be a purse with a crown on.
##
## ## In the hand, and safe
##
## A coin picked up is carried. A torch or the level's door makes what is carried
## safe (Purse), and any torch will do, one already taken too: that is the question
## the coins put -- go on, or walk back? A death loses what is carried. What still
## lies on the floor stays there, as the blood does.
##
## ## Nothing here can be felt in the legs
##
## It reads the prince and the stone, and writes to the purse and to the corner of the
## screen. No foe, no mechanism and no jump knows of it, which is why a recorded clear
## run is the same run with it.

## A coin cannot be picked up in its first moment, or a kill at arm's length would
## pay before anybody saw it fly.
const FRESH := 0.3
const GRAVITY := 520.0
const BOUNCE := 0.35
## Below this a bounce is a tremble: it lies.
const LIES := 45.0
## Seconds of its first speed a coin travels before it lies, bounces and all.
const TRAVEL := 0.75
## A coin turns over as it flies, and one that lies turns over once in TURN_EVERY: that is
## what is seen across a room. The turn is drawn in TURNS steps.
const TURNS := 8
const SPIN := 22.0
const TURN_EVERY := 2.8
const RADIUS := 2.7
const RIM := 0.9
const ROUND := 14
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

## 0, 1, 2 and so on: no coin shares a corner with another.
static var _order := PackedInt32Array()

var _game: Game
## Posts that paid in this attempt, and those whose coins are safe.
var _spilled: Dictionary = {}
var _settled: Dictionary = {}
var _door_paid := false
## {at, velocity, age, lies}, oldest first.
var _lying: Array[Dictionary] = []
## What the turning looked like when it was last drawn.
var _shown := -1
var _clock := 0.0
## Every step of the turn as triangles, in this scene's ramp: {points, colours}.
var _turns: Array[Dictionary] = []


static func install(game: Game) -> Coins:
	var coins := Coins.new()
	coins.name = "Coins"
	coins._game = game
	game.add_child(coins)
	return coins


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
	for turn: int in TURNS:
		_turns.append(_minted(turn))


func at_rate(coins: int) -> int:
	return ceili(coins * rate)


## `foe` leaves `coins`, before the chapter's rate. Answers how many it threw: none for
## one that has paid, or that has no post.
func spill(foe: Foe, coins: int) -> int:
	if foe.post == "" or _spilled.has(foe.post) or _settled.has(foe.post):
		return 0
	_spilled[foe.post] = true
	var body := foe.hurt_rect()
	var from := body.get_center() if body.has_area() else foe.global_position - Vector2(0.0, 12.0)
	var away := signf(from.x - _game.player.global_position.x)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(foe.post)
	var thrown := at_rate(coins * _game.rules.pays())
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
## guard is often killed at an edge, and his coins in the pit are nobody's.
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


## `coins` of what is carried, gone for something (GiftRules).
func pay(coins: int) -> void:
	carried = maxi(0, carried - coins)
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
	return "COIN" if count == 1 else "COINS"


func _put_away(coins: int) -> void:
	earned += coins
	_settled.merge(_spilled)
	Purse.add(coins, run, PackedStringArray(_settled.keys()))


func _tell(how: Hud.News) -> void:
	_game.hud.update_coins(carried, Purse.balance(), how)


func _pick_up() -> void:
	carried += 1
	GameAudio.cue(&"relic", {"pitch": 1.7 + 0.05 * (carried % 6), "volume_db": -10.0})
	_tell(Hud.News.GAINED)
	if carried == 1 and Purse.is_new():
		_game.hud.show_lesson("COINS. THE ARMOURY TAKES THEM.",
			"SAFE AT A TORCH OR A DOOR")


## --- per frame ------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _lying.is_empty() or Flow.is_hitstopped() or _game.phase == Game.Phase.PAUSED:
		return
	var can_reach := _game.phase == Game.Phase.PLAYING and _game.player.is_alive()
	var reach := _game.player.body_rect().grow(REACH)
	var drawn := can_reach and _game.rules.draws_coins()
	_clock += delta
	if int(_clock * SPIN) != _shown:
		_shown = int(_clock * SPIN)
		queue_redraw()
	for i: int in range(_lying.size() - 1, -1, -1):
		var coin := _lying[i]
		coin["age"] += delta
		if drawn and coin["age"] > FRESH and _come(coin, reach.get_center(), delta):
			queue_redraw()
		elif not coin["lies"]:
			_fly(coin, delta)
			queue_redraw()
		if coin["at"].y > _game.level.world_size().y + 48.0:
			_lying.remove_at(i)
		elif can_reach and coin["age"] > FRESH and reach.has_point(coin["at"]):
			_lying.remove_at(i)
			_pick_up()
			queue_redraw()


## Through stone and out of pits, straight to `to`. False from too far off.
func _come(coin: Dictionary, to: Vector2, delta: float) -> bool:
	var at: Vector2 = coin["at"]
	if at.distance_to(to) > DRAWN_FROM:
		return false
	coin["at"] = at.move_toward(to, DRAWN_AT * delta)
	coin["velocity"] = Vector2.ZERO
	coin["lies"] = false # and if he is gone before it arrives, it falls
	return true


func _fly(coin: Dictionary, delta: float) -> void:
	var velocity: Vector2 = coin["velocity"]
	velocity.y += GRAVITY * Realm.share() * delta
	var at: Vector2 = coin["at"]
	var next := at + velocity * delta
	if _game.level.is_solid_at(Vector2(next.x, at.y)):
		velocity.x *= -BOUNCE
		next.x = at.x
	if _is_floor(next, velocity.y):
		if velocity.y > 0.0:
			next.y = floorf(next.y / Level.TILE) * Level.TILE - 0.01
		else:
			next.y = at.y
		coin["lies"] = velocity.y > 0.0 and velocity.y < LIES
		velocity = Vector2(velocity.x * 0.6, -velocity.y * BOUNCE)
	coin["at"] = next
	coin["velocity"] = velocity


## Stone, or the top of a one-way step for something coming down on it.
func _is_floor(at: Vector2, falling: float) -> bool:
	if _game.level.is_solid_at(at):
		return true
	return falling > 0.0 and fposmod(at.y, Level.TILE) < 6.0 \
		and _game.level.kind_at_world(at) == Tiles.Kind.PLATFORM


## All of them as one shape for the renderer: ninety-six coins a circle at a time would be
## some hundreds of draw calls in every frame (Daub says what that cost a phone once).
func _draw() -> void:
	var points := PackedVector2Array()
	var colours := PackedColorArray()
	for coin: Dictionary in _lying:
		var look := _turns[_turn_of(coin)]
		var at: Vector2 = coin["at"]
		points.append_array(Transform2D(0.0, Vector2(roundf(at.x), floorf(at.y)))
			* (look["points"] as PackedVector2Array))
		colours.append_array(look["colours"] as PackedColorArray)
	_paint(self, points, colours)


func _turn_of(coin: Dictionary) -> int:
	if not coin["lies"]:
		return int(float(coin["age"]) * SPIN) % TURNS
	# One after another along the floor, as if something had run over them.
	var at := fposmod(_clock - (coin["at"] as Vector2).x * 0.012, TURN_EVERY)
	return clampi(int(at * SPIN * 0.6), 0, TURNS) % TURNS


## One of them, standing on `foot`, its face to us.
static func draw_one(into: CanvasItem, foot: Vector2, scale: float = 1.0) -> void:
	var look := _minted(0)
	_paint(into, Transform2D(0.0, Vector2.ONE * scale, 0.0, foot)
		* (look["points"] as PackedVector2Array), look["colours"] as PackedColorArray)


static func _paint(into: CanvasItem, points: PackedVector2Array,
		colours: PackedColorArray) -> void:
	if points.is_empty():
		return
	if _order.size() < points.size():
		_order = PackedInt32Array(range(points.size()))
	RenderingServer.canvas_item_add_triangle_array(into.get_canvas_item(),
		_order.slice(0, points.size()), points, colours)


## A coin at step `turn` of turning over, standing on the origin. The rim is ink, since it
## lies on gold stone as often as on dark; the square hole is what says money where a ramp
## has no gold to say it with, on China's paper and in the Moon's black and white.
static func _minted(turn: int) -> Dictionary:
	var wide := absf(cos(PI * float(turn) / TURNS))
	var middle := Vector2(0.0, -RADIUS - RIM)
	var out := PackedVector2Array()
	var tones := PackedColorArray()
	_disc(out, tones, middle, Vector2(maxf(RADIUS * wide, 0.8) + RIM, RADIUS + RIM), Palette.ink)
	_disc(out, tones, middle, Vector2(maxf(RADIUS * wide, 0.8), RADIUS), Palette.light_warm)
	if wide < 0.3:
		return {"points": out, "colours": tones}
	_disc(out, tones, middle + Vector2(-0.35 * wide, -0.35),
		Vector2(RADIUS * wide, RADIUS) * 0.84, Palette.light)
	_block(out, tones, middle + Vector2(-1.45 * wide, -1.2), Vector2(0.7 * wide, 1.3),
		Palette.paper)
	_block(out, tones, middle, Vector2(0.85 * wide, 0.85), Palette.ink)
	return {"points": out, "colours": tones}


static func _disc(into: PackedVector2Array, tones: PackedColorArray, at: Vector2,
		radii: Vector2, tone: Color) -> void:
	for i: int in ROUND:
		_corner(into, tones, at, tone)
		_corner(into, tones, at + Vector2.from_angle(TAU * i / ROUND) * radii, tone)
		_corner(into, tones, at + Vector2.from_angle(TAU * (i + 1) / ROUND) * radii, tone)


static func _block(into: PackedVector2Array, tones: PackedColorArray, at: Vector2,
		half: Vector2, tone: Color) -> void:
	for sign_of: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1),
			Vector2(1, 1), Vector2(-1, 1)] as Array[Vector2]:
		_corner(into, tones, at + half * sign_of, tone)


static func _corner(into: PackedVector2Array, tones: PackedColorArray, at: Vector2,
		tone: Color) -> void:
	into.append(at)
	tones.append(tone)
