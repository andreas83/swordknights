class_name BlotArt
extends WorldFoeArt
## The one who runs: a guard in nothing but ink, dripping, who goes flat in the rain.


func _process(delta: float) -> void:
	super(delta)
	var blot := _guard as Blot
	if blot == null:
		return
	var up := blot.height()
	scale = Vector2(1.0 + 1.1 * (1.0 - up), maxf(0.03, up))


func _draw() -> void:
	var blot := _guard as Blot
	if blot == null:
		super()
		return
	var up := blot.height()
	if up > 0.06:
		super()
		for i: int in 4:
			var x := -4.5 + 3.0 * i
			var drop := fposmod(_time * (0.5 + 0.2 * i) + i * 0.37, 1.0)
			draw_line(Vector2(x, -9.0 + 4.0 * drop), Vector2(x, -6.5 + 6.0 * drop), style.ink, 0.9)
	if up >= 1.0:
		return
	# Undo the squash: a puddle is as flat as a puddle is.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / scale)
	var flat := 1.0 - up
	var edge := PackedVector2Array()
	for i: int in 26:
		var a := TAU * i / 26.0
		var far := 15.0 + 2.6 * sin(a * 3.0 + _time * 2.4) + 1.6 * sin(a * 5.0 - _time * 3.1)
		edge.append(Vector2(cos(a) * far * (0.55 + 0.45 * flat), -0.6 + sin(a) * 2.3 * flat))
	draw_colored_polygon(edge, style.ink)
	if blot.form == Blot.Form.RISES:
		# The blade is there first, from the first of the twenty-seven frames.
		var told := clampf(blot.form_time / blot.windup_time(), 0.0, 1.0)
		var foot := Vector2(blot.facing * 6.0, 0.0)
		var tip := foot + Vector2(blot.facing * 5.0, -30.0 * minf(1.0, told * 2.5))
		draw_line(foot, tip, style.steel, 1.5)
		star(tip, 2.0 + 3.0 * sin(told * PI))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
