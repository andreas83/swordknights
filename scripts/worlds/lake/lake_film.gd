class_name LakeFilm
extends RefCounted
## The Lake's figures as they were filmed: a sheet of pictures of one body, and which of
## them is meant by a pose.
##
## The game poses a figure as a rig of points, from a state and a clock (PlayerArt,
## PatrolArt), and nothing here changes that: the pictures were taken of a body standing
## exactly as that rig stands (tools/lake/pose_dump.gd), and the picture shown is the one
## whose rig is nearest to the one the game has just built. So there is no second list of
## which state plays which clip, a pose blended out of two is answered with something
## between them, and a state added next year is shown as the nearest thing to it that was
## ever filmed instead of as a hole.
##
## All of it is in forward space -- the figure looks to the right -- and in the game's units.

const TABLE := "res://themes/lake/figures.json"
const RIG_SIZE := 14
## What a hand, a foot, the hip, the shoulder and the head count for in being alike: the
## outline is made by the ends of a figure.
const WEIGHTS: Array[float] = [
	1.3, 1.3, 0.8, 0.8, 1.2, 1.2, 1.2, 1.2, 1.6, 1.6, 1.4, 1.4, 1.0, 1.0,
]
## Being turned a quarter round is as unlike as this many units.
const YAW_WEIGHT := 9.0
## The picture on show is kept until another is nearer by this much, or a figure at rest
## would flicker between two that are equally near.
const KEEP := 0.4
## Half as wide as a fist, in units.
const GLOVE := 0.75

static var _table: Dictionary = {}

var sheet: Texture2D
var ppu := 1.0
var clips := PackedStringArray()
var cuts: Array[Rect2] = []
var corners := PackedVector2Array()
var hands := PackedVector2Array()
var heads := PackedVector2Array()
var waists := PackedVector2Array()

var _rigs := PackedFloat32Array()
var _yaws := PackedVector2Array()


## `who` is "red" or "blue".
static func of(who: String) -> LakeFilm:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE)) as Dictionary
	var film := LakeFilm.new()
	film.sheet = load("res://themes/lake/%s.webp" % who) as Texture2D
	film.ppu = float(_table["ppu"])
	for row: Dictionary in _table[who]:
		var cut: Array = row["cut"]
		film.clips.append(String(row["clip"]))
		film.cuts.append(Rect2(cut[0], cut[1], cut[2], cut[3]))
		film.corners.append(_point(row["at"]))
		film.hands.append(_point(row["hand"]))
		film.heads.append(_point(row["head"]))
		film.waists.append(_point(row["waist"]))
		film._yaws.append(Vector2.from_angle(float(row["yaw"])) * YAW_WEIGHT)
		var rig: Array = row["rig"]
		for i: int in RIG_SIZE:
			film._rigs.append(float(rig[i]) * WEIGHTS[i])
	return film


static func _point(from: Array) -> Vector2:
	return Vector2(float(from[0]), float(from[1]))


func count() -> int:
	return cuts.size()


## The picture whose rig is nearest to `points` -- front hand, back hand, front foot, back
## foot, hip, shoulder, head -- turned by `yaw`. `now` is the one on show, or -1.
func nearest(points: PackedVector2Array, yaw: float, now: int) -> int:
	var wanted := PackedFloat32Array()
	for i: int in points.size():
		wanted.append(points[i].x * WEIGHTS[i * 2])
		wanted.append(points[i].y * WEIGHTS[i * 2 + 1])
	var way := Vector2.from_angle(yaw) * YAW_WEIGHT
	var best := maxi(now, 0)
	var least := maxf(0.0, sqrt(_apart(best, wanted, way, INF)) - KEEP) if now >= 0 else INF
	least = least * least
	var front := wanted[0]
	var foot := wanted[4]
	for i: int in cuts.size():
		# Most are dismissed by where the sword hand and the front foot are, without a call.
		var base := i * RIG_SIZE
		var hand := _rigs[base] - front
		var step := _rigs[base + 4] - foot
		if hand * hand + step * step >= least:
			continue
		var off := _apart(i, wanted, way, least)
		if off < least:
			least = off
			best = i
	return best


## How unlike picture `index` is, squared; anything past `limit` is only known to be past it.
func _apart(index: int, wanted: PackedFloat32Array, way: Vector2, limit: float) -> float:
	var sum := _yaws[index].distance_squared_to(way)
	var base := index * RIG_SIZE
	for i: int in RIG_SIZE:
		if sum >= limit:
			return sum
		var off := _rigs[base + i] - wanted[i]
		sum += off * off
	return sum


## Where picture `index` goes, in forward space.
func rect(index: int) -> Rect2:
	return Rect2(corners[index], cuts[index].size / ppu)


func draw(on: CanvasItem, index: int, tone := Color.WHITE) -> void:
	on.draw_texture_rect_region(sheet, rect(index), cuts[index], tone)


## The glove of the sword hand once more, over what it holds.
func draw_glove(on: CanvasItem, index: int, tone := Color.WHITE) -> void:
	var glove := Rect2(hands[index] - Vector2.ONE * GLOVE, Vector2.ONE * GLOVE * 2.0) \
		.intersection(rect(index))
	if glove.has_area():
		on.draw_texture_rect_region(sheet, glove, Rect2(
			cuts[index].position + (glove.position - corners[index]) * ppu,
			glove.size * ppu), tone)


## Only what of the picture lies on the side of the line through `at` that `towards` points
## to: a body without its head, and the head without its body.
func draw_cut(on: CanvasItem, index: int, at: Vector2, towards: Vector2,
		tone := Color.WHITE) -> void:
	var whole := rect(index)
	var along := towards.normalized().orthogonal() * 200.0
	var deep := towards.normalized() * 200.0
	var side := PackedVector2Array([at - along, at + along, at + along + deep, at - along + deep])
	var box := PackedVector2Array([whole.position, Vector2(whole.end.x, whole.position.y),
		whole.end, Vector2(whole.position.x, whole.end.y)])
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(box, side):
		if piece.size() < 3:
			continue
		var uvs := PackedVector2Array()
		for corner: Vector2 in piece:
			uvs.append((cuts[index].position + (corner - whole.position) * ppu)
				/ sheet.get_size())
		on.draw_colored_polygon(piece, tone, uvs, sheet)
