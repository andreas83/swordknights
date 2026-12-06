extends Node
## Entry point. Kept deliberately thin: it exists so that the first scene the
## engine loads is one we control, which is where platform setup (screen
## wake-lock, audio bus warm-up, save loading) belongs.

const MENU_SCENE := "res://scenes/menu.tscn"
const FALLBACK_SCENE := "res://scenes/game.tscn"


func _ready() -> void:
	# The assists are a save, so they load here and only here: anything that
	# never boots the game -- a test, the trace tool -- plays unassisted.
	Assist.load_saved()
	# A theme is set here, before the first scene is built: the only time the
	# palette allows it (GameTheme.use()). Until the menu has a row for it
	# (docs/roadmap.md, phase 1) it is asked for on the command line:
	#     godot --path . -- --theme city_night
	_use_the_theme_asked_for()
	# Deferred: the tree is still building children while _ready runs, and
	# swapping the scene from inside it is not allowed.
	_go.call_deferred()


func _use_the_theme_asked_for() -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--theme")
	if at >= 0 and at + 1 < args.size():
		GameTheme.use(StringName(args[at + 1]))


func _go() -> void:
	if ResourceLoader.exists(MENU_SCENE):
		get_tree().change_scene_to_file(MENU_SCENE)
	elif ResourceLoader.exists(FALLBACK_SCENE):
		get_tree().change_scene_to_file(FALLBACK_SCENE)
	else:
		push_error("no playable scene found")
