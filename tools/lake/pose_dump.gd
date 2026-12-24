extends SceneTree
## Writes down where every joint is in the poses the Lake's figures are rendered in.
##
##     godot --headless --path . --script tools/lake/pose_dump.gd -- --out /tmp/poses.json
##
## The game poses a figure as a rig of a dozen points (PlayerArt, PatrolArt). The Lake
## shows photographs of a figure instead, so each photograph has to be taken of a body
## standing exactly as that rig stands: this walks both arts through the moments below,
## in the order they are filmed -- the cloth is simulated through them, so neighbours
## should be moments that follow each other -- and saves the rig. tools/lake/film.py poses
## the bodies from it, and LakeFrames picks a photograph by the same points.
##
## A flip is taken out (`spin`): the game turns the photograph instead. A pirouette (`yaw`)
## is written down apart from the rig, because the body is really turned for it.

## Shares of a stroke at which it is filmed: close together while the blade is moving.
## Past 1 he is on his way back to his guard.
const STROKE_AT: Array[float] = [
	0.0, 0.1, 0.2, 0.26, 0.32, 0.38, 0.44, 0.5, 0.58, 0.7, 0.85, 1.0, 1.25, 1.5]
const TURN_AT: Array[float] = [
	0.0, 0.06, 0.12, 0.18, 0.23, 0.27, 0.31, 0.35, 0.39, 0.43, 0.48, 0.58, 0.7, 1.0, 1.25, 1.5]
## Two moves he goes from one to the other of, and is filmed between.
const BETWEEN: Array[Array] = [
	[Player.State.IDLE, Player.State.JUMP], [Player.State.JUMP, Player.State.FALL],
	[Player.State.FALL, Player.State.LAND], [Player.State.LAND, Player.State.IDLE],
	[Player.State.IDLE, Player.State.CROUCH],
]

const FIELDS: Array[StringName] = [&"_hip", &"_waist", &"_chest", &"_shoulder", &"_head",
	&"_hand_front", &"_hand_back", &"_foot_front", &"_foot_back", &"_knee_front",
	&"_knee_back"]
const GUARD_FIELDS: Array[StringName] = [&"_hip", &"_belt", &"_chest", &"_shoulder", &"_head",
	&"_hand_front", &"_hand_back", &"_foot_front", &"_foot_back", &"_knee_front",
	&"_knee_back"]

var _out := "/tmp/poses.json"
var _frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i: int in args.size() - 1:
		if args[i] == "--out":
			_out = args[i + 1]


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 3:
		return false
	var file := FileAccess.open(_out, FileAccess.WRITE)
	if file == null:
		push_error("cannot write %s" % _out)
		quit(1)
		return true
	file.store_string(JSON.stringify({"red": _prince(), "blue": _guard()}, " "))
	quit()
	return true


