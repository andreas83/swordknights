extends SceneTree
## Generates many levels of Endless' worlds and proves them, over the whole range of
## difficulty: what tests/unit/test_world_generator.gd does with a few.
##
##     godot --headless --path . --script tools/prove_worlds.gd -- --seeds 200 [--page river]
##         [--out DIR]
##
## Every level is asked for more than the game asks: besides the way out, that nobody can
## get anywhere in it he cannot get out of, that each torch it lists is good for a
## checkpoint, and that each ring can be had. Prints how long one takes to generate and
## which beats came up. Exits 1 if any level fails.

var _failed := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var seeds := _word(args, "--seeds", "20").to_int()
	var only := _word(args, "--page", "")
	var out := _word(args, "--out", "")
	for place: StringName in WorldGenerator.PLACES:
		for page: String in WorldGenerator.PLACES[place]:
			if only == "" or only == page:
				_prove(page, seeds, out)
	print("FAILED: %d" % _failed if _failed > 0 else "all proved")
	quit(int(_failed > 0))


func _word(args: PackedStringArray, called: String, otherwise: String) -> String:
	var at := args.find(called)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else otherwise


func _prove(page: String, seeds: int, out: String) -> void:
	var took: Array[float] = []
	var tries := 0
	var kinds := {}
	var wide := 0
	for i: int in seeds:
		var hard := WorldGenerator.START + (0.95 - WorldGenerator.START) * i / maxi(1, seeds - 1)
		var before := Time.get_ticks_usec()
		var made := WorldGenerator.build(page, 5000 + i * 7919, hard, 1 + i % 12)
		took.append((Time.get_ticks_usec() - before) / 1000.0)
		tries += int(made["attempts"])
		var why := String(made["reason"]) if not made["ok"] else fault(made["level"])
		if why != "":
			_failed += 1
			print("%s seed %d at %.2f: %s" % [page, 5000 + i * 7919, hard, why])
		if not made["ok"]:
			continue
		wide += (made["level"] as AsciiLevel).cols
		for mark: Dictionary in (made["level"] as AsciiLevel).entities:
			kinds[mark["kind"]] = int(kinds.get(mark["kind"], 0)) + 1
		if out != "":
			var file := FileAccess.open("%s/%s_%03d.txt" % [out, page, i], FileAccess.WRITE)
			file.store_string(made["text"])
	took.sort()
	print("%s: %d levels, %d attempts, %d columns; ms median %.0f, worst %.0f; %s" % [page, seeds,
		tries, wide / seeds, took[seeds / 2], took[-1], kinds])


## What is wrong with `level`, or "".
static func fault(level: AsciiLevel) -> String:
	var walked := LevelReachability.survey(level)
	if not bool(walked["ok"]):
		return walked["reason"]
	if not (walked["stranded"] as Dictionary).is_empty():
		return "stranded at %s" % (walked["stranded"] as Dictionary).keys()[0]
	var torches := ReachRoute.listed(level)
	var marked := 0
	for mark: Dictionary in level.entities:
		marked += int(String(mark["kind"]) == "torch")
		if String(mark["kind"]) == "relic" \
				and not WorldGrammar._is_in_reach(walked["reached"], mark["cell"]):
			return "no way to the ring at %s" % mark["cell"]
	if marked != torches.size():
		return "%d torches and %d listed" % [marked, torches.size()]
	if LevelReachability.prove_checkpoints(level, torches).size() != torches.size():
		return "a torch that is no checkpoint"
	return ""
