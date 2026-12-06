extends GutTest
## Walking the wardrobe page (scripts/ui/wardrobe_screen.gd): the page has the
## player and the figure, each player keeps a look of their own, a tap does
## what the stick does, and going back goes back. Against its own file, never
## the real save.
##
## The stick is the only figure, so the figure row has one value. The test
## keeps that row honest: it is shown, it says STICK, and it saves.

const SCENE := preload("res://scenes/wardrobe.tscn")
var _store := UserData.at("user://test_wardrobe_screen.cfg")

var _screen: WardrobeScreen
var _left := 0


func before_each() -> void:
	_remove()
	_left = 0
	_screen = SCENE.instantiate() as WardrobeScreen
	_screen.store_path = _store
	_screen.leave = func() -> void: _left += 1
	add_child_autofree(_screen)


func after_each() -> void:
	_remove()


func _remove() -> void:
	if FileAccess.file_exists(_store):
		DirAccess.remove_absolute(_store)


func _row(id: String) -> int:
	for i: int in _screen.rows().size():
		if String(_screen.rows()[i]["id"]) == id:
			return i
	return -1


func _saved(player: int) -> CharacterLook:
	return Wardrobe.open(_store).look(player)


func test_it_opens_on_player_one_and_the_saved_look() -> void:
	assert_eq(_screen.index(), 0)
	assert_eq(_screen.player(), Wardrobe.PLAYER_ONE)
	assert_eq(_screen.value_text(_row("outfit")), "CRIMSON", "the body is crimson")


func test_only_the_stick_rows_are_on_the_page() -> void:
	var ids: Array[String] = []
	for row: Dictionary in _screen.rows():
		ids.append(String(row["id"]))
	assert_eq(ids, ["player", "outfit", "skin"] as Array[String], "body and head, no more")


func test_each_player_has_a_look_and_player_two_is_the_sea_green_seat() -> void:
	_screen.move(1)
	_screen.adjust(1) # player one: the body steps to EMBER
	_screen.move(-1)
	_screen.adjust(1) # now editing player two
	assert_eq(_screen.player(), Wardrobe.PLAYER_TWO)
	assert_false(_screen.is_open(_row("outfit")), "player two's body is the seat's")
	assert_eq(_screen.value_text(_row("outfit")), "SEA-GREEN")
	var preview := _screen.get_node(^"Preview") as FigurePreview
	assert_eq(preview.cloth, FighterArt.seat_cloth[1], "and the preview shows the seat")
	assert_eq(_saved(Wardrobe.PLAYER_ONE).option("outfit")["id"], "ember",
		"player one kept theirs")


func test_jump_leaves_the_page_with_the_look_saved() -> void:
	_screen.move(1)
	_screen.confirm()
	assert_eq(_saved(Wardrobe.PLAYER_ONE).figure, CharacterLook.Figure.STICK,
		"the look is on disk before leaving")
	_screen.back()
	assert_eq(_left, 1, "sword goes back")


func test_a_tap_on_the_body_row_selects_it() -> void:
	await wait_process_frames(2) # the rows are laid out by the first draw
	var figure := _row("outfit")
	var value := _screen._value_rects[figure]
	assert_true(_screen._row_rects[figure].has_area(), "the rows were drawn")
	assert_true(_screen.tap(Vector2(value.end.x - 2.0, value.get_center().y)))
	assert_eq(_screen.index(), figure, "the tap selected the row")
	assert_false(_screen.tap(Vector2(-50.0, -50.0)), "a tap elsewhere is not a row's")


func test_the_rows_stay_clear_of_the_thumb_buttons() -> void:
	await wait_process_frames(2)
	var safe := UiLayout.safe(_screen.size)
	# TouchControls: JUMP at (right - 34, bottom - 34) r 24, SWORD at
	# (right - 82, bottom - 22) r 19, each with HIT_PADDING around it.
	var buttons: Array[Vector3] = [
		Vector3(safe.end.x - 34.0, safe.end.y - 34.0, 24.0 + TouchControls.HIT_PADDING),
		Vector3(safe.end.x - 82.0, safe.end.y - 22.0, 19.0 + TouchControls.HIT_PADDING),
	]
	for rect: Rect2 in _screen._row_rects:
		for b: Vector3 in buttons:
			var near := Vector2(clampf(b.x, rect.position.x, rect.end.x),
				clampf(b.y, rect.position.y, rect.end.y))
			assert_gt(near.distance_to(Vector2(b.x, b.y)), b.z,
				"row %s is clear of a thumb button" % rect)


## The caption stands beside the arch now that the list is three rows. Under
## six it sat below the sill, where it could run on as far as it liked; cut to
## three it ran behind the arch, the end of every line lost in it, and nothing
## here could see a line of text. So: for every row of both players it stops
## short of the niche -- at each width the page is laid out for
## (tests/ui_layout_test.gd), because the width decides the room beside the
## arch, and a phrasing that fits one does not fit the next: at 240 units,
## a tablet, three of the four ran on into it.
func test_the_caption_stops_short_of_the_arch() -> void:
	for wide: float in [240.0, 320.0, 440.0]:
		var screen := _screen_at(wide)
		for player: int in 2:
			for step: int in screen.rows().size():
				screen.move(1)
				await wait_process_frames(2)
				var caption := screen.caption_rect()
				assert_gt(caption.size.x, 0.0, "a caption is drawn")
				assert_false(caption.intersects(screen.niche_rect()),
					"%d wide, player %d, row %d: the caption is clear of the arch" % [
						int(wide), player + 1, screen.index()])
			screen.move(_row("player") - screen.index())
			screen.adjust(1)


## The page on a screen `wide` units across: in a frame of that size, which
## its anchors fill. (A size set on the page itself is one the engine
## overrides, and says so as an error.)
func _screen_at(wide: float) -> WardrobeScreen:
	var frame := Control.new()
	frame.size = Vector2(wide, 180.0)
	add_child_autofree(frame)
	var screen := SCENE.instantiate() as WardrobeScreen
	screen.store_path = _store
	screen.leave = func() -> void: pass
	frame.add_child(screen)
	return screen
