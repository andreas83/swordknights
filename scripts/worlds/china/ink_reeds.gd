class_name InkReeds
extends Node2D
## Anything thin that grows and gives in the wind: reeds, grass, the hanging strands of a
## willow, leaves on a stem. Laid down once and never again: how far each leans is worked out
## on the graphics card (themes/china/reeds.gdshader), so a bank of three hundred costs what
## one does. Every sheet but the first draws its grass this way.

const SWAY := preload("res://themes/china/reeds.gdshader")
const STEPS := 4

var _points := PackedVector2Array()
var _colours := PackedColorArray()
var _uvs := PackedVector2Array()
var _indices := PackedInt32Array()


func _init() -> void:
	var how := ShaderMaterial.new()
	how.shader = SWAY
	material = how


## One blade from `foot` along `grows` (its length and way), `wide` at the foot, bent
## sideways by `bend` at its tip. `limp` 0 stands like a post, 1 goes with the wind.
func blade(foot: Vector2, grows: Vector2, wide: float, bend: float, limp: float,
		tone: Color) -> void:
	var side := Vector2(-grows.y, grows.x).normalized()
	var from := _points.size()
	for i: int in STEPS + 1:
		var t := float(i) / STEPS
		var at := foot + grows * t + side * bend * t * t
		var half := side * maxf(0.12, wide * 0.5 * (1.0 - t * 0.9))
		_points.append_array(PackedVector2Array([at - half, at + half]))
		_colours.append_array(PackedColorArray([tone, tone]))
		# How far it gives here, and which blade it is, so that no two nod together.
		var gives := Vector2(limp * t * t * grows.length(), foot.x)
		_uvs.append_array(PackedVector2Array([gives, gives]))
		if i > 0:
			var k := from + i * 2
			_indices.append_array(PackedInt32Array([k - 2, k - 1, k + 1, k - 2, k + 1, k]))


func blow(lean: float, seconds: float) -> void:
	var how := material as ShaderMaterial
	how.set_shader_parameter("lean", lean)
	how.set_shader_parameter("seconds", seconds)


## Who is walking through it, `him` his feet and how fast he goes (-1 to 1), and what went
## through it last: where, how long ago, how hard (ChinaSheet.shake()).
func stir(him: Vector3, shock: Vector4) -> void:
	var how := material as ShaderMaterial
	how.set_shader_parameter("him", him)
	how.set_shader_parameter("shock", shock)


func _draw() -> void:
	if not _indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _indices, _points,
			_colours, _uvs)
