class_name MenuWall
extends Control
## The wall behind a page, and the pictures on it.
##
## The page says what hangs where (hang()), every frame if it likes; the wall fetches
## a picture on the engine's loading thread the first time it is asked for, keeps
## showing what was there until the new one has arrived, and fades from one to the
## other. So the page is there and can be used before its first picture is, and a
## step through the list never waits for a file.
##
## It is a page's first child and drawn behind it, so that the page draws words and
## nothing else. The pictures are let go with it: nothing of the menu stays in memory
## while somebody plays.

const FADE := 0.18

var _loaded: Dictionary = {}
var _asked: Dictionary = {}
## Each `{"place": String, "path": String, "rect": Rect2, "light": float, "zoom": float,
## "focus": Vector2}`, the last two only where a page wants its own.
var _now: Array[Dictionary] = []
var _before: Array[Dictionary] = []
var _fade := 1.0


## Puts a wall behind `page`.
static func install(page: Control) -> MenuWall:
	var wall := MenuWall.new()
	wall.name = "Wall"
	page.add_child(wall)
	page.move_child(wall, 0)
	return wall


func _ready() -> void:
	# With its offsets: a page already laid out would keep a new child at no size.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)


## One picture for hang(): `place` (MenuPictures) in `rect`, `light` from 0 to 1.
static func picture(place: String, rect: Rect2, light: float = 1.0,
		theme: StringName = GameTheme.current) -> Dictionary:
	return {"place": place, "path": MenuPictures.path(place, theme), "rect": rect,
		"light": light}


## `places` side by side across `rect`, with a hairline of wall between them.
static func slices(places: Array[String], rect: Rect2, light: float = 1.0,
		theme: StringName = GameTheme.current) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var wide := (rect.size.x - places.size() + 1.0) / maxf(1.0, places.size())
	for i: int in places.size():
		out.append(picture(places[i], Rect2(rect.position.x + i * (wide + 1.0),
			rect.position.y, wide, rect.size.y), light, theme))
	return out


## Shows `pictures` from now on. The same ones somewhere else, or in another light,
## are moved at once; others are faded to.
func hang(pictures: Array[Dictionary]) -> void:
	if pictures == _now:
		return
	if _paths(pictures) != _paths(_now):
		if _fade >= 1.0 or _before.is_empty():
			_before = _now
		_fade = 0.0
	_now = pictures
	queue_redraw()


func hanging() -> Array[Dictionary]:
	return _now


## Whether everything asked for is up and nothing is moving: for a screenshot.
func is_still() -> bool:
	return _fade >= 1.0


## Fetches a picture before it is wanted, so that the first step to it is not a wait.
func expect(path: String) -> void:
	_fetch(path)


func _process(delta: float) -> void:
	if _fade >= 1.0 or not _now.all(_is_here):
		return
	_fade = minf(1.0, _fade + delta / FADE)
	if _fade >= 1.0:
		_before = []
	queue_redraw()


func _is_here(wanted: Dictionary) -> bool:
	return String(wanted["path"]) == "" or _fetch(wanted["path"]) != null


## The picture at `path` if it has been loaded; asks for it if it has not.
func _fetch(path: String) -> Texture2D:
	if _loaded.has(path):
		return _loaded[path]
	if path == "":
		return null
	if not _asked.has(path):
		_asked[path] = true
		ResourceLoader.load_threaded_request(path)
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return null
	_loaded[path] = ResourceLoader.load_threaded_get(path) as Texture2D
	return _loaded[path]


static func _paths(of: Array[Dictionary]) -> Array:
	return of.map(func(one: Dictionary) -> String: return one["path"])


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTone.ground)
	# What was there stays whole under what is coming, or the wall would show through
	# both halfway.
	_draw_all(_before, 1.0 if not _now.is_empty() else 1.0 - _fade)
	_draw_all(_now, _fade)


func _draw_all(pictures: Array[Dictionary], strength: float) -> void:
	if strength <= 0.0:
		return
	for one: Dictionary in pictures:
		var image: Texture2D = _loaded.get(one["path"])
		if image == null:
			continue
		var rect: Rect2 = one["rect"]
		var light: float = one["light"]
		draw_texture_rect_region(image, rect, MenuPictures.crop(image.get_size(),
			rect.size, one.get("zoom", 1.0),
			one.get("focus", MenuPictures.focus(one["place"]))),
			Color(light, light, light, strength))