## state, moments, velocity
func _prince_clips() -> Array[Array]:
	var run := Vector2(Tuning.RUN_SPEED, 0.0)
	return [
		["idle", Player.State.IDLE, [0.0], Vector2.ZERO],
		["turn", Player.State.TURN, [0.03, 0.08], run],
		["crouch", Player.State.CROUCH, [0.3], Vector2.ZERO],
		["crawl", Player.State.CRAWL, _cycle(9.0, 6), Vector2(20.0, 0.0)],
		["jump", Player.State.JUMP, [0.1], Vector2(60.0, -200.0)],
		["fall", Player.State.FALL, [0.2], Vector2(60.0, 200.0)],
		["land", Player.State.LAND, [0.03], Vector2.ZERO],
		["hang", Player.State.HANG, [0.2], Vector2.ZERO],
		["mantle", Player.State.CLIMB_UP, _span(Tuning.CLIMB_UP_TIME, 5), Vector2.ZERO],
		["ladder", Player.State.LADDER, _cycle(8.0, 4), Vector2.ZERO],
		["parry", Player.State.PARRY, [0.02, 0.1], Vector2.ZERO],
		["backstep", Player.State.BACKSTEP, _span(Tuning.BACKSTEP_TIME, 5), Vector2(-80.0, 0.0)],
		["plunge", Player.State.PLUNGE, [0.1], Vector2(0.0, 260.0)],
		["plungeland", Player.State.PLUNGE_LAND, _span(Tuning.PLUNGE_RECOVER, 3), Vector2.ZERO],
		["roll", Player.State.ROLL, _span(Tuning.ROLL_TUCK + Tuning.ROLL_RECOVER, 7), run],
		["kick", Player.State.DIVE_KICK, [0.35], Vector2(120.0, 200.0)],
		["kickland", Player.State.KICK_LAND, _span(Tuning.DIVE_KICK_RECOVER, 3), Vector2.ZERO],
		["throw", Player.State.THROW, _span(Tuning.THROW_TIME, 4), Vector2.ZERO],
		["sweep", Player.State.SWEEP, _span(Tuning.SWEEP_TIME, 4), Vector2.ZERO],
		["pickup", Player.State.PICKUP, _span(Tuning.PICKUP_TIME, 4), Vector2.ZERO],
		["hurt", Player.State.HURT, [0.05, 0.25], Vector2(-60.0, -40.0)],
		["dead", Player.State.DEAD, [0.05, 0.13, 0.2, 0.28, 0.36, 0.5], Vector2.ZERO],
		["fallen", Player.State.DEAD, [0.02, 0.08, 0.13, 0.25], Vector2.ZERO],
	]


func _guard_clips() -> Array[Array]:
	return [
		["look", Patrol.State.LOOK, [0.1, Patrol.LOOK_TIME * 0.9]],
		["windup", Patrol.State.WINDUP, _span(0.5, 8)],
		["strike", Patrol.State.STRIKE, _span(Patrol.STRIKE_TIME, 9)],
		["recover", Patrol.State.RECOVER, _span(Patrol.RECOVER_TIME, 10)],
		["stagger", Patrol.State.STAGGER, [0.02, 0.08, 0.16, 0.25, 0.37, 0.5]],
		["prod", Patrol.State.PROD, [0.2, Patrol.PROD_AT[0]]],
		["dying", Patrol.State.DYING, _span(Patrol.DEATH_TIME, 18)],
	]


static func _cycle(rate: float, many: int) -> Array[float]:
	var out: Array[float] = []
	for i: int in many:
		out.append(TAU / rate * (1.0 + float(i) / float(many)))
	return out


static func _span(length: float, many: int) -> Array[float]:
	var out: Array[float] = []
	for i: int in many:
		out.append(length * float(i) / float(many - 1))
	return out


func _prince() -> Array[Dictionary]:
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as Player
	root.add_child(player)
	player.set_physics_process(false)
	var art := player.get_node(^"PlayerArt") as PlayerArt
	art.set_process(false)
	art.idle_art = null
	var out: Array[Dictionary] = []
	for clip: Array in _prince_clips():
		for t: float in clip[2]:
			var pinned := {"name": clip[0], "state": clip[1], "velocity": clip[3], "impact": 200.0,
				"fell": clip[0] == "fallen"}
			if clip[0] in ["dead", "fallen"]:
				pinned["health"] = 0
			PoseCatalogue.pin_player(player, pinned, Vector2.ZERO, t)
			out.append(_posed(art, clip, t, art._posture()))
	for kind: StrokePoses.Kind in StrokePoses.KEYS:
		var called := "stroke_%s" % String(StrokePoses.Kind.find_key(kind)).to_lower()
		for share: float in TURN_AT if kind == StrokePoses.Kind.TURN else STROKE_AT:
			var t := share * Tuning.ATTACK_TIME
			out.append(_posed(art, [called], t, art._pose(StrokePoses.at(kind, t))))
	# On his feet with the sword still up: standing, walking and running.
	player.state = Player.State.IDLE
	out.append(_posed(art, ["guard"], 0.0, art._pose(StrokePoses.GUARD)))
	for share: float in [3.25, 3.5, 3.75]:
		out.append(_posed(art, ["lowering"], share, art._pose(StrokePoses.over(art._idle(),
			StrokePoses.Kind.CUT, share * Tuning.ATTACK_TIME, true))))
	for pair: Array in BETWEEN:
		var ends: Array[Dictionary] = []
		for state: Player.State in pair:
			player.state = state
			player.state_time = 0.1
			ends.append(art._state_pose())
		for w: float in [0.33, 0.67]:
			out.append(_posed(art, ["between"], w, PoseBlend.eased(ends[0], ends[1], w, true)))
	player.velocity.x = Tuning.RUN_SPEED
	out.append_array(_steps(art, "walk", LakeGait.Kind.WALK, 24, art._walk(0.0), true))
	out.append_array(_steps(art, "run", LakeGait.Kind.RUN, 30, art._run(0.0), true))
	out.append_array(_steps(art, "guard_walk", LakeGait.Kind.WALK, 14, _in_guard(art._walk(0.0)),
		false))
	out.append_array(_steps(art, "guard_run", LakeGait.Kind.RUN, 20, _in_guard(art._run(0.0)),
		false))
	# The way into three moves that are over before their one pose is reached.
	for clip: Array in [["kick_in", Player.State.DIVE_KICK, [0.0, 0.07, 0.14, 0.22]],
			["parry_in", Player.State.PARRY, [0.04, 0.07]],
			["throw_in", Player.State.THROW, [0.03, 0.06]]]:
		for t: float in clip[2]:
			player.velocity = Vector2(120.0, 200.0)
			player.state = clip[1]
			player.state_time = t
			out.append(_posed(art, clip, t, art._posture()))
	return out


