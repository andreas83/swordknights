class_name ChapterSelect
extends Control
## Where the journey is entered: its worlds along the top, and the levels of the chosen one in
## a list under them.
##
## Two directions, and each is one question. Along is the world, up and down is the level, on
## the keys and under a finger. A world is only ever switched to, never opened: its levels are
## there at once, and nothing but a level can be played. It was two pages, worlds and then
## parts, both chosen along, where a second tap on a picture went in; and whoever wanted
## to go on to the next world kept opening the one he was on (the owner, 2026-12-26).
##
## The worlds are pictures, because a name says nothing of a place, and only those that can be
## played hang here (Campaign.worlds()). The big picture is the chosen level's, with its hour
## or its year, its epigraph, and what the player has done there -- time, relics and secrets
## -- or why it cannot be played yet. A closed level is in the list, because what is ahead is
## part of the reason to go on; jump on it is the back sound and nothing else.
##
## The page opens where the player was last, or else on the first place that is open and not
## yet cleared (CampaignProgress.continue_index()), so carrying on is jump. Every world keeps
## its own place in its list while the page is up. Where a run was left at a torch there are
## two ways in, said on the picture: CONTINUE, which is where the cursor is, and START OVER.
##
## ## Driven by keys and by a finger
##
## Left and right switch the world, up and down go through the levels and, where there are
## two ways in, through those; jump plays, sword or pause go back to the title screen. A
## swipe anywhere switches the world, a drag up or down goes through the list, a tap
## chooses, and a tap on the chosen level plays it (UiSwipe). The big picture and the
## chosen world do nothing when tapped.

const MENU_SCENE := "res://scenes/menu.tscn"
const CAMPAIGN_SCENE := "res://scenes/campaign_game.tscn"

## The worlds: how far under the safe edge, the picture and the name under it, and what is left
## free at the right for the sound and pause buttons.
const STRIP_TOP := 4.0
const STRIP_PICTURE := 23.0
const STRIP_HEIGHT := 34.0
const STRIP_RIGHT := 48.0
const GAP := 2.0
## The list under them.
const LIST_DROP := 5.0
const LIST_WIDTH := 196.0
const LIST_LEAST := 132.0
const ROW_LEAST := 18.0
const ROW_MOST := 26.0
## What is said of the chosen level, on its picture.
const PLATE_HEIGHT := 23.0
const WAY_SIZE := Vector2(104.0, 22.0)
## In how much light a picture hangs.
const CHOSEN_LIGHT := 1.0
const OPEN_LIGHT := 0.5
const CLOSED_LIGHT := 0.35
## How much of a finger's way the page goes with it.
const GIVES := 0.45
const REPEAT_DELAY := 0.22
const REPEAT_FIRST := 0.42

## Test seams, set before _ready: where all progress is kept ("" for each list's own
## file, Campaign.save_path()), what playing an
## entry does (`play.call(index)`; the campaign scene by default), and what
## going back does (the title screen).
var store_path := ""
var play := Callable()
var leave := Callable()

var _progress: CampaignProgress
var _worlds: Array[StringName] = []
var _world := 0
## The one to carry on in.
var _last_world := 0
## Which worlds are cleared, all of them.
var _done: Array[bool] = []
## World -> the level the cursor was on when it was left.
var _left_at: Dictionary = {}
var _index := 0
## Whether the way in is the last torch, where there is one.
var _from_torch := true
var _repeat := 0.0
## Where each world, each level and each way into the chosen one can be tapped.
var _tabs: Array[Rect2] = []
var _rows: Array[Rect2] = []
var _way_rects: Array[Rect2] = []
var _swipe := UiSwipe.new()
var _wall: MenuWall


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_wall = MenuWall.install(self)
	var controls := TouchControls.of(self)
	if controls != null:
		controls.has_stick = false
	_swipe.tap = tap
	_swipe.along = turn_world
	_swipe.down = _drag_by
	_worlds = Campaign.worlds()
	var at := _worlds.find(Campaign.journey)
	_ask_of_all()
	_go_to(at if at >= 0 else _last_world)
	get_viewport().size_changed.connect(queue_redraw)


