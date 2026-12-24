class_name MasterArt
extends WorldFoeArt
## The Master: a white robe on white paper, so that he is a line, a red sash and a blade. Every
## wound stays on him, as the prince's stay on the prince.

const SASH := 9

## The seal's red, from whoever paints this world.
var red := Color.TRANSPARENT


func _master() -> Master:
	return _guard as Master


func _draw() -> void:
	var master := _master()
	if master == null:
		super()
		return
	match master.act:
		Master.Act.SITS:
			_draw_sitting()
		Master.Act.SINKS:
			_draw_blot(clampf(master.act_time / Master.SINK_TIME, 0.0, 1.0), 0.0)
		Master.Act.UNDER:
			_draw_blot(1.0, 0.0)
		Master.Act.MARKS:
			_draw_blot(1.0, clampf(master.act_time / master.windup_time(), 0.0, 1.0))
		_:
			if master.act == Master.Act.DASHES:
				for i: int in 5:
					draw_line(Vector2(-_f * 14.0, -4.0 - 3.6 * i), Vector2(-_f * (44.0 + 9.0 * (i % 3)),
						-3.6 - 3.6 * i), Palette.with_alpha(style.ink, 0.5), 1.1)
			super()
			_draw_wounds(master)


func _draw_tail(_pose_now: Dictionary) -> void:
	_draw_sash(_belt, 1.0)


## Two ends of it, behind him, longer than is of any use in a fight.
func _draw_sash(from: Vector2, much: float) -> void:
	for end: int in 2:
		var line := PackedVector2Array()
		for i: int in SASH:
			var t := i / float(SASH - 1)
			line.append(from + Vector2(-_f * (4.0 + 17.0 * t) * much, 1.0 + 7.0 * t * (1.0 + end * 0.6)
				+ sin(_time * 5.0 - t * 5.0 + end) * 2.2 * t))
		draw_polyline(line, red, 2.0 - 0.5 * end)


func _draw_wounds(master: Master) -> void:
	var many := master.wounds
	for i: int in master.phase:
		many += Master.WOUNDS[i]
	for i: int in many:
		var at := _hip.lerp(_shoulder, 0.1 + 0.8 * ChinaSheet.die(i * 2.7 + 1.0)) \
			+ Vector2(3.6 * ChinaSheet.die(i * 5.3) - 1.8, 0.0)
		draw_line(at + Vector2(-1.8, -1.0), at + Vector2(1.8, 1.2), Palette.blood, 1.3)


## On his heels, the sword across his knees. He has been there for some time.
func _draw_sitting() -> void:
	var rob := PackedVector2Array([Vector2(-8.0, 0.0), Vector2(-5.0, -8.0), Vector2(-2.4, -13.0),
		Vector2(2.4, -13.0), Vector2(4.6, -7.0), Vector2(8.6, 0.0)])
	style.plane(self, rob, style.body)
	draw_line(Vector2(-4.4, -6.6), Vector2(4.6, -6.2), red, 2.0)
	style.draw_sword(self, Vector2(-9.0, -3.4), Vector2(1.0, -0.04), BLADE_LEN, false)
	style.draw_head(self, Vector2(0.0, -16.6), _f, false)
	_beard(Vector2(0.0, -16.6))
	for i: int in 3:
		draw_circle(Vector2(-4.0 + 4.0 * i, -13.4 + absf(i - 1.0)), 1.6, style.body)


func _draw_head(pose: Dictionary) -> void:
	super(pose)
	_beard(_head)


func _beard(at: Vector2) -> void:
	for i: int in 3:
		draw_line(at + Vector2(_f * (1.0 + i * 0.8), 2.0), at + Vector2(_f * (2.4 + i * 0.7)
			- sin(_time * 2.0) * 0.6, 7.4 - i), style.ink, 0.8)


## What there is of him while he is in the ground: a stain in the snow that moves, and in
## the tell the blade, first.
func _draw_blot(flat: float, told: float) -> void:
	var edge := PackedVector2Array()
	for i: int in 28:
		var a := TAU * i / 28.0
		var far := (13.0 + 6.0 * told + 2.4 * sin(a * 3.0 + _time * 5.0) + 1.5 * sin(a * 7.0
			- _time * 6.0)) * flat
		edge.append(Vector2(cos(a) * far, -0.8 + sin(a) * 2.6 * flat))
	if flat > 0.05:
		draw_colored_polygon(edge, style.ink)
	draw_line(Vector2(-9.0, -1.6), Vector2(6.0, -1.9), red, 1.1)
	if told <= 0.0:
		return
	for i: int in 9:
		var luck := ChinaSheet.die(i * 1.9)
		var up := fposmod(told * (1.2 + luck) + luck, 1.0)
		draw_circle(Vector2(-14.0 + 28.0 * luck, -3.0 - 26.0 * up), 1.5 * (1.0 - up * 0.6), style.ink)
	var tip := Vector2(0.0, -5.0 - 21.0 * minf(1.0, told * 1.6))
	draw_line(Vector2.ZERO, tip, style.steel, 1.7)
	star(tip, 2.0 + 3.4 * sin(told * PI))
