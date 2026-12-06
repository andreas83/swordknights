extends GutTest
const Support := preload("res://tests/fighter_support.gd")
## The duel's three impacts (scripts/duel/duel_impacts.gd): a roll's dust, a
## clash's sparks and a dive kick's thud. Presentation only, so these pin what
## is shown and when it ends, not any gameplay number.


func test_a_roll_landing_throws_up_dust_that_ends() -> void:
	var fx := DuelImpacts.new()
	fx.roll_landing(Vector2.ZERO)
	assert_gt(fx.count(), 0, "a roll landing shows something")
	fx.step(2.0)
	assert_eq(fx.count(), 0, "and all of it is gone after two seconds")


func test_the_dust_goes_out_along_the_floor_both_ways() -> void:
	var fx := DuelImpacts.new()
	fx.roll_landing(Vector2.ZERO)
	fx.step(0.1)
	var left := 0
	var right := 0
	for p: Dictionary in fx._live:
		if (p["v"] as Vector2).x < 0.0:
			left += 1
		elif (p["v"] as Vector2).x > 0.0:
			right += 1
	assert_gt(left, 0, "some dust rolls left")
	assert_gt(right, 0, "and some rolls right")


func test_a_clash_sprays_sparks_that_fall() -> void:
	var fx := DuelImpacts.new()
	fx.clash_spray(Vector2(3.0, -10.0))
	assert_eq(fx.count(), 10, "ten sparks")
	fx.step(0.1)
	for p: Dictionary in fx._live:
		assert_eq(int(p["kind"]), DuelImpacts.Kind.SPARK)
	var before := 0.0
	for p: Dictionary in fx._live:
		before = (p["v"] as Vector2).y
	fx.step(0.1)
	var after := 0.0
	for p: Dictionary in fx._live:
		after = (p["v"] as Vector2).y
	assert_gt(after, before, "gravity pulls the sparks down")


func test_a_dive_kick_leaves_a_flare_and_a_thud() -> void:
	var fx := DuelImpacts.new()
	fx.dive_impact(Vector2.ZERO)
	var flares := 0
	for p: Dictionary in fx._live:
		if int(p["kind"]) == DuelImpacts.Kind.FLARE:
			flares += 1
	assert_eq(flares, 1, "one flare at the heel")
	assert_gt(fx.count(), 1, "and the thud of dust with it")
	fx.step(DuelImpacts.FLARE_TTL + 0.01)
	assert_eq(_kinds(fx, DuelImpacts.Kind.FLARE), 0, "the flare is over in a blink")


func test_the_live_effects_are_capped() -> void:
	var fx := DuelImpacts.new()
	for i: int in 40:
		fx.clash_spray(Vector2.ZERO)
	assert_lte(fx.count(), DuelImpacts.MAX_LIVE, "a flurry of clashes is bounded")


func test_drawing_is_safe_with_nothing_alive() -> void:
	var fx := DuelImpacts.new()
	var canvas := Node2D.new()
	add_child_autofree(canvas)
	fx.draw(canvas)
	assert_eq(fx.count(), 0, "nothing to draw is no error")


func _kinds(fx: DuelImpacts, kind: int) -> int:
	var n := 0
	for p: Dictionary in fx._live:
		if int(p["kind"]) == kind:
			n += 1
	return n


## The figure throws up dust on the frame its roll becomes the rise, and not
## before: the state change is what it watches.
func test_the_figure_shows_its_roll_landing_once() -> void:
	await wait_physics_frames(1)
	var stage: Object = Support.build(get_tree().root)
	var art := FighterArt.dress(stage.a, 0)
	stage.place(200.0)
	stage.run(1, Support.DOWN | Support.JUMP, 0)
	var impacts: DuelImpacts = art._impacts
	var before_landing := impacts.count()
	var landed := false
	for frame: int in stage.tuning.roll_frames + stage.tuning.roll_recover + 4:
		stage.run(1, 0, 0)
		art._process(1.0 / 60.0)
		if stage.a.state == Fighter.State.RISING and not landed:
			landed = true
			assert_gt(impacts.count(), before_landing, "the roll's dust is shown at the landing")
	assert_true(landed, "the roll did land")
	stage.dispose()


func test_a_knockdown_bursts_and_a_death_bursts_more() -> void:
	var hit := DuelImpacts.new()
	hit.hit_burst(Vector2.ZERO)
	var death := DuelImpacts.new()
	death.death_burst(Vector2.ZERO)
	assert_gt(hit.count(), 0, "a hit on a foe shows something")
	assert_gt(death.count(), hit.count(), "and a death shows more than a hit")
	death.step(3.0)
	assert_eq(death.count(), 0, "and the death is over after three seconds")


func test_a_trail_is_left_while_the_blade_thrusts_and_ends() -> void:
	var fx := DuelImpacts.new()
	fx.trail(Vector2(0, -10), Vector2(8, -10))
	assert_eq(fx.count(), 1, "one stroke of the blade's path")
	fx.step(0.05)
	assert_eq(fx.count(), 1, "it is still there a moment later")
	fx.step(DuelImpacts.TRAIL_TTL)
	assert_eq(fx.count(), 0, "and gone within a few frames")


func test_a_thrust_draws_its_trail_on_the_figure() -> void:
	await wait_physics_frames(1)
	var stage: Object = Support.build(get_tree().root)
	var art := FighterArt.dress(stage.a, 0)
	stage.place(200.0)
	stage.run(1, Support.ATTACK, 0)
	var saw_trail := false
	for frame: int in 12:
		stage.run(1, 0, 0)
		# A frame drawn, so the blade's tip is where the blade is.
		await wait_process_frames(1)
		for p: Dictionary in art._impacts._live:
			if int(p["kind"]) == DuelImpacts.Kind.TRAIL:
				saw_trail = true
	assert_true(saw_trail, "the blade leaves a trail while it is thrust")
	stage.dispose()