## What is known of the worlds side by side: which are done, and which to carry on in.
func _ask_of_all() -> void:
	_done.clear()
	var was := Campaign.journey
	if _worlds == [was]:
		_done.append(false)
		return
	Campaign.journey = Campaign.LONG_WAY
	var whole := _open_book()
	for at: int in Campaign.count():
		_done.append(bool(whole.standing_of(at)["cleared"]))
	_last_world = clampi(whole.continue_index(), 0, _worlds.size() - 1)
	Campaign.journey = was


## The progress of the list chosen now.
func _open_book() -> CampaignProgress:
	return CampaignProgress.open(store_path if store_path != "" else Campaign.save_path())


## Shows world `at`, on the level it was left on or the one to carry on with.
func _go_to(at: int) -> void:
	_world = at
	Campaign.journey = _worlds[at]
	_progress = _open_book()
	_index = clampi(int(_left_at.get(at, _progress.continue_index())), 0, Campaign.count() - 1)
	_from_torch = true
	queue_redraw()


## --- the model the page shows -----------------------------------------------

## The level the cursor is on.
func index() -> int:
	return _index


## The world it is in.
func world() -> StringName:
	return _worlds[_world]


func progress() -> CampaignProgress:
	return _progress


## Whether jump on entry `at` plays something.
func is_open(at: int) -> bool:
	return _progress.is_playable(at)


## Whether entry `at` can be picked up at a torch as well as started.
func has_torch(at: int) -> bool:
	return is_open(at) and not _progress.torch_of(at).is_empty()


## Whether jump goes on from the last torch rather than from the start.
func is_resuming() -> bool:
	return _from_torch and has_torch(_index)


func title_of(at: int) -> String:
	return String(Campaign.entry(at)["title"]).to_upper()


## Where the player stands with entry `at`, in a word: the best time once cleared.
func value_of(at: int) -> String:
	if not Campaign.is_built(at):
		return "TO COME"
	if not _progress.is_unlocked(at):
		return "LOCKED"
	var record := _progress.standing_of(at)
	if not bool(record["cleared"]):
		return "NEW"
	return format_time(float(record["best_time"]))


## The two lines on the picture of entry `at`: its hour or its year, and epigraph;
## then its bests, or why it cannot be played. Each a list of phrasings, longest
## first, for UiType.fit().
func caption(at: int) -> Array[PackedStringArray]:
	var entry := Campaign.entry(at)
	var hour := String(entry.get("year", TimeOfDay.label(String(entry["time"])))).to_upper()
	var epigraph := String(entry["epigraph"]).to_upper()
	var first := PackedStringArray([hour])
	if epigraph != "":
		first = PackedStringArray(["%s  ·  %s" % [hour, epigraph], epigraph])
	return [first, _standing(at)]


func _standing(at: int) -> PackedStringArray:
	if not Campaign.is_built(at):
		return PackedStringArray(["STILL BEING BUILT"])
	if not _progress.is_unlocked(at):
		var before := title_of(at - 1)
		return PackedStringArray([
			"CLEAR %s TO OPEN IT" % before, "CLEAR %s FIRST" % before, "LOCKED",
		])
	var record := _progress.standing_of(at)
	if not bool(record["cleared"]):
		return PackedStringArray(["NOT YET CLEARED"])
	var relics := "%d/%d" % [int(record["relics"]), int(record["relics_total"])]
	var secrets := "%d/%d" % [int(record["secrets"]), int(record["secrets_total"])]
	return PackedStringArray([
		"BEST %s  ·  RELICS %s  ·  SECRETS %s" % [value_of(at), relics, secrets],
		"%s  ·  %s RELICS  ·  %s SECRETS" % [value_of(at), relics, secrets],
		"%s RELICS  ·  %s SECRETS" % [relics, secrets],
	])


