class_name ChapterSelect
extends Control
## Where a journey is entered: its places side by side, as pictures.
##
## The journey's worlds, and the parts of a world that has several (Campaign.journey), hang
## on the wall in the order they are played, narrow, and the chosen one is wide. It used to
## be a list of names, and a name says nothing of a place: six worlds that each look
## like another game were six lines in one typeface. Now they are chosen by looking at
## them, and every one of them is on the screen all the time.
##
## The cursor starts where the player was last, or else on the first place that is open,
## built and not yet cleared (CampaignProgress.continue_index()), so carrying on is jump.
## Where a run was left at a torch there are two ways in, said on the picture: CONTINUE,
## which is where the cursor is, and START OVER (CampaignProgress, "the run in progress").
##
## The cursor visits every place, closed ones included, because what is ahead is part
## of the reason to go on. A closed one hangs in little light, and jump on it is the
## back sound and nothing else. Under the pictures, the chosen place's name, its hour or
## its year with its epigraph, and what the player has done there -- time, relics and
## secrets -- or why it cannot be played yet.
##
## ## Driven like every other page
##
## Left and right walk along the wall, up and down choose between the two ways in, or
## walk too where there is only one; jump plays, sword or pause go back to the title
## screen. A tap on a picture chooses it, a tap on the chosen one plays it, and so for
## the two ways in. The narrow pictures are as wide as a thumb and four times as tall.
##
## A world of several parts (Campaign.opens()) is opened instead of played, and its parts
## hang here in its place, read from the file they are kept in; back leads out to the
## worlds, with the cursor on it.

const MENU_SCENE := "res://scenes/menu.tscn"
const CAMPAIGN_SCENE := "res://scenes/campaign_game.tscn"

## From the heading's cap line to the pictures, and how tall they are.
const PICTURES_DROP := 18.0
const PICTURES_HEIGHT := 98.0
## A picture that is not chosen: about eleven millimetres on a phone.
const NARROW := 28.0
const GAP := 1.0
## How quickly one opens as the other closes, as a share of the way per second.
const OPENING := 16.0
const ZOOM := 1.25
## In how much light a picture hangs.
const CHOSEN_LIGHT := 1.0
const OPEN_LIGHT := 0.78
const CLOSED_LIGHT := 0.3
const CLOSED_CHOSEN_LIGHT := 0.5
## The ways in, on the chosen picture.
const WAY_SIZE := Vector2(112.0, 18.0)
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
var _index := 0
## Whether the way in is the last torch, where there is one.
var _from_torch := true
## How far open each picture is, 0 to 1.
var _open: Array[float] = []
var _repeat := 0.0
var _hold := 0.0
## Where each entry can be tapped, and each way into the chosen one.
var _rects: Array[Rect2] = []
var _way_rects: Array[Rect2] = []
var _wall: MenuWall


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_wall = MenuWall.install(self)
	_open_book()
	_turn_to(_progress.continue_index())
	get_viewport().size_changed.connect(queue_redraw)


## Reads the progress of the list chosen now.
func _open_book() -> void:
	_progress = CampaignProgress.open(store_path if store_path != "" else Campaign.save_path())


## Puts the cursor on entry `at` of the journey chosen now, its picture open at once.
func _turn_to(at: int) -> void:
	_index = at
	_from_torch = true
	_open.clear()
	for entry: int in Campaign.count():
		_open.append(1.0 if entry == at else 0.0)
	queue_redraw()


## --- the model the page shows -----------------------------------------------

## The entry the cursor is on.
func index() -> int:
	return _index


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


## The two lines under the name of entry `at`: its hour or its year, and epigraph;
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
		if Campaign.opens(at) != &"":
			return PackedStringArray(["%d OF %d PARTS CLEARED" % [_progress.parts_cleared(at),
				Campaign.parts_of(Campaign.opens(at)).size()]])
		return PackedStringArray(["NOT YET CLEARED"])
	var relics := "%d/%d" % [int(record["relics"]), int(record["relics_total"])]
	var secrets := "%d/%d" % [int(record["secrets"]), int(record["secrets_total"])]
	return PackedStringArray([
		"BEST %s  ·  RELICS %s  ·  SECRETS %s" % [value_of(at), relics, secrets],
		"%s  ·  %s RELICS  ·  %s SECRETS" % [value_of(at), relics, secrets],
	])


## Seconds as the HUD's clock reads them, to the tenth: 1:02.4.
static func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--"
	var tenths := roundi(seconds * 10.0)
	return "%d:%02d.%d" % [tenths / 600, (tenths / 10) % 60, tenths % 10]


## --- what the player does ---------------------------------------------------

func move(by: int) -> void:
	_choose(wrapi(_index + by, 0, Campaign.count()))


func _choose(at: int) -> void:
	_index = at
	_from_torch = true
	GameAudio.cue("ui_move")
	queue_redraw()


