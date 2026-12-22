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
	# How much blood, for the same reason. No answer yet, and the title screen
	# asks before it is a title screen (scripts/ui/gore_note.gd).
	Gore.load_saved()
	# And how much of it they are old enough for, which the title asks first.
	PlayerAge.load_saved()
	# A theme is set here, before the first scene is built: the only time the
	# palette allows it (GameTheme.use()). The player's choice (SETTINGS,
	# THEME; City Night until there is one) is a save and loads here for the reason the assists do; the
	# command line outranks it, for a look at a theme without choosing it:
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
		return
	var saved := GameTheme.saved_choice()
	if saved != GameTheme.current:
		GameTheme.use(saved)


func _go() -> void:
	if ResourceLoader.exists(MENU_SCENE):
		get_tree().change_scene_to_file(MENU_SCENE)
	elif ResourceLoader.exists(FALLBACK_SCENE):
		get_tree().change_scene_to_file(FALLBACK_SCENE)
	else:
		push_error("no playable scene found")