## Seconds as the HUD's clock reads them, to the tenth: 1:02.4.
static func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--"
	var tenths := roundi(seconds * 10.0)
	return "%d:%02d.%d" % [tenths / 600, (tenths / 10) % 60, tenths % 10]


## --- what the player does ---------------------------------------------------

## The world `by` further along, round and round.
func turn_world(by: int) -> void:
	if _worlds.size() > 1:
		_switch_to(wrapi(_world + by, 0, _worlds.size()))


func _switch_to(at: int) -> void:
	if at == _world:
		return
	_left_at[_world] = _index
	_go_to(at)
	GameAudio.cue("ui_move")


## The level `by` further down, round and round.
func move(by: int) -> void:
	_choose(wrapi(_index + by, 0, Campaign.count()))


func _choose(at: int) -> void:
	_index = at
	_from_torch = true
	GameAudio.cue("ui_move")
	queue_redraw()


## Up and down on the keys: the other way in first, where there are two.
func step(by: int) -> void:
	if has_torch(_index) and _from_torch == (by > 0):
		switch_way()
	else:
		move(by)


## A finger that goes down a list stops at its end.
func _drag_by(by: int) -> void:
	var to := clampi(_index + by, 0, Campaign.count() - 1)
	if to != _index:
		_choose(to)


## The other way in, where there are two.
func switch_way() -> void:
	if not has_torch(_index):
		return
	_from_torch = not _from_torch
	GameAudio.cue("ui_move")
	queue_redraw()


func confirm() -> void:
	if not is_open(_index):
		GameAudio.cue("ui_back")
		return
	GameAudio.cue("ui_confirm")
	Campaign.selected = _index
	Campaign.resume = is_resuming()
	if play.is_valid():
		play.call(_index)
	else:
		get_tree().change_scene_to_file(CAMPAIGN_SCENE)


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


## A tap at `at`, in this control's coordinates: switches to a world, or chooses a level or a
## way in and plays the one already chosen. True if it landed on any; a tap that is a thumb
## button's is the button's alone. Public so a test can tap without a touch.
func tap(at: Vector2) -> bool:
	if TouchControls.claims(self, at):
		return false
	for tab: int in _tabs.size():
		if _tabs[tab].has_point(at):
			_switch_to(tab)
			return true
	for way: int in _way_rects.size():
		if _way_rects[way].has_point(at):
			if (way == 0) == _from_torch:
				confirm()
			else:
				switch_way()
			return true
	for row: int in _rows.size():
		if _rows[row].has_point(at):
			if row == _index:
				confirm()
			else:
				_choose(row)
			return true
	return false


## Where level `at` can be tapped; empty until the page has been drawn.
func rect_of(at: int) -> Rect2:
	return _rows[at] if at < _rows.size() else Rect2()


## Where the world `at` along can be tapped.
func tab_of(at: int) -> Rect2:
	return _tabs[at] if at < _tabs.size() else Rect2()


## Where the two ways into the chosen entry can be tapped, CONTINUE first; empty where
## there is one.
func way_rects() -> Array[Rect2]:
	return _way_rects


func _input(event: InputEvent) -> void:
	_swipe.feed(self, event)


func _process(delta: float) -> void:
	_repeat = maxf(0.0, _repeat - delta)
	_hang()
	queue_redraw()
	# A place that cannot be played is jumped on for the back sound and nothing
	# else, so JUMP says nothing over it.
	TouchControls.label(self, "PLAY" if is_open(_index) else "", "BACK")

	var along := signi(int(signf(Input.get_axis("move_left", "move_right"))))
	var down := signi(int(signf(Input.get_axis("move_up", "move_down"))))
	if along == 0 and down == 0:
		_repeat = 0.0
	elif is_zero_approx(_repeat):
		if down != 0:
			step(down)
		else:
			turn_world(along)
		_repeat = REPEAT_FIRST

	if Input.is_action_just_pressed("jump"):
		confirm()
	elif Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("pause"):
		back()


## --- where things are ----------------------------------------------------------

