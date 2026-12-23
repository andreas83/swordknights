class_name LevelGenerator
extends RefCounted
## Chains grammar segments into a playable level, then proves it is playable.
##
##     var level := LevelGenerator.generate(0xC0FFEE, 160, 0.55)
##
## Deterministic by construction: all randomness comes from one seeded
## RandomNumberGenerator, drawn in a fixed order, and nothing here touches the
## global `randi`. The same (seed, length, difficulty) always produces
## byte-identical text — that is what makes a seed worth reporting.
##
## The chain itself cannot produce a seam: every segment declares an entry and
## an exit height, the next segment's entry is the previous one's exit, and
## each segment fills its own ground from its surface row down to the bedrock.
## What the chain *can* produce is a level that is no longer solvable — a gap
## landed next to a wall, a relic shelf that blocks the only approach — so
## every candidate goes through LevelReachability before it is returned. A
## rejected candidate is retried under a fresh sub-seed derived from the
## original, so a retry is as reproducible as a first attempt.

## Shortest level worth generating: head terrace, one beat, tail terrace.
const MIN_LENGTH := 32
## How many sub-seeds to try before admitting defeat. Verification failures are
## rare (see docs/level-generation.md), so this is generous rather than tuned.
const MAX_ATTEMPTS := 24
## Segments harder than the requested difficulty by more than this never appear.
const DIFFICULTY_TOLERANCE := 0.25
## The campaign's families of mechanism a full ruin is built around, and the most
## wires of it -- gates, runs of crumbling stone -- it carries.
##
## One family a ruin, never both, which is the campaign's rule for a chapter
## (docs/campaign.md) and is kept here for a second reason: every wire can double
## what the proof has to search, a gate's on top of a slab's, and the ruin is
## built and its torches proved while the player waits behind the wipe.
const FAMILIES := {"tired_deck": 3, "gatehouse": 2}

## Decks audited already, by their shape: what CrumbleAudit said of each.
static var _audited: Dictionary = {}

const ADJECTIVES: PackedStringArray = [
	"Sunken", "Gilded", "Hollow", "Quiet", "Burning", "Drowned",
	"Forgotten", "Narrow", "Bitter", "Old", "Shifting", "Patient",
]
const NOUNS: PackedStringArray = [
	"Cistern", "Terrace", "Halls", "Stair", "Reservoir", "Vault",
	"Gallery", "Causeway", "Catacomb", "Rampart", "Aqueduct", "Court",
]


## Generates and verifies a level. Returns null — after pushing an error — when
## no sub-seed produced a solvable level, rather than handing back a level the
## player cannot finish.
static func generate(seed_value: int, length: int, difficulty: float,
		full: bool = false) -> AsciiLevel:
	var result := build(seed_value, length, difficulty, full)
	if not bool(result["ok"]):
		return null
	return result["level"] as AsciiLevel


## The ASCII the generator would write to a file, header comments and all.
## Empty when generation failed.
static func generate_text(seed_value: int, length: int, difficulty: float) -> String:
	var result := build(seed_value, length, difficulty)
	if not bool(result["ok"]):
		return ""
	return String(result["text"])


