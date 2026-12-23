class_name Remains
extends Node2D
## Everything that has come off anybody, and where it lies. One in a duel's
## world and one under the Adventure's blood; both only at BRUTAL (Gore).
##
## Whoever owns it says what a tile is and what frame it is. It decides how a
## part leaves a body -- a head goes up, a leg goes away -- keeps the pieces
## (Severed) for the life of the level, and gives one back when a correction
## takes back the death. Presentation: nothing reads it that decides anything.

## Pieces kept. Past it the oldest goes.
const MAX_PIECES := 24
## Where on a standing body each part is, above the feet.
const HEIGHT := {
	Severed.Part.HEAD: 19.0, Severed.Part.ARM: 14.0, Severed.Part.LEG: 6.0,
	Severed.Part.HALF: 15.0,
}
## How each leaves: slowest and fastest along the blow and up, px/s.
const ALONG := {
	Severed.Part.HEAD: Vector2(45.0, 105.0), Severed.Part.ARM: Vector2(70.0, 130.0),
	Severed.Part.LEG: Vector2(80.0, 130.0), Severed.Part.HALF: Vector2(40.0, 75.0),
}
const UP := {
	Severed.Part.HEAD: Vector2(180.0, 240.0), Severed.Part.ARM: Vector2(140.0, 200.0),
	Severed.Part.LEG: Vector2(100.0, 150.0), Severed.Part.HALF: Vector2(110.0, 150.0),
}
const SPIN := Vector2(7.0, 15.0)

## (Vector2) -> Tiles.Kind
var kind_at := Callable()

var _pieces: Array[Severed] = []
var _now := 0


func _ready() -> void:
	# Lit as the figures are: a head must not change its light as it leaves.
	add_to_group(MatchDusk.LIT)


## Throws `part` off a body whose feet are at `at`, toward `side`. `art` draws
## it. `seed_from` makes it the same throw on both peers' screens; `force` is how
## much harder than usual, along and up.
func throw(art: Node2D, part: Severed.Part, at: Vector2, side: float, seed_from: int,
		death: Vector2i, born: int, force: Vector2 = Vector2.ONE) -> Severed:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector4(float(seed_from), float(part), snappedf(at.x, 0.25), side))
	var way := side if side != 0.0 else (-1.0 if rng.randf() < 0.5 else 1.0)
	var along: Vector2 = ALONG[part]
	var up: Vector2 = UP[part]
	var piece := Severed.new()
	piece.part = part
	piece.death = death
	piece.born = born
	piece.wear(art)
	piece.fly(kind_at, at - Vector2(0.0, HEIGHT[part]),
		Vector2(way * rng.randf_range(along.x, along.y), -rng.randf_range(up.x, up.y)) * force,
		way * rng.randf_range(SPIN.x, SPIN.y))
	add_child(piece)
	_pieces.append(piece)
	if _pieces.size() > MAX_PIECES:
		_drop(0)
	piece.show_at(_now)
	return piece


func tick(now: int) -> void:
	if now == _now:
		return
	_now = now
	for piece: Severed in _pieces:
		piece.show_at(now)


## Takes back what came off in `death`. How many pieces that was.
func wipe(death: Vector2i) -> int:
	var removed := 0
	for i: int in range(_pieces.size() - 1, -1, -1):
		if _pieces[i].death == death:
			_drop(i)
			removed += 1
	return removed


## `piece` is somebody's again.
func take_out(piece: Severed) -> void:
	var i := _pieces.find(piece)
	if i >= 0:
		_drop(i)


func clear() -> void:
	while not _pieces.is_empty():
		_drop(0)


func pieces() -> Array[Severed]:
	return _pieces


func _drop(i: int) -> void:
	_pieces[i].queue_free()
	_pieces.remove_at(i)
