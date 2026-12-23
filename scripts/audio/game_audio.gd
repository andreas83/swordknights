class_name GameAudio
extends RefCounted
## The compile-time-resolvable front door to the AudioDirector autoload.
##
## Calling an autoload by its name — `AudioDirector.play(...)` — does not
## compile under `godot --headless --script ...`. Autoload names live in the
## editor/runtime global scope but not in the compiler's when a bare script is
## the main loop, which is exactly how every standalone test runs.
##
## The failure is nasty rather than loud: the script that calls it fails to
## compile, a scene instantiated from it comes up *without its script*, and a
## test then measures nothing while reporting success. That is how
## character_traversal_test spent a day claiming to drive the character
## through the feel lab without ever loading it.
##
## A class_name is in global scope everywhere, so gameplay code calls this and
## the autoload stays an implementation detail.

const NODE_NAME := ^"AudioDirector"

## What honks while `honks` is set: every sound of somebody being hit.
const BLOWS: Array[StringName] = [
	&"sword_hit", &"guard_hit", &"hurt", &"die", &"kill", &"bonk", &"clash",
]

static var _director: Node
## Said to the title screen, and until it is said again (TitleWord).
static var honks := false


## Play a one-shot voice. Silently does nothing when the autoload is absent —
## a headless test has no mixer and should not have to care.
static func cue(voice: StringName, options: Dictionary = {}) -> void:
	var director := _resolve()
	if director != null:
		director.play(voiced(voice), options)


## The voice that is really played for `voice`.
static func voiced(voice: StringName) -> StringName:
	return &"honk" if honks and BLOWS.has(voice) else voice


## Put the music in a Mix mood while `claimant` is in the tree (a duel's
## fighters claim Mix.MOOD_DUEL). Nothing without a director.
static func set_mood(mood: StringName, claimant: Node = null) -> void:
	var director := _resolve()
	if director != null and director.has_method(&"set_mood"):
		director.set_mood(mood, claimant)


## Play a world's own score (WorldScore) while `claimant` is in the tree.
static func set_score(score: StringName, claimant: Node) -> void:
	var director := _resolve()
	if director != null and director.has_method(&"set_score"):
		director.set_score(score, claimant)


## Flip the persisted mute. The director saves its own settings.
static func toggle_mute() -> void:
	var director := _resolve()
	if director != null:
		director.toggle_mute()


## True when the game is muted. False with no director: a headless test is
## silent, but it is not *muted*, and a mute icon should not claim otherwise.
static func is_muted() -> bool:
	var director := _resolve()
	return director != null and director.settings.muted


static func available() -> bool:
	return _resolve() != null


static func _resolve() -> Node:
	if _director != null and is_instance_valid(_director):
		return _director
	var loop := Engine.get_main_loop() as SceneTree
	if loop == null:
		return null
	_director = loop.root.get_node_or_null(NODE_NAME)
	return _director