## Once round a step (LakeGait), and what only the camera needs to know of it: how far the
## toes point down.
func _steps(art: Node2D, called: String, kind: LakeGait.Kind, many: int, pose: Dictionary,
		arms: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in many:
		var at := float(i) / float(many)
		art.call(&"_rig", pose)
		LakeGait.put(art, 1.0, kind, at, 1.0, arms)
		var row := _row(art, GUARD_FIELDS if art is PatrolArt else FIELDS, [called], at, pose)
		row["pitch_front"] = LakeGait.pitch(kind, at)
		row["pitch_back"] = LakeGait.pitch(kind, fposmod(at + 0.5, 1.0))
		row["yaw"] = 0.0
		out.append(row)
	return out


func _in_guard(legs: Dictionary) -> Dictionary:
	var out := legs.duplicate()
	for field: String in StrokePoses.ARMS:
		out[field] = StrokePoses.GUARD[field]
	return out


func _posed(art: PlayerArt, clip: Array, t: float, pose: Dictionary) -> Dictionary:
	var yaw := float(pose["yaw"])
	pose["spin"] = 0.0
	pose["yaw"] = 0.0
	art._rig(pose)
	var row := _row(art, FIELDS, clip, t, pose)
	row["yaw"] = yaw
	return row


func _guard() -> Array[Dictionary]:
	var guard := Patrol.new()
	guard.set_physics_process(false)
	root.add_child(guard)
	guard.facing = 1
	var art := PatrolArt.new()
	guard.add_child(art)
	art.set_process(false)
	guard.state = Patrol.State.WALK
	var out := _steps(art, "walk", LakeGait.Kind.MARCH, 16, art._walk(0.0), true)
	for clip: Array in _guard_clips():
		guard.state = clip[1]
		for t: float in clip[2]:
			guard.state_time = t
			var pose := art._posture()
			art._rig(pose)
			out.append(_row(art, GUARD_FIELDS, clip, t, pose))
	return out


func _row(art: Node2D, fields: Array[StringName], clip: Array, t: float,
		pose: Dictionary) -> Dictionary:
	var row := {"clip": clip[0], "t": t}
	for field: StringName in fields:
		var at: Vector2 = art.get(field)
		row[String(field).trim_prefix("_").replace("belt", "waist")] = [at.x, at.y]
	var blade := float(pose["blade"])
	row["blade"] = 9.0 if is_inf(blade) else blade
	row["tilt"] = float(pose["tilt"])
	row["face"] = 1.0
	if pose.get("yaw", 0.0) == 0.0:
		row["face"] = float(pose.get("face", pose.get("look", 1.0)))
	return row