## Generation with the paperwork: `{ok, text, level, attempts, report, beats,
## reason}`. The CLI and the tests use this; `generate` is the short form.
##
## `full` builds with the campaign's beats as well as the first nine, as Endless
## does (LevelGrammar.templates()).
static func build(seed_value: int, length: int, difficulty: float,
		full: bool = false) -> Dictionary:
	var target := maxi(length, MIN_LENGTH)
	var diff := clampf(difficulty, 0.0, 1.0)
	var reasons := PackedStringArray()

	for attempt: int in MAX_ATTEMPTS:
		var stream := sub_seed(seed_value, attempt)
		var composed := _compose(stream, target, diff, seed_value, true, full)
		var level := AsciiLevel.new()
		level.parse(String(composed["text"]))

		var report := LevelReachability.verify(level)
		# A secret has its own proof (LevelReachability.audit_secrets): never
		# the way, never a trap. One that fails it is left out rather than
		# costing the level, which was sound before the secret was carved.
		if bool(report["ok"]) and not level.secrets.is_empty() \
				and not bool(LevelReachability.audit_secrets(at_rest(level))["ok"]):
			composed = _compose(stream, target, diff, seed_value, false, full)
			level = AsciiLevel.new()
			level.parse(String(composed["text"]))
			report = LevelReachability.verify(level)
		if bool(report["ok"]):
			var fallen := _audit_decks(composed["beats"] as Array[Dictionary])
			if not bool(fallen["ok"]):
				report = fallen
		if bool(report["ok"]) and not GooseRoom.is_sound(level):
			report = {"ok": false, "reason": "a plain door with no way on from it"}
		if bool(report["ok"]):
			return {
				"ok": true,
				"text": String(composed["text"]),
				"level": level,
				"beats": composed["beats"],
				"attempts": attempt + 1,
				"report": report,
				"reason": "",
			}
		reasons.append("attempt %d: %s" % [attempt + 1, String(report["reason"])])

	var reason := (
		"could not generate a solvable level for seed %d (length %d, difficulty %.2f) "
		% [seed_value, target, diff]
		+ "in %d attempts — %s" % [MAX_ATTEMPTS, " | ".join(reasons)]
	)
	push_error(reason)
	return {"ok": false, "reason": reason, "text": "", "level": null,
		"beats": [], "attempts": MAX_ATTEMPTS, "report": {}}


## The proof that no deck of crumbling stone in the ruin can strand anyone,
## however its runs are brought down and by whom (CrumbleAudit): each deck on
## its own, as a level two terraces long.
##
## On its own is enough, because a run changes no cell but its own. Everything
## left of a deck reaches its left end and everything right of it reaches the
## door by the proof the whole ruin has just had, with the stone standing; what
## falling could take away is the way across, and that is all inside the deck.
## Auditing the ruin whole asks the same question once per subset of every run
## in it, over every cell, and took up to sixteen seconds.
static func _audit_decks(beats: Array[Dictionary]) -> Dictionary:
	for spec: Dictionary in beats:
		if String(spec["id"]) != "tired_deck":
			continue
		# The same deck is asked for again and again; its shape is its answer.
		var params: Dictionary = spec["params"]
		var shape := [spec["entry"], params["left"], params["runs"], params["slabs"],
			params["right"]]
		if not _audited.has(shape):
			_audited[shape] = CrumbleAudit.audit(deck_alone(spec))
		if not bool(_audited[shape]["ok"]):
			return _audited[shape]
	return {"ok": true}


## `level` with its wires settled -- every gate up, every slab whole -- which is
## the level its secret is audited in; `level` itself when it has none.
##
## The audit floods the ruin once per opened secret, and over every state of
## every wire each time, to ask whether the room is a way or a trap. No wire can
## change that answer: _secret_spot() carves the room out of solid stone, a
## pocket off one floor with one doorway, so what is reached from inside it is
## that floor, whatever the gates are doing. The way to the door itself was
## proved with the wires live, before this is asked.
static func at_rest(level: AsciiLevel) -> AsciiLevel:
	if ReachModel.for_level(level).is_empty():
		return level
	var still := level.copy()
	for mark: Dictionary in level.entities:
		var gate := String(mark["kind"]) == "gate"
		if gate or String(mark["kind"]) == "crumbling":
			for cell: Vector2i in Mechanism.mark_cells(mark):
				still.set_kind(cell.x, cell.y, Tiles.Kind.EMPTY if gate else Tiles.Kind.SOLID)
	still.entities = level.entities.filter(func(mark: Dictionary) -> bool:
		return String(mark["kind"]) not in ["gate", "crumbling", "plate"])
	return still