## Up and down: the other way in, where there are two.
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
	if Campaign.opens(_index) != &"":
		# A world of several parts: the same page, one step further in.
		Campaign.journey = Campaign.opens(_index)
		_open_book()
		_turn_to(_progress.continue_index())
		return
	Campaign.selected = _index
	Campaign.resume = is_resuming()
	if play.is_valid():
		play.call(_index)
	else:
		get_tree().change_scene_to_file(CAMPAIGN_SCENE)


func back() -> void:
	GameAudio.cue("ui_back")
	if Campaign.outer() != &"":
		var world := Campaign.journey
		Campaign.journey = Campaign.outer()
		_open_book()
		for at: int in Campaign.count():
			if StringName(Campaign.entry(at)["id"]) == world:
				_turn_to(at)
		return
	if leave.is_valid():
		leave.call()
	else:
		get_tree().change_scene_to_file(MENU_SCENE)


## Android's Back is SWORD on a page: one page back (docs/ui.md, "Ways back").
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


## A tap at `at`, in this control's coordinates: on a way in or a picture, chooses it,
## or plays the one already chosen. True if it landed on either; a tap that is a thumb
## button's is the button's alone. Public so a test can tap without a touch.
func tap(at: Vector2) -> bool:
	if TouchControls.claims(self, at):
		return false
	# The same thumb is now on the floating stick: a wobble in the tap is not a second
	# move.
	for way: int in _way_rects.size():
		if _way_rects[way].has_point(at):
			_hold = REPEAT_FIRST
			if (way == 0) == _from_torch:
				confirm()
			else:
				switch_way()
			return true
	for entry: int in _rects.size():
		if _rects[entry].has_point(at):
			_hold = REPEAT_FIRST
			if entry == _index:
				confirm()
			else:
				_choose(entry)
			return true
	return false


## Where entry `at` can be tapped; empty until the page has been drawn.
func rect_of(at: int) -> Rect2:
	return _rects[at] if at < _rects.size() else Rect2()


## Where the two ways into the chosen entry can be tapped, CONTINUE first; empty where
## there is one.
func way_rects() -> Array[Rect2]:
	return _way_rects


func _input(event: InputEvent) -> void:
	TouchControls.tapped(self, event, tap)


func _process(delta: float) -> void:
	_repeat = maxf(0.0, _repeat - delta)
	_hold = maxf(0.0, _hold - delta)
	for at: int in _open.size():
		_open[at] = lerpf(_open[at], 1.0 if at == _index else 0.0,
			1.0 - exp(-OPENING * delta))
	_hang()
	queue_redraw()
	# A place that cannot be played is jumped on for the back sound and nothing
	# else, so JUMP says nothing over it.
	var jump := "OPEN" if Campaign.opens(_index) != &"" else "PLAY"
	TouchControls.label(self, jump if is_open(_index) else "", "BACK")

	var along := signi(int(signf(Input.get_axis("move_left", "move_right"))))
	var down := signi(int(signf(Input.get_axis("move_up", "move_down"))))
	if along == 0 and down == 0:
		_repeat = 0.0
	elif is_zero_approx(_hold) and is_zero_approx(_repeat):
		if along != 0 or not has_torch(_index):
			move(along if along != 0 else down)
		else:
			switch_way()
		_repeat = REPEAT_FIRST

	if Input.is_action_just_pressed("jump"):
		confirm()
	elif Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("pause"):
		back()


## --- drawing ----------------------------------------------------------------

## The band the pictures hang in, from one safe edge to the other.
static func band(view: Vector2) -> Rect2:
	var safe := UiLayout.safe(view)
	return Rect2(safe.position.x, UiPage.top(view) + PICTURES_DROP, safe.size.x,
		PICTURES_HEIGHT)


