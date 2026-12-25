class_name InkTrees
extends RefCounted
## What grows on the sheets of China, dried into a Daub: pines of three habits, a dead snag, a
## bush out of a cliff's face. Which one stands where, and how it has grown, is thrown from the
## place it stands in, so that a row of them is a row of trees and not of one stamp.

enum Habit { STAGE, FLUNG, TWIN }


## A pine whose foot is at `foot`, `size` tall, leaning to `side`; `dark` 1 is near and black.
static func pine(on: Daub, foot: Vector2, size: float, side: float, dark: float,
		habit: Habit) -> void:
	var tone := Palette.paper.lerp(Palette.ink, dark)
	match habit:
		Habit.STAGE:
			_stem(on, foot, size, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.10, 0.30),
				Vector2(0.07, 0.62), Vector2(0.24, 1.0)]), side, tone, 6)
		Habit.FLUNG:
			# It has grown away from the wind, and further out than up.
			_stem(on, foot, size, PackedVector2Array([Vector2(0.0, 0.0), Vector2(-0.08, 0.26),
				Vector2(0.16, 0.52), Vector2(0.62, 0.66)]), side, tone, 5)
		Habit.TWIN:
			_stem(on, foot, size, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.05, 0.4),
				Vector2(-0.06, 0.7), Vector2(0.04, 1.0)]), side, tone, 5)
			_stem(on, foot + Vector2(side * size * 0.05, 0.0), size * 0.66,
				PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.26, 0.34), Vector2(0.34, 0.7),
				Vector2(0.60, 1.0)]), side, tone, 4)


static func _stem(on: Daub, foot: Vector2, size: float, through: PackedVector2Array, side: float,
		tone: Color, limbs: int) -> void:
	var line := PackedVector2Array()
	for at: Vector2 in through:
		line.append(foot + Vector2(at.x * side, -at.y) * size)
	line = ChinaSheet.curve(line, 5)
	ChinaSheet.stroke(on, line, size * 0.085, size * 0.022, tone)
	for k: int in limbs:
		var luck := ChinaSheet.die(foot.x * 0.37 + k * 5.1)
		var from := line[mini(line.size() - 1, roundi(lerpf(5.0, line.size() - 1.0,
			(k + 0.6 * luck) / limbs)))]
		var way := side if k % 2 == 1 else -side
		var reach := size * (0.20 + 0.26 * luck) * (1.15 - 0.5 * float(k) / limbs)
		var tip := from + Vector2(way * reach, -size * (0.02 + 0.06 * luck))
		ChinaSheet.stroke(on, PackedVector2Array([from, from.lerp(tip, 0.5)
			+ Vector2(0.0, size * 0.015), tip]), size * 0.032, size * 0.012, tone)
		needles(on, from.lerp(tip, 0.72), reach * 0.75, size * 0.075, tone)
	needles(on, line[-1], size * 0.17, size * 0.075, tone)


## A flat cloud of them, `half` to either side, standing up off one line.
static func needles(on: Daub, at: Vector2, half: float, tall: float, tone: Color) -> void:
	var many := clampi(ceili(half * 1.3), 7, 26)
	for i: int in many:
		var t := lerpf(-1.0, 1.0, float(i) / (many - 1))
		var luck := ChinaSheet.die(at.x + i * 2.7 + at.y)
		var root := at + Vector2(t * half, 0.8 * luck)
		var dome := sqrt(maxf(0.0, 1.0 - t * t))
		var up := Vector2(t * tall * 0.9, -tall * (0.35 + 0.75 * dome) * (0.7 + 0.5 * luck))
		var wide := Vector2(maxf(0.35, tall * 0.09), 0.0)
		on.piece(root - wide, root + wide, root + up + wide * 0.4, root + up - wide * 0.4, tone)


## A tree that is dead: three or four bare strokes, and room on them for a crow.
static func snag(on: Daub, foot: Vector2, size: float, side: float, dark: float) -> Vector2:
	var tone := Palette.paper.lerp(Palette.ink, dark)
	var line := ChinaSheet.curve(PackedVector2Array([foot, foot + Vector2(-side * 0.06, -0.35) * size,
		foot + Vector2(side * 0.10, -0.68) * size, foot + Vector2(side * 0.02, -1.0) * size]))
	ChinaSheet.stroke(on, line, size * 0.08, 0.5, tone)
	var perch := foot + Vector2(side * 0.46, -0.80) * size
	ChinaSheet.stroke(on, ChinaSheet.curve(PackedVector2Array([line[8], line[8].lerp(perch, 0.6)
		+ Vector2(0.0, size * 0.07), perch])), size * 0.035, 0.5, tone)
	ChinaSheet.stroke(on, PackedVector2Array([line[5], line[5] + Vector2(-side * 0.22, -0.10) * size,
		line[5] + Vector2(-side * 0.30, -0.24) * size]), size * 0.03, 0.4, tone)
	ChinaSheet.stroke(on, PackedVector2Array([line[11], line[11]
		+ Vector2(-side * 0.14, -0.13) * size]), size * 0.02, 0.4, tone)
	return perch


## Something that holds on in the face of a cliff: out, and then up.
static func bush(on: Daub, root: Vector2, side: float, size: float, dark: float) -> void:
	var tone := Palette.paper.lerp(Palette.ink, dark)
	var tip := root + Vector2(side * size, -size * 0.25)
	ChinaSheet.stroke(on, ChinaSheet.curve(PackedVector2Array([root, root + Vector2(side * size * 0.6,
		size * 0.12), tip])), size * 0.11, 0.6, tone)
	needles(on, tip, size * 0.5, size * 0.28, tone)
	needles(on, root.lerp(tip, 0.55) + Vector2(0.0, size * 0.02), size * 0.32, size * 0.22, tone)
