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
const COLUMN_WIDTH := 200.0
## From the top of the title to the first role.
const LIST_DROP := 28.0
## From a role to its name, and from a name to the next role.
const NAME_DROP := 8.0
const ENTRY_HEIGHT := 20.0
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
	draw_rect(Rect2(Vector2.ZERO, view), Palette.with_alpha(Palette.ink, 0.42))
	var content := UiLayout.content(view)
	var column := UiLayout.column(view, COLUMN_WIDTH)
	var cx := column.position.x + column.size.x * 0.5
	var top := content.position.y + 8.0
	UiFont.draw_text(self, "CREDITS", Vector2(cx, top), UiFont.Cut.DISPLAY,
		Palette.paper, UiFont.Align.CENTER, 0.8)
	UiMarks.rule(self, Vector2(cx, top + UiFont.cap(UiFont.Cut.DISPLAY) + 6.0),
		54.0, Palette.with_alpha(Palette.light_soft, 0.7))

	for i: int in ENTRIES.size():
		_draw_entry(ENTRIES[i], cx, top + LIST_DROP + i * ENTRY_HEIGHT, i == 0)

	# Cut into the rail, and moved to its left end under the thumb buttons, as
	# every page's hint is.
	var surface := get_parent().get_node_or_null(^"TouchControls/Surface") as Control
	var thumbs := surface != null and surface.visible
	var hint := UiFont.fit(PackedStringArray([
		"JUMP TO VISIT MOVING-BYTES.AT   ·   SWORD TO GO BACK",
		"JUMP TO VISIT  ·  SWORD TO GO BACK",
		"SWORD TO GO BACK",
	]), content.size.x * (0.5 if thumbs else 1.0), UiFont.Cut.MICRO)
	UiFont.draw_text(self, hint,
		Vector2(content.position.x if thumbs else cx, UiLayout.rail(view) + 1.0),
		UiFont.Cut.MICRO, Palette.with_alpha(Palette.paper, 0.66),
		UiFont.Align.LEFT if thumbs else UiFont.Align.CENTER)


func _draw_entry(entry: Dictionary, cx: float, y: float, maker: bool) -> void:
	var cut := UiFont.Cut.MICRO if bool(entry.get("small", false)) else UiFont.Cut.TEXT
	var label := String(entry["name"])
	if maker:
		var half := UiFont.width(label, cut) * 0.5 + 14.0
		_site_rect = Rect2(cx - half, y - TAP_AIR, half * 2.0,
			NAME_DROP + UiFont.cap(cut) + TAP_AIR * 2.0)
		draw_rect(Rect2(cx - half, y + NAME_DROP - 3.0, half * 2.0, 13.0),
			Palette.with_alpha(Palette.light_soft, 0.16))
		UiMarks.caret(self, Vector2(cx - half - 6.0, y + NAME_DROP + 3.5), 4.0, Palette.light)
	UiFont.draw_text(self, String(entry["role"]), Vector2(cx, y), UiFont.Cut.MICRO,
		Palette.with_alpha(Palette.light_soft, 0.8), UiFont.Align.CENTER, 0.6)
	UiFont.draw_text(self, label, Vector2(cx, y + NAME_DROP), cut,
		Palette.paper if maker else Palette.with_alpha(Palette.paper, 0.86),
		UiFont.Align.CENTER, 0.7)
