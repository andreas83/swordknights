extends GutTest
## A duel jump has a body in it: it slows to its top instead of stopping there,
## its poses meet at the apex, and leaving and meeting the floor are both seen
## and heard, once each (DuelTuning.jump_release_gravity, JumpWatch, FighterArt,
## FighterAudio; docs/duel-combat.md, "The jump").
##
## The owner asked for the jump to feel more natural. Frame by frame, a tap
## rose 4.3 px and then 0.9; the figure changed pose on one frame; and nothing
## at all happened when it landed.
##
## Seen to fail: with a pull as hard as the old cut, with the poses changing on
## one frame, with the figure not watching for the jump, and with a watch that
## looks at replayed frames and remembers every fall -- five of the six go red.
## The sixth, that every frame of hold buys height, held before as well.

const Support := preload("res://tests/fighter_support.gd")
const DT := 1.0 / 60.0

var _stage: Object
var _art: FighterArt


func before_each() -> void:
	await wait_physics_frames(1)
	_stage = Support.build(get_tree().root)
	_art = FighterArt.dress(_stage.a, 0)
	_stage.place(200.0)
	_step(0, 5)


func after_each() -> void:
	_stage.dispose()


func _step(bits: int, frames: int = 1) -> void:
	for _frame: int in frames:
		_stage.run(1, bits, 0)
		_art._process(DT)


## Pixels risen on each frame of a jump held for `hold` frames.
func _rises(hold: int) -> Array[float]:
	var out: Array[float] = []
	for frame: int in 60:
		var before: float = _stage.a.position.y
		_step(Support.JUMP if frame < hold else 0)
		out.append(before - _stage.a.position.y)
		if frame > 0 and _stage.a.grounded:
			break
	return out


## However long the thumb stays down, no frame of the arc loses more than 2 px
## of speed: gravity takes 0.67, the release 1.73, and the cut took 3.4.
func test_letting_go_slows_the_rise_and_does_not_stop_it() -> void:
	for hold: int in range(1, 12):
		var rises := _rises(hold)
		_step(0, 5)
		var worst := 0.0
		# The last frame is the floor's doing.
		for i: int in range(1, rises.size() - 1):
			worst = maxf(worst, rises[i - 1] - rises[i])
		assert_gt(rises.size(), 8, "a %d-frame hold did jump" % hold)
		assert_lt(worst, 2.0, "a %d-frame hold loses %.2f px in one frame" % [hold, worst])


## Longer is never lower: every extra frame of hold up to the full jump counts.
func test_every_frame_of_hold_buys_height() -> void:
	var last := 0.0
	for hold: int in range(_stage.tuning.jump_min_hold, 9):
		var top := 0.0
		var at := 0.0
		for rise: float in _rises(hold):
			at += rise
			top = maxf(top, at)
		_step(0, 5)
		assert_gt(top, last + 0.5, "%d frames rise higher than %d" % [hold, hold - 1])
		last = top


func test_the_rise_becomes_the_fall_without_a_snap() -> void:
	var widest := 0.0
	var before := 0.0
	for frame: int in 40:
		_step(Support.JUMP)
		if frame > 0 and _stage.a.grounded:
			break
		var knee := float(_art._in_the_air()["knee"])
		if frame > 0:
			widest = maxf(widest, absf(knee - before))
		before = knee
	assert_gt(widest, 0.0, "the pose did change")
	assert_lt(widest, 0.9, "by less than half of it in any one frame (%.2f of 1.8)" % widest)


## One beat each, on a watch that looks every frame, and never for a roll.
func test_a_jump_is_told_once_up_and_once_down() -> void:
	var watch := JumpWatch.new()
	var beats := {JumpWatch.Beat.TOOK_OFF: 0, JumpWatch.Beat.LANDED: 0}
	for frame: int in 40:
		_step(Support.JUMP if frame < 2 else 0)
		var beat := watch.look(_stage.a) if frame > 0 else JumpWatch.Beat.NONE
		if frame == 0:
			# The watch has to have seen the floor to know it was left.
			continue
		if beats.has(beat):
			beats[beat] += 1
	assert_eq(beats[JumpWatch.Beat.TOOK_OFF], 0, "a watch begun in the air invents no take-off")
	assert_eq(beats[JumpWatch.Beat.LANDED], 1, "one landing")
	for frame: int in 40:
		_step(Support.JUMP if frame < 2 else 0)
		var beat := watch.look(_stage.a)
		if beats.has(beat):
			beats[beat] += 1
	assert_eq(beats[JumpWatch.Beat.TOOK_OFF], 1, "one take-off")
	assert_eq(beats[JumpWatch.Beat.LANDED], 2, "and one landing more")
	assert_between(watch.weight, 0.3, 0.8, "a hop lands with some of a fall's weight")
	for frame: int in 60:
		_step(Support.DOWN | Support.JUMP if frame == 0 else 0)
		assert_eq(watch.look(_stage.a), JumpWatch.Beat.NONE, "a roll is not a jump")


func test_a_replayed_landing_is_not_told_again() -> void:
	var watch := JumpWatch.new()
	watch.look(_stage.a)
	_step(Support.JUMP)
	_stage.a.replaying = true
	assert_eq(watch.look(_stage.a), JumpWatch.Beat.NONE, "a replayed frame is not news")
	_stage.a.replaying = false
	assert_eq(watch.look(_stage.a), JumpWatch.Beat.TOOK_OFF, "the frame it ends on is")


## The figure bends where it lands and stretches where it leaves, and the dust
## stays on the stone while the fighter runs on.
func test_the_figure_shows_both_and_leaves_its_dust_behind() -> void:
	_step(Support.RIGHT, 6)
	_step(Support.RIGHT | Support.JUMP)
	assert_gt(_art._impulse, 0.0, "stretched as it leaves")
	assert_gt(_art._impacts.count(), 0, "with a puff")
	for _frame: int in 40:
		_step(Support.RIGHT)
		if _stage.a.grounded:
			break
	assert_lt(_art._impulse, 0.0, "bent as it lands")
	var puffs := _art._impacts._live.filter(
		func(p: Dictionary) -> bool: return bool(p["stays"]) and float(p["age"]) == 0.0)
	assert_eq(puffs.size(), 2, "a puff to each side")
	var middle: float = _stage.a.position.x
	_step(Support.RIGHT, 6)
	var at: float = _stage.a.position.x
	for p: Dictionary in puffs:
		at += (p["p"] as Vector2).x / puffs.size()
	assert_gt(_stage.a.position.x - middle, 10.0, "the fighter ran on")
	assert_almost_eq(at, middle, 1.0, "and the dust stayed where it landed")