## Where each picture hangs with `open` of it opened: every one is NARROW, and what is
## left of the band is shared out by how far open each is.
static func lay_out(room: Rect2, open: Array[float]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var spare := room.size.x - open.size() * NARROW - (open.size() - 1.0) * GAP
	var whole := 0.0
	for share: float in open:
		whole += share
	var x := room.position.x
	for share: float in open:
		var wide := NARROW + spare * share / maxf(whole, 0.001)
		out.append(Rect2(x, room.position.y, wide, room.size.y))
		x += wide + GAP
	return out


func _hang() -> void:
	var rects := lay_out(band(size), _open)
	var pictures: Array[Dictionary] = []
	for at: int in rects.size():
		var here := at == _index
		var light := CHOSEN_LIGHT if here else OPEN_LIGHT
		if not is_open(at):
			light = CLOSED_CHOSEN_LIGHT if here else CLOSED_LIGHT
		var picture := MenuWall.picture(String(Campaign.entry(at)["id"]), rects[at], light)
		picture["zoom"] = ZOOM
		pictures.append(picture)
	_wall.hang(pictures)


func _draw() -> void:
	var view := size if size.x > 0.0 else get_viewport_rect().size
	if view.x <= 0.0:
		return
	var thumbs := UiPage.thumbs_up(self)
	UiPage.heading(self, view, Campaign.title().to_upper())

	var settled: Array[float] = []
	for at: int in Campaign.count():
		settled.append(1.0 if at == _index else 0.0)
	_rects = lay_out(band(view), settled)
	var shown := lay_out(band(view), _open)
	for at: int in shown.size():
		_draw_label(at, shown[at])
	_way_rects.clear()
	if has_torch(_index):
		_draw_ways(_rects[_index])

	var left := UiPage.left(view)
	var room := (view.x - UiPage.SWORD_REACH.x if thumbs else UiLayout.content(view).end.x) - left
	var y := band(view).end.y + 7.0
	UiType.draw_text(self, title_of(_index), Vector2(left, y), UiFont.Cut.DISPLAY, UiTone.text)
	y += UiType.cap(UiFont.Cut.DISPLAY) + 5.0
	for line: PackedStringArray in caption(_index):
		UiType.draw_text(self, UiType.fit(line, room, UiFont.Cut.MICRO), Vector2(left, y),
			UiFont.Cut.MICRO, UiTone.dim)
		y += 8.0
	if not thumbs:
		UiPage.hint(self, view, _hints(), false)


func _hints() -> PackedStringArray:
	if not is_open(_index):
		return PackedStringArray(["LEFT / RIGHT TO CHOOSE   ·   SWORD TO GO BACK"])
	if has_torch(_index):
		return PackedStringArray([
			"LEFT / RIGHT TO CHOOSE   ·   UP / DOWN: WHERE FROM   ·   JUMP TO PLAY   ·   SWORD TO GO BACK",
			"LEFT / RIGHT   ·   UP / DOWN: WHERE FROM   ·   JUMP TO PLAY",
		])
	return PackedStringArray([
		"LEFT / RIGHT TO CHOOSE   ·   JUMP TO PLAY   ·   SWORD TO GO BACK",
		"LEFT / RIGHT   ·   JUMP TO PLAY",
	])


## What is written on a picture: its numeral, on a plate in the corner, and how the
## player stands with it -- a lock, or a tick once it is cleared.
func _draw_label(at: int, rect: Rect2) -> void:
	var here := at == _index
	if here:
		draw_rect(Rect2(rect.position.x, rect.end.y, rect.size.x, 2.0), UiTone.mark)
	var plate := Rect2(rect.position, Vector2(16.0, 12.0))
	draw_rect(plate, UiTone.ground)
	var numeral := String(Campaign.entry(at)["numeral"])
	var ink := UiPage.ink(here, is_open(at))
	if numeral != "":
		UiType.draw_text(self, numeral, Vector2(plate.get_center().x, plate.position.y + 3.5),
			UiFont.Cut.MICRO, ink, UiFont.Align.CENTER)
	else:
		# A finale is the end of the chapter before it, and has no numeral.
		UiMarks.lozenge(self, plate.get_center(), 3.0, ink)
	var foot := Vector2(rect.position.x + 8.0, rect.end.y - 9.0)
	if not is_open(at):
		if Campaign.is_built(at):
			_draw_lock(foot)
	elif bool(_progress.standing_of(at)["cleared"]):
		_draw_tick(foot)


func _draw_lock(at: Vector2) -> void:
	draw_arc(at + Vector2(0.0, -1.0), 2.2, PI, TAU, 8, UiTone.text, 1.0, true)
	draw_rect(Rect2(at + Vector2(-3.5, -1.0), Vector2(7.0, 5.0)), UiTone.text)


func _draw_tick(at: Vector2) -> void:
	draw_rect(Rect2(at + Vector2(-5.0, -5.0), Vector2(10.0, 10.0)), UiTone.ground)
	draw_polyline(PackedVector2Array([at + Vector2(-2.5, 0.0), at + Vector2(-0.5, 2.0),
		at + Vector2(3.0, -2.5)]), UiTone.text, 1.2, true)


## CONTINUE and START OVER, at the foot of the chosen picture.
func _draw_ways(rect: Rect2) -> void:
	var words: Array[String] = ["CONTINUE", "START OVER"]
	for way: int in words.size():
		var plate := Rect2(Vector2(rect.position.x, rect.end.y
			- WAY_SIZE.y * (words.size() - way)), WAY_SIZE)
		_way_rects.append(plate)
		var chosen := (way == 0) == _from_torch
		draw_rect(plate, UiTone.ground)
		if chosen:
			UiPage.mark(self, plate)
		UiType.draw_text(self, words[way], Vector2(plate.position.x + 9.0,
			plate.get_center().y - 3.5), UiFont.Cut.TEXT, UiPage.ink(chosen))