## `spec`'s deck between two flat terraces, the prince at one end and the door at
## the other.
static func deck_alone(spec: Dictionary) -> AsciiLevel:
	var entry := int(spec["entry"])
	var width := int(spec["width"])
	var canvas := LevelGrammar.Canvas.new(width + 6, LevelGrammar.ROWS)
	LevelGrammar.stamp(canvas, 0, LevelGrammar.flat_terrace(entry, 3))
	LevelGrammar.stamp(canvas, 3, spec)
	LevelGrammar.stamp(canvas, width + 3, LevelGrammar.flat_terrace(entry, 3))
	canvas.set_cell(1, LevelGrammar.stand_row(entry), LevelGrammar.SPAWN)
	canvas.set_cell(width + 4, LevelGrammar.stand_row(entry), LevelGrammar.EXIT)
	var level := AsciiLevel.new()
	level.parse("\n".join(canvas.to_lines()))
	return level


## Mixes the caller's seed with the attempt number. Public because "a retry is as
## reproducible as a first attempt" is part of the contract, and the only way
## to check that from outside is to be able to ask for attempt N's seed.
##
## A retry has to be a different level but still a reproducible one, so this is
## a hash rather than a fresh random seed: murmur3's 32-bit finaliser, with the
## seed's high word folded in first. Every intermediate is masked back to 32
## bits, so the arithmetic never overflows and the result cannot drift between
## platforms.
static func sub_seed(seed_value: int, attempt: int) -> int:
	const MASK := 0xFFFFFFFF
	const MIX := 0x45D9F3B
	var h := (seed_value ^ (seed_value >> 32)) & MASK
	h = (h ^ ((attempt + 1) * 0x9E3779B1)) & MASK
	h = ((h ^ (h >> 16)) * MIX) & MASK
	h = ((h ^ (h >> 16)) * MIX) & MASK
	return (h ^ (h >> 16)) & MASK


## --- composition -----------------------------------------------------------

