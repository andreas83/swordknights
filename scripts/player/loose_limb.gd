class_name LooseLimb
extends PlayerArt
## A part of a duellist, off the duellist: the same costume on the same rig,
## with one part of it drawn, about its own middle. Severed moves it. It holds
## no sword: Fighter.kill() has already dropped that.

var part: Severed.Part = Severed.Part.HEAD
var facing := 1


## The `which` of the figure `art` draws, in its costume and its colours.
static func of(art: PlayerArt, which: Severed.Part, way: int) -> LooseLimb:
	var limb := LooseLimb.new()
	limb.part = which
	limb.facing = way
	limb.costume = art.costume
	limb.cloth = art.cloth
	limb.cloth_dark = art.cloth_dark
	limb.ink = art.ink
	return limb


func _bind() -> bool:
	return true


func _has_body() -> bool:
	return true


func _body_facing() -> int:
	return facing


func _draw() -> void:
	var pose := _pose({"glint": 0.0, "stance": 0.0, "arm_a": 1.5, "arm_b": 2.6})
	_rig(pose)
	match part:
		Severed.Part.HEAD:
			_centre(_head)
			costume.draw_head(self, pose)
			Severed.stump(self, _head + Vector2(0.0, 3.4))
		Severed.Part.ARM:
			_centre(_shoulder.lerp(_hand_front, 0.5))
			costume.draw_arm(self, _hand_front, false)
			Severed.stump(self, _shoulder)
		Severed.Part.LEG:
			_centre(_hip.lerp(_foot_front, 0.5))
			costume.draw_leg(self, _knee_front, _foot_front, false)
			Severed.stump(self, _hip)
		Severed.Part.HALF:
			_centre(_chest)
			_hip = _waist
			costume.draw_arm(self, _hand_back, true)
			costume.draw_body(self, pose)
			costume.draw_arm(self, _hand_front, false)
			costume.draw_head(self, pose)
			Severed.stump(self, _waist, 3.4)


func _centre(middle: Vector2) -> void:
	draw_set_transform(-middle)