## The worlds side by side, each as wide as the next.
static func strip(view: Vector2, many: int) -> Array[Rect2]:
	var safe := UiLayout.safe(view)
	var out: Array[Rect2] = []
	var wide := (safe.size.x - STRIP_RIGHT - GAP * (many + 1.0)) / maxf(1.0, many)
	for at: int in many:
		out.append(Rect2(safe.position.x + GAP + at * (wide + GAP), safe.position.y + STRIP_TOP,
			wide, STRIP_HEIGHT))
	return out


## The levels one under the other, down to `foot`.
static func list(view: Vector2, many: int, foot: float) -> Array[Rect2]:
	var top := UiLayout.safe(view).position.y + STRIP_TOP + STRIP_HEIGHT + LIST_DROP
	var tall := clampf((foot - top) / maxf(1.0, many), ROW_LEAST, ROW_MOST)
	var out: Array[Rect2] = []
	for at: int in many:
		out.append(Rect2(0.0, top + at * tall, _list_end(view), tall))
	return out


static func _list_end(view: Vector2) -> float:
	var safe := UiLayout.safe(view)
	return safe.position.x + minf(LIST_WIDTH, maxf(safe.size.x * 0.52, LIST_LEAST))


## The chosen level's picture: everything beside the list, down to the edge or to the hint.
static func stage(view: Vector2, thumbs: bool) -> Rect2:
	var from := Vector2(_list_end(view), UiLayout.safe(view).position.y + STRIP_TOP
		+ STRIP_HEIGHT + LIST_DROP)
	return Rect2(from, Vector2(view.x, view.y if thumbs else _foot(view, false)) - from)


static func _foot(view: Vector2, thumbs: bool) -> float:
	return UiLayout.safe(view).end.y - 4.0 if thumbs else UiLayout.rail(view) - 5.0


## --- drawing ----------------------------------------------------------------

func _hang() -> void:
	var pictures: Array[Dictionary] = []
	var tabs := strip(size, _worlds.size())
	for at: int in _worlds.size():
		var over := Rect2(tabs[at].position, Vector2(tabs[at].size.x, STRIP_PICTURE))
		pictures.append(MenuWall.picture(String(_worlds[at]), over,
			CHOSEN_LIGHT if at == _world else OPEN_LIGHT))
	var room := stage(size, UiPage.thumbs_up(self))
	room.position.x += maxf(0.0, _swipe.pull()) * GIVES
	room.size.x = size.x - room.position.x
	pictures.append(MenuWall.picture(String(Campaign.entry(_index)["id"]), room,
		CHOSEN_LIGHT if is_open(_index) else CLOSED_LIGHT))
	_wall.hang(pictures)


func _draw() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	var thumbs := UiPage.thumbs_up(self)
	_tabs = strip(view, _worlds.size())
	for at: int in _tabs.size():
		_draw_tab(at, _tabs[at])
	_rows = list(view, Campaign.count(), _foot(view, thumbs))
	_swipe.pitch = _rows[0].size.y
	for at: int in _rows.size():
		_draw_row(at, _rows[at], UiPage.left(view) + _swipe.pull() * GIVES)
	_draw_plate(stage(view, thumbs))
	if not thumbs:
		UiPage.hint(self, view, _hints(), false)


func _hints() -> PackedStringArray:
	var ways := "UP / DOWN: LEVEL" if not has_torch(_index) else "UP / DOWN: LEVEL, WHERE FROM"
	return PackedStringArray([
		"LEFT / RIGHT: WORLD   ·   %s   ·   JUMP TO PLAY   ·   SWORD TO GO BACK" % ways,
		"LEFT / RIGHT: WORLD   ·   UP / DOWN: LEVEL   ·   JUMP TO PLAY",
		"LEFT / RIGHT   ·   UP / DOWN   ·   JUMP",
	])


