class_name CreditsPage
extends Control
## Who made the game, and what it was made with.
##
## A page of the title screen like the settings, over the same city, rather than
## a scene: there is nothing to load and nothing to play. It is also where two
## obligations are kept -- the engine's licence asks to be named, and the game's
## own (GPL) asks that whoever has the program can find its source -- so a line
## taken out of here is not only a courtesy taken out.
##
## The maker's name is the one line that does something: JUMP, or a tap on it,
## hands the address to the browser. Everything else is read.
##
## Under the makers stands a long thank-you, so the list rolls, as at the end of a film: it
## waits until the makers are read, goes up slowly and stays on its last line. Up and down
## roll it by hand, and it goes on from there. Who is thanked has given the game something
## one can point at: an example, a tool, a tree in the picture.

signal closed()

const SITE := "https://www.moving-bytes.at"
## From the heading's cap line to the first role.
const LIST_DROP := 25.0
## From a role to its name, and from a name to the next role.
const NAME_DROP := 8.0
const ENTRY_HEIGHT := 25.0
## Above and below the maker's two lines, so a thumb finds them.
const TAP_AIR := 5.0

## Top to bottom: what for, and who. The first is the maker's (SITE);
## the last is a short one, because the thumb buttons reach in beside it.
const ENTRIES: Array[Dictionary] = [
	{"role": "A GAME BY", "name": "MOVING-BYTES.AT"},
	{"role": "MADE WITH", "name": "CLAUDE BY ANTHROPIC"},
	{"role": "FIRST PROTOTYPE", "name": "ANDREAS"},
	{"role": "FREE SOFTWARE, GPL-3.0", "name": "GITHUB.COM/ANDREAS83/SWORDKNIGHTS",
		"small": true},
	{"role": "GODOT ENGINE", "name": "GODOTENGINE.ORG/LICENSE", "small": true},
]

const THANKS: Array[Dictionary] = [
	{"role": "FOR THE LEAP, AND THE LEDGE", "name": "JORDAN MECHNER"},
	{"role": "", "name": "PRINCE OF PERSIA", "small": true},
	{"role": "FOR THE DUEL", "name": "MESSHOF"},
	{"role": "", "name": "NIDHOGG", "small": true},
	{"role": "FOR INK, AND EMPTY PAPER", "name": "THE PAINTERS OF CHINA"},
	{"role": "FOR DOTS, PANELS AND GUTTERS", "name": "EVERYBODY WHO DREW COMICS"},
	{"role": "FOR THE ENGINE", "name": "ALL WHO BUILD GODOT"},
	{"role": "FOR FIRS, ROCKS AND A WINTER SKY", "name": "POLY HAVEN"},
	{"role": "FOR THE MONK AND THE KNIGHT", "name": "THE MAKEHUMAN COMMUNITY"},
	{"role": "FOR THE LIGHT ON THE LAKE", "name": "ALL WHO BUILD BLENDER"},
	{"role": "FOR FINDING OUR MISTAKES", "name": "GUT, BY BUTCH WESLEY"},
	{"role": "AND FOR THE UNTIDY ONES", "name": "THE GODOT GDSCRIPT TOOLKIT"},
	{"role": "FOR THE VERY FIRST JUMP", "name": "PYTHON AND PYGAME"},
	{"role": "FOR GIVING IT ALL AWAY", "name": "EVERYBODY IN FREE SOFTWARE"},
	{"role": "FOR COMING ALONG", "name": "GERALD"},
	{"role": "FOR SAYING WHAT IS WRONG WITH IT", "name": "WHOEVER WRITES TO US"},
	{"role": "AND MOST OF ALL, FOR PLAYING", "name": "YOU"},
]

## Between the makers and the thanks, and what the word itself takes.
const CHAPTER_GAP := 16.0
const CHAPTER_HEIGHT := 28.0
## A name that belongs to the one above it has no role, and stands closer.
const SECOND_HEIGHT := 12.0
## Seconds before it rolls, and again after a hand was on it; units a second by itself and by
## hand.
const REST := 3.0
const PACE := 9.0
const HAND := 70.0

## Test seam: what is handed SITE. The browser, by default.
var opener := Callable(OS, "shell_open")

## How far the list has gone up.
var rolled := 0.0

var _rest := REST
var _roll: Control
var _site_rect := Rect2()
## The press that opened the page is still "just pressed" when this node's own
## frame comes round, and SWORD opens a row on the title screen but goes back
## from here: without this the page would close in the frame it opened.
var _opening := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(queue_redraw)
	# As the settings page: shown before it is laid out, drawn again once it is.
	resized.connect(queue_redraw)
	_roll = Control.new()
	_roll.name = "Roll"
	_roll.clip_contents = true
	_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll.draw.connect(_draw_roll)
	add_child(_roll)


