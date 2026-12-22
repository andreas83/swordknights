extends GutTest
## No one idea is enough against HARD (tests/cpu_strategies.gd): ten players who do
## one thing each, as fast as a machine can, and none of them may own it.
##
## The bots see the live match and press on the frame; HARD sees it eight frames
## late. So they are better than people at the one thing, and nowhere is it asked
## that HARD win. Before this suite HARD lost to "run in and thrust HIGH" in ten
## rounds of twelve, and nobody knew. docs/duel-match.md has the larger table.

const Cpu := preload("res://tests/cpu_support.gd")
const Strategies := preload("res://tests/cpu_strategies.gd")

const LIMIT := 10800
const ROUNDS := 2


func test_no_single_idea_owns_the_hard_computer() -> void:
	await wait_physics_frames(1)
	var strip := DuelStrips.open(DuelStrips.TUG)
	var lost := 0
	var played := 0
	var swept := PackedStringArray()
	var line := PackedStringArray()
	for named: String in Strategies.NAMES:
		var here := 0
		for i: int in ROUNDS:
			var cpu := DuelCpu.new(1, DuelBrain.Difficulty.HARD, 1000 + i)
			var bout := Cpu.bout(get_tree().root, strip,
				[Strategies.make(named, 0, 1000 + i), cpu], LIMIT)
			assert_gt((bout["kills"] as PackedInt32Array)[0]
				+ (bout["kills"] as PackedInt32Array)[1], 0, "%s: they fought" % named)
			here += int(int(bout["winner"]) == 0)
			played += 1
		lost += here
		line.append("%s %d" % [named, here])
		if here == ROUNDS:
			swept.append(named)
	gut.p("rounds HARD lost, of %d each: %s" % [ROUNDS, ", ".join(line)])
	assert_eq(played, Strategies.NAMES.size() * ROUNDS)
	assert_lte(lost * 10, played * 4, "at most four rounds in ten to all of them together")
	assert_lte(swept.size(), 2, "and hardly any takes every round: %s" % ", ".join(swept))