## The longest of a world's name that there is room for: THE in front goes first.
func name_of_world(at: int, room: float) -> String:
	var whole := Campaign.title_of(_worlds[at]).to_upper()
	return UiType.fit(PackedStringArray([whole, whole.trim_prefix("THE "),
		whole.get_slice(" ", whole.get_slice_count(" ") - 1)]), room,
		UiFont.Cut.MICRO)


func _draw_tab(at: int, tab: Rect2) -> void:
	var here := at == _world
	if here:
		draw_rect(Rect2(tab.position.x, tab.end.y - 2.0, tab.size.x, 2.0), UiTone.mark)
	UiType.draw_text(self, name_of_world(at, tab.size.x),
		Vector2(tab.get_center().x, tab.position.y + STRIP_PICTURE + 3.0), UiFont.Cut.MICRO,
		UiPage.ink(here), UiFont.Align.CENTER)
	if _done[at]:
		_draw_tick(tab.position + Vector2(tab.size.x - 6.0, 6.0))


func _draw_row(at: int, row: Rect2, left: float) -> void:
	var here := at == _index
	if here:
		UiPage.mark(self, row)
	var middle := row.get_center().y
	var ink := UiPage.ink(here, is_open(at))
	var end := row.end.x - 8.0
	if not is_open(at) and Campaign.is_built(at):
		_draw_lock(Vector2(end - 4.0, middle), ink)
		end -= 12.0
	else:
		end -= UiType.draw_text(self, value_of(at), Vector2(end, middle - 2.5),
			UiFont.Cut.MICRO, UiTone.dim, UiFont.Align.RIGHT) + 6.0
	var words := title_of(at)
	var cut := UiFont.Cut.TEXT if UiType.width(words, UiFont.Cut.TEXT) <= end - left \
		else UiFont.Cut.MICRO
	UiType.draw_text(self, words, Vector2(left, middle - UiType.cap(cut) * 0.5), cut, ink)


## What is said of the chosen level, along the top of its picture, and the ways in under it.
func _draw_plate(room: Rect2) -> void:
	draw_rect(Rect2(room.position, Vector2(room.size.x, PLATE_HEIGHT)),
		UiTone.with_alpha(UiTone.ground, 0.82))
	var wide := UiLayout.safe(size).end.x - room.position.x - 14.0
	var at := room.position + Vector2(8.0, 5.0)
	for line: PackedStringArray in caption(_index):
		UiType.draw_text(self, UiType.fit(line, wide, UiFont.Cut.MICRO), at, UiFont.Cut.MICRO,
			UiTone.text)
		at.y += 9.0
	_way_rects.clear()
	if has_torch(_index):
		_draw_ways(room.position + Vector2(0.0, PLATE_HEIGHT))


func _draw_lock(at: Vector2, ink: Color) -> void:
	draw_arc(at + Vector2(0.0, -1.0), 2.2, PI, TAU, 8, ink, 1.0, true)
	draw_rect(Rect2(at + Vector2(-3.5, -1.0), Vector2(7.0, 5.0)), ink)


func _draw_tick(at: Vector2) -> void:
	draw_rect(Rect2(at + Vector2(-5.0, -5.0), Vector2(10.0, 10.0)), UiTone.ground)
	draw_polyline(PackedVector2Array([at + Vector2(-2.5, 0.0), at + Vector2(-0.5, 2.0),
		at + Vector2(3.0, -2.5)]), UiTone.text, 1.2, true)


## CONTINUE and START OVER.
func _draw_ways(from: Vector2) -> void:
	var words: Array[String] = ["CONTINUE", "START OVER"]
	for way: int in words.size():
		var plate := Rect2(from + Vector2(0.0, WAY_SIZE.y * way), WAY_SIZE)
		_way_rects.append(plate)
		var chosen := (way == 0) == _from_torch
		draw_rect(plate, UiTone.ground)
		if chosen:
			UiPage.mark(self, plate)
		UiType.draw_text(self, words[way], Vector2(plate.position.x + 9.0,
			plate.get_center().y - 3.5), UiFont.Cut.TEXT, UiPage.ink(chosen))
