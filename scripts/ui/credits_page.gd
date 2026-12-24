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
	{"role": "FIRST PROTOTYPE", "name": "ANDREAS, HARALD P., MICHAEL W."},
	{"role": "FREE SOFTWARE, GPL-3.0", "name": "GITHUB.COM/ANDREAS83/SWORDKNIGHTS",
		"small": true},
	{"role": "GODOT ENGINE", "name": "GODOTENGINE.ORG/LICENSE", "small": true},
]

## Test seam: what is handed SITE. The browser, by default.
var opener := Callable(OS, "shell_open")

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


func open() -> void:
	_opening = true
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


func _process(_delta: float) -> void:
	if not visible:
		return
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
	for i: int in ENTRIES.size():
		_draw_entry(ENTRIES[i], view, UiPage.top(view) + LIST_DROP + i * ENTRY_HEIGHT, i == 0)
	UiPage.hint(self, view, PackedStringArray([
		"JUMP TO VISIT  ·  SWORD TO GO BACK", "SWORD TO GO BACK",
	]), UiPage.thumbs_up(get_parent()), UiPage.SPLIT - UiPage.INSET * 2.0)


func _draw_entry(entry: Dictionary, view: Vector2, y: float, maker: bool) -> void:
	var cut := UiFont.Cut.MICRO if bool(entry.get("small", false)) else UiFont.Cut.TEXT
	if maker:
		_site_rect = Rect2(0.0, y - TAP_AIR, UiPage.column(view).size.x,
			NAME_DROP + UiType.cap(cut) + TAP_AIR * 2.0)
		UiPage.mark(self, _site_rect)
	var at := Vector2(UiPage.left(view), y)
	UiType.draw_text(self, String(entry["role"]), at, UiFont.Cut.MICRO, UiTone.dim)
	UiType.draw_text(self, String(entry["name"]), at + Vector2(0.0, NAME_DROP), cut, UiTone.text)