static func _compose(stream_seed: int, target: int, difficulty: float,
		display_seed: int, with_secret: bool = true, full: bool = false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = stream_seed

	var beats := _chain(rng, target, difficulty, full)
	var cols := 0
	for spec: Dictionary in beats:
		cols += int(spec["width"])

	var canvas := LevelGrammar.Canvas.new(cols, LevelGrammar.ROWS)
	var marks: Array[Dictionary] = []
	var x := 0
	for spec: Dictionary in beats:
		spec["x"] = x
		for mark: Dictionary in LevelGrammar.stamp(canvas, x, spec):
			marks.append(mark)
		x += int(spec["width"])

	var placed := _place_entities(canvas, beats, marks, rng, difficulty, full)
	placed["secrets"] = _place_secret(canvas, beats, placed, stream_seed) if with_secret else 0
	if full:
		canvas = GooseRoom.build_onto(canvas, beats, placed, stream_seed)
	# Two words and no seed: Hud.show_title draws this across a 320 px
	# viewport at 15 px with letter spacing, and a ten-digit seed on the end
	# runs off both sides of the screen. The seed is on screen for the whole
	# level in GeneratedGame's readout, and in the header comment below.
	var name := "%s %s" % [
		ADJECTIVES[rng.randi_range(0, ADJECTIVES.size() - 1)],
		NOUNS[rng.randi_range(0, NOUNS.size() - 1)],
	]

	return {
		"text": _render(canvas, beats, placed, name, display_seed, target, difficulty,
			full),
		"beats": beats,
	}


## Picks the run of segments. The opening and closing beats are plain terraces
## wide enough to hold the spawn and the exit door with runway around them.
static func _chain(rng: RandomNumberGenerator, target: int,
		difficulty: float, full: bool = false) -> Array[Dictionary]:
	var head := LevelGrammar.flat_terrace(0, 7)
	var beats: Array[Dictionary] = [head]
	var used := int(head["width"])
	var tail_width := 7
	var height := 0
	var recent := PackedStringArray(["terrace"])
	var family := ""
	var wires := 0
	if full:
		family = String(FAMILIES.keys()[rng.randi_range(0, FAMILIES.size() - 1)])
		wires = int(FAMILIES[family])
	var gates := 0

	while used + tail_width < target:
		# A level that opens on its hardest beat reads as a difficulty spike
		# rather than a level, so the requested difficulty ramps in across the
		# run — the opening terrace earns the ledge-grab wall later on.
		var progress := clampf(float(used) / float(target), 0.0, 1.0)
		var local := difficulty * (0.55 + 0.45 * progress)
		var id := _choose(rng, height, local, recent, full,
			family if wires > 0 else "")
		var spec := LevelGrammar.instantiate(id, height, local, rng)
		if spec.is_empty():
			spec = LevelGrammar.flat_terrace(height, 5)
		wires -= LevelGrammar.wires_of(spec)
		if String(spec["id"]) == "gatehouse":
			gates += 1
			spec["params"]["wire"] = gates
		beats.append(spec)
		used += int(spec["width"])
		height = int(spec["exit"])
		recent.append(String(spec["id"]))
		if recent.size() > 4:
			recent.remove_at(0)

	beats.append(LevelGrammar.flat_terrace(height, tail_width))
	return beats


## Weighted choice among the segments that fit here and are not harder than
## asked. Consumes exactly one draw so the rng stream does not depend on how
## many candidates were rejected.
static func _choose(rng: RandomNumberGenerator, height: int, difficulty: float,
		recent: PackedStringArray, full: bool = false, family: String = "") -> String:
	var ids := PackedStringArray()
	var weights := PackedFloat32Array()
	var total := 0.0
	var ceiling := LevelGrammar.MAX_HEIGHT

	for template: Dictionary in LevelGrammar.templates(full):
		var id := String(template["id"])
		if not LevelGrammar.fits(id, height):
			continue
		var intrinsic := float(template["difficulty"])
		if intrinsic > difficulty + DIFFICULTY_TOLERANCE:
			continue
		if FAMILIES.has(id) and id != family:
			continue

		var weight := maxf(0.08, 1.0 - absf(intrinsic - difficulty) * 2.0)
		# A terrace is the grammar's connective tissue and its only descent, so
		# it keeps a floor under its weight however hard the level is asked
		# to be — otherwise the chain ratchets up to MAX_HEIGHT and sticks.
		if id == "terrace":
			weight = maxf(weight, 0.45)
			if height >= ceiling - LevelGrammar.hop_rise():
				weight *= 2.5
		# Guard posts are the only beat that puts something to fight in the
		# level, so they keep a floor too rather than being squeezed out of
		# hard levels by the hazards clustered around that difficulty.
		if id == "guard_post":
			weight = maxf(weight, 0.25)
		# Something to find, however hard the ruin.
		if full and id == "relic_alcove":
			weight = maxf(weight, 0.35)
		if full and id == family:
			weight = maxf(weight, 0.5)
		# A level that never leaves the ground reads as a corridor, so the two
		# climbing beats are pushed hard while there is sky to climb into and
		# damped once the chain is running out of it.
		if int(template["ascent"]) > 0:
			if height <= LevelGrammar.hop_rise():
				weight *= 2.6
			elif height > ceiling / 2:
				weight *= 0.4
		# Spread the vocabulary: a beat used in the last few segments is much
		# less likely than one that has not appeared yet.
		var seen := 0
		for past: String in recent:
			if past == id:
				seen += 1
		weight *= pow(0.3, float(seen))

		ids.append(id)
		weights.append(weight)
		total += weight

	if ids.is_empty():
		return "terrace"

	var roll := rng.randf() * total
	for i: int in ids.size():
		roll -= weights[i]
		if roll <= 0.0:
			return ids[i]
	return ids[ids.size() - 1]


## --- entities --------------------------------------------------------------

## Writes the spawn, the exit door and the entity marks into the canvas. Only
## cells that are already empty are ever written, so an entity can never punch
## a hole in the geometry the verifier just measured.
static func _place_entities(canvas: LevelGrammar.Canvas, beats: Array[Dictionary],
		marks: Array[Dictionary], rng: RandomNumberGenerator,
		difficulty: float, full: bool = false) -> Dictionary:
	var head: Dictionary = beats[0]
	var tail: Dictionary = beats[beats.size() - 1]

	var spawn := Vector2i(int(head["x"]) + 2, LevelGrammar.stand_row(int(head["entry"])))
	var exit := Vector2i(
		int(tail["x"]) + int(tail["width"]) - 3,
		LevelGrammar.stand_row(int(tail["exit"]))
	)

	var taken := {spawn: true, exit: true}
	canvas.set_cell(spawn.x, spawn.y, LevelGrammar.SPAWN)
	canvas.set_cell(exit.x, exit.y, LevelGrammar.EXIT)

	# Budgets scale with how long and how hard the level was asked to be.
	var columns := canvas.cols
	var relic_budget := 1 + int(round(difficulty * 2.0)) + columns / 70
	var guard_budget := int(round(difficulty * 3.0)) + columns / 60
	var torch_budget := 2 + columns / 14

	var counts := {"relic": 0, "patrol": 0, "torch": 0, "bastion": 0, "caracal": 0}
	var budgets := {"relic": relic_budget, "patrol": guard_budget, "torch": torch_budget,
		"bastion": guard_budget, "caracal": guard_budget}
	var placed: Array[Dictionary] = []

	for mark: Dictionary in marks:
		var kind := String(mark["kind"])
		var cell: Vector2i = mark["cell"]
		if taken.has(cell) or counts[kind] >= budgets[kind]:
			continue
		if canvas.get_cell(cell.x, cell.y) != LevelGrammar.EMPTY:
			continue
		# Guards are thinned out at low difficulty; relics and torches are
		# dressing the grammar already decided to offer.
		var posted := 0.7 + 0.3 * difficulty if full else 0.35 + 0.65 * difficulty
		if kind == "patrol" and rng.randf() > posted:
			continue
		taken[cell] = true
		counts[kind] = int(counts[kind]) + 1
		canvas.set_cell(cell.x, cell.y, _glyph_for(kind))
		placed.append(mark)

	# A level with no relic at all has no optional objective, so backfill one
	# onto a surface somewhere in the middle of the run.
	if int(counts["relic"]) == 0:
		var surfaces := _surface_cells(canvas, _tower_columns(beats))
		if not surfaces.is_empty():
			var start := surfaces.size() / 3
			for i: int in surfaces.size():
				var cell: Vector2i = surfaces[(start + i) % surfaces.size()]
				if taken.has(cell):
					continue
				taken[cell] = true
				counts["relic"] = 1
				canvas.set_cell(cell.x, cell.y, LevelGrammar.RELIC)
				placed.append({"kind": "relic", "cell": cell})
				break

	return {"spawn": spawn, "exit": exit, "entities": placed, "counts": counts}


## --- secrets ---------------------------------------------------------------
##
## Roughly one ruin in three or four hides a secret room. The place for it is
## one the grammar already makes: a terrace that steps down by three or more
## leaves a sheer face over the lower floor, solid all the way back under the
## terrace it fell from. The room is carved into that solid at the lower floor's
## height, with its doorway in the face.
##
## That spot is chosen because it is behind the player. Walking off the upper
## terrace, nobody turns to press into the wall they just dropped past — the
## way on is ahead — so the doorway is found by someone who looked back and
## saw the bricked-up arch, not by someone running for the exit. And because
## the ground under a terrace is solid to the bedrock, a room cut into it has
## stone on every side by construction.
##
## The pass draws from its own rng, seeded off the attempt's stream: a level
## without a secret is byte for byte the level it was before secrets existed,
## so every seed in docs/level-generation.md still builds what it describes.
## Placement is checked against the canvas cell by cell rather than trusted
## from the beat's numbers, and LevelReachability.audit_secrets() has the last
## word in build().

## Chance that a ruin with somewhere to put a secret gets one.
const SECRET_CHANCE := 0.8
## Interior columns behind the doorway, at most. Two is the least that holds a
## relic with the character beside it.
const SECRET_ROOM := 3
## How far the face must drop: the room is two rows tall and needs a row of
## ceiling under the terrace it is cut beneath.
const SECRET_DROP := 3


## Carves at most one secret into `canvas`. Returns how many it carved.
static func _place_secret(canvas: LevelGrammar.Canvas, beats: Array[Dictionary],
		placed: Dictionary, stream_seed: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([stream_seed, "secret"])
	var spots: Array[Dictionary] = []
	for spec: Dictionary in beats:
		var spot := _secret_spot(canvas, spec)
		if not spot.is_empty():
			spots.append(spot)
	if spots.is_empty() or rng.randf() > SECRET_CHANCE:
		return 0
	var spot: Dictionary = spots[rng.randi_range(0, spots.size() - 1)]
	var seal := LevelGrammar.SEAL_FALSE if rng.randf() < 0.5 else LevelGrammar.SEAL_CRACKED
	var face: int = spot["face"]
	var floor_row: int = spot["row"]
	var width: int = spot["width"]
	for y: int in [floor_row - 1, floor_row]:
		canvas.set_cell(face, y, seal)
		for x: int in range(face - width, face):
			canvas.set_cell(x, y, LevelGrammar.BACKDROP)
	var prize := Vector2i(face - width, floor_row)
	canvas.set_cell(prize.x, prize.y, LevelGrammar.RELIC)
	(placed["entities"] as Array).append({"kind": "relic", "cell": prize})
	var counts: Dictionary = placed["counts"]
	counts["relic"] = int(counts["relic"]) + 1
	return 1


## Where a secret could go in this beat, or `{}`: `{face, row, width}`, with
## `face` the doorway's column and `row` the room's floor-level row.
static func _secret_spot(canvas: LevelGrammar.Canvas, spec: Dictionary) -> Dictionary:
	if String(spec["id"]) != "terrace":
		return {}
	var entry: int = spec["entry"]
	var exit: int = spec["exit"]
	if entry - exit < SECRET_DROP:
		return {}
	var x0: int = spec["x"]
	var width: int = spec["width"]
	var tail: int = clampi(int(spec["params"]["tail"]), 1, width - 1)
	var face := x0 + width - tail - 1
	var row := LevelGrammar.stand_row(exit)
	var room := mini(SECRET_ROOM, face - x0)
	if room < 2:
		return {}
	# Carved only out of solid: the doorway, the room, a wall behind it, a
	# floor under it and a ceiling over it.
	for y: int in range(row - 2, row + 2):
		for x: int in range(face - room - 1, face + 1):
			if canvas.get_cell(x, y) != LevelGrammar.SOLID:
				return {}
	# And a floor in front of the doorway to stand on, with headroom.
	if canvas.get_cell(face + 1, row) != LevelGrammar.EMPTY \
			or canvas.get_cell(face + 1, row - 1) != LevelGrammar.EMPTY \
			or canvas.get_cell(face + 1, row + 1) != LevelGrammar.SOLID:
		return {}
	return {"face": face, "row": row, "width": room}


static func _glyph_for(kind: String) -> String:
	match kind:
		"relic":
			return LevelGrammar.RELIC
		"patrol":
			return LevelGrammar.PATROL
		"torch":
			return LevelGrammar.TORCH
		"bastion":
			return LevelGrammar.BASTION
		"caracal":
			return LevelGrammar.CARACAL
		_:
			return LevelGrammar.EMPTY


## The columns under a gate's wall, whose top nobody can get to.
static func _tower_columns(beats: Array[Dictionary]) -> Dictionary:
	var out := {}
	for spec: Dictionary in beats:
		if String(spec["id"]) == "gatehouse":
			var params: Dictionary = spec["params"]
			var from := int(spec["x"]) + int(params["left"]) + LevelGrammar.PEDESTAL \
				+ int(params["run"])
			for i: int in LevelGrammar.GATE_DEPTH:
				out[from + i] = true
	return out


## Every cell a character could stand in on top of the terrain's skyline, but
## for the columns in `closed`.
static func _surface_cells(canvas: LevelGrammar.Canvas, closed: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x: int in canvas.cols:
		if closed.has(x):
			continue
		for y: int in canvas.rows:
			var glyph := canvas.get_cell(x, y)
			if glyph != LevelGrammar.SOLID and glyph != LevelGrammar.PLATFORM:
				continue
			if y > 0 and canvas.get_cell(x, y - 1) == LevelGrammar.EMPTY:
				out.append(Vector2i(x, y - 1))
			break
	return out


## --- rendering -------------------------------------------------------------

## Writes the level out the way a person would have: a titled header, the
## legend, the derived grammar it was built against, and a beat sheet — so a
## generated level reviews and hand-edits exactly like levels/level_01.txt.
static func _render(canvas: LevelGrammar.Canvas, beats: Array[Dictionary],
		placed: Dictionary, name: String, seed_value: int, length: int,
		difficulty: float, full: bool = false) -> String:
	var lines := PackedStringArray()
	lines.append("; " + name)
	lines.append(";")
	lines.append("; Seed %d, length %d, difficulty %.2f." % [seed_value, length, difficulty])
	lines.append("; Generated by scripts/levels/generator.gd — regenerate with:")
	lines.append(";   godot --headless --script tools/generate_level.gd --"
		+ " --seed %d --length %d --difficulty %.2f" % [seed_value, length, difficulty]
		+ (" --full" if full else ""))
	lines.append(";")
	lines.append("; Legend (see scripts/world/tiles.gd):")
	lines.append(";   #  solid        =  one-way platform    H  ladder")
	lines.append(";   ^  spikes       ~  water               :  background niche")
	lines.append(";   @  spawn        *  relic               D  exit door")
	lines.append(";   t  torch        p  patrol guard        space/. empty")
	lines.append(";   %  false wall   &  cracked wall        (seals of a secret room)")
	if full:
		lines.append(";   j  caracal      w  bastion             ,  crumbling stone")
		lines.append(";   o  plate        !  gate                1-9  a mason's mark: its wire")
	if placed.has("goose"):
		lines.append(";   d  a plain door Z  what is behind it")
	lines.append(";")
	lines.append("; Vertical spacing comes out of scripts/core/tuning.gd:")
	lines.append(";   %d-tile rise -> plain hop" % LevelGrammar.hop_rise())
	lines.append(";   %d-tile rise -> needs a one-way platform step" % LevelGrammar.step_rise())
	lines.append(";   %d-tile rise -> needs a ledge grab" % LevelGrammar.grab_rise())
	lines.append(";   %d-tile gap  -> the widest a running jump crosses"
		% LevelGrammar.max_gap_tiles())
	lines.append(";")
	var counts: Dictionary = placed["counts"]
	lines.append("; %d columns, %d beats, relics %d, guards %d, secrets %d, difficulty %.2f."
		% [canvas.cols, beats.size(), int(counts["relic"]), int(counts["patrol"]),
			int(placed.get("secrets", 0)), difficulty])
	lines.append("; Verified solvable by scripts/levels/reachability.gd before it")
	lines.append("; was written out — spawn to exit over walks, jumps, falls, ledge")
	lines.append("; grabs, ladders and drop-throughs.")
	lines.append(";")
	lines.append("; Beat sheet, left to right:")
	for i: int in beats.size():
		var spec: Dictionary = beats[i]
		lines.append(";   %2d. %-15s cols %3d-%-3d  height %d -> %d" % [
			i + 1,
			String(spec["id"]),
			int(spec["x"]),
			int(spec["x"]) + int(spec["width"]) - 1,
			int(spec["entry"]),
			int(spec["exit"]),
		])

	for spec: Dictionary in beats:
		if String(spec["id"]) != "gatehouse":
			continue
		var hold := float(spec["params"]["hold"])
		lines.append(";! channel %d %s" % [int(spec["params"]["wire"]),
			"hold %.1f" % hold if hold > 0.0 else "latch"])

	for line: String in canvas.to_lines():
		lines.append(line)
	return "\n".join(lines) + "\n"
