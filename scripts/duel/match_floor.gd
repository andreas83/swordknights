class_name MatchFloor
extends RefCounted
## The physics a duel is fought on: the strip's stone as one hidden tilemap,
## and one body per slab of crumbling stone.
##
## None of it is simulation state. Which slabs hold is DuelMatch.stones, in the
## snapshot and the checksum; this only makes the physics space agree with it,
## through apply(), after every change -- a slab stepped on, a round begun, a
## snapshot read back. What the pieces are, and why they are built that way, is
## MatchGround's to argue; this holds the ones a match has built.

const GROUND_TILES: TileSet = preload("res://assets/tiles.tres")

## Which of STONE_LAYERS the next match with stones takes. Two matches share a
## physics space only in a test (a host and a client side by side), and eight
## layers is more than any test builds at once.
static var _next_stone_layer := 0
const STONE_LAYERS := 8
const FIRST_STONE_LAYER := 16

## The collision layer of this match's own slabs; 0 on a strip with none.
var stone_layer := 0

var _ground: TileMapLayer
var _stones: Array[StaticBody2D] = []


## Takes a layer of this match's own for its slabs, or none when it
## has none. Before the fighters are seated: they are told to collide with it.
func claim_layer(has_stones: bool) -> void:
	stone_layer = 0
	if has_stones:
		stone_layer = 1 << (FIRST_STONE_LAYER + _next_stone_layer % STONE_LAYERS)
		_next_stone_layer += 1


## The strip's solid and one-way cells, and its slabs, as children of `fight`,
## in place of whatever a previous build put there.
func build(fight: Node, strip: ZoneStrip) -> void:
	if _ground != null:
		_ground.queue_free()
	_ground = MatchGround.ground_layer(strip, GROUND_TILES)
	fight.add_child(_ground)
	_ground.update_internals()

	for body: StaticBody2D in _stones:
		body.queue_free()
	_stones = MatchGround.stone_bodies(strip, stone_layer)
	for body: StaticBody2D in _stones:
		fight.add_child(body)


## Every slab's body to what `stones` says: there while whole or burning, gone
## once fallen.
func apply(stones: PackedByteArray) -> void:
	for i: int in mini(_stones.size(), stones.size()):
		var layer := stone_layer if StripHazards.holds(stones[i]) else 0
		if _stones[i].collision_layer != layer:
			_stones[i].collision_layer = layer
