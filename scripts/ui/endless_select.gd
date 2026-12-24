class_name EndlessSelect
extends Control
## Where Endless is played: its three places side by side, as pictures.
##
## Built like the wall of chapters (ChapterSelect) and driven the same way, because it is
## the same question asked of three places instead of six: the chosen picture is wide, its
## name, a line about it and the player's record there stand under it. Nothing here is
## closed, so there is no lock and no second way in.
##
## Left and right, or up and down, choose; jump plays; sword or pause go back to the title
## screen. A tap on a picture chooses it and a tap on the chosen one plays it. The cursor
## starts on the place that was played last (EndlessPlace.chosen).

const MENU_SCENE := "res://scenes/menu.tscn"
const GAME_SCENE := "res://scenes/generated_game.tscn"
const TITLE := "Endless"
## How wide a picture is that is not chosen, as a share of the band: with three there is
## room to see what is on them.
const CLOSED := 0.24
const GAP := 1.0

## Test seams, set before _ready: where the records are kept, what playing does
## (`play.call(place)`), and what going back does.
var record_path := ""
var play := Callable()
var leave := Callable()

var _index := 0
## How far open each picture is, 0 to 1.
var _open: Array[float] = []
var _records: Array[EndlessRecord] = []
var _rects: Array[Rect2] = []
var _repeat := 0.0
var _hold := 0.0
var _wall: MenuWall


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_wall = MenuWall.install(self)
	_index = EndlessPlace.index_of(EndlessPlace.chosen)
	for at: int in EndlessPlace.count():
		_open.append(1.0 if at == _index else 0.0)
		_records.append(EndlessRecord.open(record_path, EndlessPlace.at(at)["id"]))
	get_viewport().size_changed.connect(queue_redraw)


func index() -> int:
	return _index


## What the player has done in place `at`, longest phrasing first.
func standing(at: int) -> PackedStringArray:
	var place := EndlessPlace.at(at)
	var best := _records[at].best
	if best <= 0:
		return PackedStringArray(["NO RECORD YET"])
	var deep := "BEST %d %s" % [best, place["one"] if best == 1 else place["many"]]
	return PackedStringArray(["%s  ·  SEED %d" % [deep, _records[at].best_seed], deep])


func move(by: int) -> void:
	_choose(wrapi(_index + by, 0, EndlessPlace.count()))


func _choose(at: int) -> void:
	_index = at
	GameAudio.cue("ui_move")
	queue_redraw()


func confirm() -> void:
	GameAudio.cue("ui_confirm")
	EndlessPlace.chosen = EndlessPlace.at(_index)["id"]
	if play.is_valid():
		play.call(EndlessPlace.chosen)
	else:
		get_tree().change_scene_to_file(GAME_SCENE)


func back() -> void:
	GameAudio.cue("ui_back")
	if leave.is_valid():
		leave.call()
	else:
		get_tree().change_scene_to_file(MENU_SCENE)


## Android's Back is SWORD on a page: one page back (docs/ui.md, "Ways back").
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


## A tap at `at`: chooses a picture, or plays the one already chosen. True if it landed on
## one; a tap that is a thumb button's is the button's alone.
func tap(at: Vector2) -> bool:
	if TouchControls.claims(self, at):
		return false
	for place: int in _rects.size():
		if _rects[place].has_point(at):
			# The same thumb is now on the floating stick, and a wobble is no second move.
			_hold = ChapterSelect.REPEAT_FIRST
			if place == _index:
				confirm()
			else:
				_choose(place)
			return true
	return false


## Where place `at` can be tapped; empty until the page has been drawn.
func rect_of(at: int) -> Rect2:
	return _rects[at] if at < _rects.size() else Rect2()


func _input(event: InputEvent) -> void:
	TouchControls.tapped(self, event, tap)


func _process(delta: float) -> void:
	_repeat = maxf(0.0, _repeat - delta)
	_hold = maxf(0.0, _hold - delta)
	for at: int in _open.size():
		_open[at] = lerpf(_open[at], 1.0 if at == _index else 0.0,
			1.0 - exp(-ChapterSelect.OPENING * delta))
	_hang()
	queue_redraw()
	TouchControls.label(self, "PLAY", "BACK")

	var by := signi(int(signf(Input.get_axis("move_left", "move_right"))))
	if by == 0:
		by = signi(int(signf(Input.get_axis("move_up", "move_down"))))
	if by == 0:
		_repeat = 0.0
	elif is_zero_approx(_hold) and is_zero_approx(_repeat):
		move(by)
		_repeat = ChapterSelect.REPEAT_FIRST

	if Input.is_action_just_pressed("jump"):
		confirm()
	elif Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("pause"):
		back()


## --- drawing ----------------------------------------------------------------

## Where each picture hangs in `room` with `open` of it opened.
static func lay_out(room: Rect2, open: Array[float]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var closed := room.size.x * CLOSED
	var spare := room.size.x - open.size() * closed - (open.size() - 1.0) * GAP
	var whole := 0.0
	for share: float in open:
		whole += share
	var x := room.position.x
	for share: float in open:
		var wide := closed + spare * share / maxf(whole, 0.001)
		out.append(Rect2(x, room.position.y, wide, room.size.y))
		x += wide + GAP
	return out


func _hang() -> void:
	var rects := lay_out(ChapterSelect.band(size), _open)
	var pictures: Array[Dictionary] = []
	for at: int in rects.size():
		pictures.append(MenuWall.picture(EndlessPlace.at(at)["picture"], rects[at],
			ChapterSelect.CHOSEN_LIGHT if at == _index else ChapterSelect.OPEN_LIGHT))
	_wall.hang(pictures)


func _draw() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	var thumbs := UiPage.thumbs_up(self)
	UiPage.heading(self, view, TITLE.to_upper())
	var room := ChapterSelect.band(view)
	var settled: Array[float] = []
	for at: int in EndlessPlace.count():
		settled.append(1.0 if at == _index else 0.0)
	_rects = lay_out(room, settled)
	var here := lay_out(room, _open)[_index]
	draw_rect(Rect2(here.position.x, here.end.y, here.size.x, 2.0), UiTone.mark)

	var place := EndlessPlace.at(_index)
	var left := UiPage.left(view)
	var wide := (view.x - UiPage.SWORD_REACH.x if thumbs else UiLayout.content(view).end.x) - left
	var y := room.end.y + 7.0
	UiType.draw_text(self, String(place["title"]).to_upper(), Vector2(left, y),
		UiFont.Cut.DISPLAY, UiTone.text)
	y += UiType.cap(UiFont.Cut.DISPLAY) + 5.0
	for line: PackedStringArray in [PackedStringArray([String(place["line"]).to_upper()]),
			standing(_index)]:
		UiType.draw_text(self, UiType.fit(line, wide, UiFont.Cut.MICRO), Vector2(left, y),
			UiFont.Cut.MICRO, UiTone.dim)
		y += 8.0
	if not thumbs:
		UiPage.hint(self, view, PackedStringArray([
			"LEFT / RIGHT TO CHOOSE   ·   JUMP TO PLAY   ·   SWORD TO GO BACK",
			"LEFT / RIGHT   ·   JUMP TO PLAY",
		]), false)