func open() -> void:
	_opening = true
	rolled = 0.0
	_rest = REST
	visible = true
	queue_redraw()


func back() -> void:
	GameAudio.cue("ui_back")
	visible = false
	closed.emit()


func visit() -> void:
	GameAudio.cue("ui_confirm")
	opener.call(SITE)


## A tap on the maker's name opens the site; anywhere else it is nothing.
func tap(at: Vector2) -> bool:
	if not visible or TouchControls.claims(get_parent(), at) or not _site_rect.has_point(at):
		return false
	visit()
	return true


## Where the maker's name can be tapped; empty until the page has been drawn.
func site_rect() -> Rect2:
	return _site_rect


func _input(event: InputEvent) -> void:
	if visible:
		TouchControls.tapped(self, event, tap)


## One step of the roll; `hand` is -1 for up and 1 for down, and 0 lets it be.
func roll(delta: float, hand: float) -> void:
	var before := rolled
	if absf(hand) > 0.5:
		_rest = REST
		rolled += signf(hand) * HAND * delta
	elif _rest > 0.0:
		_rest -= delta
	else:
		rolled += PACE * delta
	rolled = clampf(rolled, 0.0, longest())
	if not is_equal_approx(before, rolled):
		queue_redraw()


## How far it goes: until the last name stands in the middle of the page.
func longest() -> float:
	return maxf(0.0, _height() - _roll.size.y * 0.5)


func _process(delta: float) -> void:
	if not visible:
		return
	roll(delta, Input.get_axis("move_up", "move_down"))
	TouchControls.label(get_parent(), "VISIT|SITE", "BACK")
	if _opening:
		_opening = false
		return
	if Input.is_action_just_pressed("jump"):
		visit()
	elif Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("pause"):
		back()


func _draw() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	UiPage.heading(self, view, "CREDITS")
	var from := UiPage.top(view) + LIST_DROP - TAP_AIR
	_roll.position = Vector2(0.0, from)
	_roll.size = Vector2(UiPage.column(view).size.x, UiLayout.rail(view) - TAP_AIR - from)
	_roll.queue_redraw()
	# The part of the maker's lines that is on the page, and nothing once they are off it.
	_site_rect = Rect2(_roll.position + Vector2(0.0, -rolled), Vector2(_roll.size.x, _tap_height())) \
		.intersection(_roll.get_rect())
	UiPage.hint(self, view, PackedStringArray([
		"JUMP TO VISIT  ·  SWORD TO GO BACK", "SWORD TO GO BACK",
	]), UiPage.thumbs_up(get_parent()), UiPage.SPLIT - UiPage.INSET * 2.0)


func _draw_roll() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	var left := UiPage.left(view)
	UiPage.mark(_roll, Rect2(0.0, -rolled, _roll.size.x, _tap_height()))
	var y := TAP_AIR - rolled
	for entry: Dictionary in ENTRIES:
		_draw_entry(entry, Vector2(left, y))
		y += _tall(entry)
	y += CHAPTER_GAP
	UiType.draw_text(_roll, "THANK YOU", Vector2(left, y), UiFont.Cut.DISPLAY, UiTone.text)
	y += CHAPTER_HEIGHT
	for entry: Dictionary in THANKS:
		_draw_entry(entry, Vector2(left, y))
		y += _tall(entry)


func _draw_entry(entry: Dictionary, at: Vector2) -> void:
	var role := String(entry["role"])
	var drop := NAME_DROP if role != "" else -4.0
	if at.y > _roll.size.y or at.y + ENTRY_HEIGHT < 0.0:
		return
	UiType.draw_text(_roll, role, at, UiFont.Cut.MICRO, UiTone.dim)
	UiType.draw_text(_roll, String(entry["name"]), at + Vector2(0.0, drop), _cut(entry),
		UiTone.text if role != "" else UiTone.dim)


static func _cut(entry: Dictionary) -> UiFont.Cut:
	return UiFont.Cut.MICRO if bool(entry.get("small", false)) else UiFont.Cut.TEXT


static func _tall(entry: Dictionary) -> float:
	return ENTRY_HEIGHT if String(entry["role"]) != "" else SECOND_HEIGHT


static func _tap_height() -> float:
	return NAME_DROP + UiType.cap(UiFont.Cut.TEXT) + TAP_AIR * 2.0


static func _height() -> float:
	var out := TAP_AIR + CHAPTER_GAP + CHAPTER_HEIGHT
	for entry: Dictionary in ENTRIES + THANKS:
		out += _tall(entry)
	return out
