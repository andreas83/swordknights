extends SceneTree
## Renders one posed moment of a duel, in its real place, for the public page.
##
## The page explains the duel with three close-ups -- the same height, the wrong
## height, and stepping into a height in time -- and opens on two people about
## to find out. A running match reaches those moments, but never on request and
## rarely side by side, and the attract demo's kills are scripted without a
## thrust. So this loads the real match scene, stops its simulation, and sets
## the two fighters by hand the way tests/fighter_poses.gd does: FighterArt
## draws from state, frame, stance and velocity, and from nothing else.
##
##     xvfb-run -a godot --path . --fixed-fps 60 --rendering-driver opengl3 \
##       --resolution 1920x1080 --script tools/duel_stills.gd -- --demo \
##       --moment clash --theme city_night --out /tmp/clash.png [--x 1362]
##
## --demo keeps the wardrobe of whoever runs this out of the picture. --x is the
## middle between the two, in world pixels along the strip. The default is the
## one stretch of open floor in the middle zone that is lit under both of them.

const SCENE := "res://scenes/duel_match.tscn"
## The scene script has no class_name; this is its type.
const MatchScene := preload("res://scripts/duel/match_scene.gd")
const SETTLE_FRAMES := 40
## Long enough for a spark to open, short enough that it has not burned out.
const SPARK_FRAMES := 3

const HIGH := DuelTuning.Stance.HIGH
const MID := DuelTuning.Stance.MID
const LOW := DuelTuning.Stance.LOW

## moment -> how far apart their feet are, then crimson, then teal. "spark" is
## where blades meet, from the middle between them.
const MOMENTS := {
	"guard": {"apart": 42.0, "a": {"stance": LOW}, "b": {"stance": HIGH}},
	"clash": {
		"apart": 38.0,
		"a": {"stance": MID, "state": Fighter.State.THRUSTING, "frame": 2},
		"b": {"stance": MID, "state": Fighter.State.THRUSTING, "frame": 2},
		"spark": Vector2(0.0, -13.0),
	},
	"kill": {
		"apart": 23.0,
		"a": {"stance": HIGH, "state": Fighter.State.THRUSTING, "frame": 2},
		"b": {"stance": LOW},
	},
	"disarm": {
		"apart": 36.0,
		"a": {"state": Fighter.State.DISARMED, "frame": 4, "loose": Vector2(3.0, -31.0)},
		"b": {"stance": HIGH},
		"spark": Vector2(2.0, -18.0),
	},
}

var _out := "duel_still.png"
var _moment := "guard"
var _theme := ""
var _x := 1362.0
var _frames := 0
var _scene: MatchScene


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i: int in args.size() - 1:
		match args[i]:
			"--out":
				_out = args[i + 1]
			"--moment":
				_moment = args[i + 1]
			"--theme":
				_theme = args[i + 1]
			"--x":
				_x = args[i + 1].to_float()
	if not MOMENTS.has(_moment):
		push_error("duel_stills: no moment %s, only %s" % [_moment, MOMENTS.keys()])
		quit(1)
		return
	if _theme != "" and not GameTheme.use(StringName(_theme)):
		push_error("duel_stills: no theme %s" % _theme)
		quit(1)
		return
	_scene = (load(SCENE) as PackedScene).instantiate() as MatchScene
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	if _scene == null:
		return false
	_frames += 1
	if _frames == 2:
		_pose()
	if _frames == SETTLE_FRAMES - SPARK_FRAMES:
		_spark()
	if _frames < SETTLE_FRAMES:
		return false
	var image := root.get_texture().get_image()
	var err := image.save_png(_out)
	print("duel_stills: %s at %s, %s" % [_moment, _middle(), error_string(err)])
	quit(0 if err == OK else 1)
	return true


## On the floor at --x, wherever the strip has it.
func _middle() -> Vector2:
	var strip: ZoneStrip = _scene.strip
	return Vector2(_x, strip.ground_row(floori(_x / ZoneStrip.TILE)) * ZoneStrip.TILE)


func _pose() -> void:
	_scene.set_physics_process(false)
	(_scene.get_node(^"HudLayer") as CanvasLayer).visible = false
	var strip: ZoneStrip = _scene.strip
	var zone := clampi(floori(_x / strip.zone_width()), 0, strip.zone_count() - 1)
	_scene.fight.scroll = strip.zone_left(zone)
	_scene.fight.zone_index = zone
	var moment: Dictionary = MOMENTS[_moment]
	var half := Vector2(float(moment["apart"]) * 0.5, 0.0)
	_place(0, _middle() - half, moment["a"])
	_place(1, _middle() + half, moment["b"])


func _place(slot: int, feet: Vector2, pose: Dictionary) -> void:
	var fighter := _scene.fight.seats[slot].node as Fighter
	fighter.respawn_at(feet, 1 if slot == 0 else -1)
	fighter.grounded = true
	fighter.state = pose.get("state", Fighter.State.IDLE)
	fighter.state_frame = int(pose.get("frame", 1))
	fighter.stance = int(pose.get("stance", MID))
	if pose.has("loose"):
		fighter.blade.drop(feet + (pose["loose"] as Vector2), MID, -1, fighter.tuning)
		fighter.blade.position = feet + (pose["loose"] as Vector2)


func _spark() -> void:
	var moment: Dictionary = MOMENTS[_moment]
	if moment.has("spark"):
		var fighter := _scene.fight.seats[0].node as Fighter
		fighter.clashed.emit(_middle() + (moment["spark"] as Vector2))
