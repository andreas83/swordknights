extends GutTest
## The credits: a page of the title screen (scripts/ui/credits_page.gd) that
## names who made the game, and what two licences ask to have named.

const MENU := preload("res://scenes/menu.tscn")

var _opened: Array[String] = []


func before_each() -> void:
	_opened.clear()


func after_each() -> void:
	for action: String in ["jump", "attack"]:
		Input.action_release(action)


func test_the_duel_is_the_first_row_and_the_cursor_is_on_it() -> void:
	var menu := await _menu()
	assert_eq(String(menu.rows()[0]["id"]), "duel", "the duel tops the title screen")
	assert_eq(menu.index(), 0, "and is what JUMP opens")


func test_the_page_names_the_makers_and_what_the_licences_ask() -> void:
	var said := ""
	for entry: Dictionary in CreditsPage.ENTRIES:
		said += "%s %s\n" % [entry["role"], entry["name"]]
	for owed: String in ["MOVING-BYTES.AT", "CLAUDE", "GODOT", "GPL", "GITHUB.COM/"]:
		assert_string_contains(said, owed)


func test_every_line_fits_the_narrowest_screen() -> void:
	for entry: Dictionary in CreditsPage.ENTRIES:
		var cut := UiFont.Cut.MICRO if entry.get("small", false) else UiFont.Cut.TEXT
		assert_lt(UiFont.width(String(entry["name"]), cut),
			UiLayout.content(Vector2(240.0, 180.0)).size.x, "%s, at 4:3" % entry["name"])


## SWORD opens a row on the title and goes back from a page, so the press that
## opened this one must not close it too.
func test_sword_opens_it_and_the_next_sword_closes_it() -> void:
	var menu := await _menu()
	var page := _page(menu)
	menu.move(_row_of(menu, MenuScene.CREDITS_ID) - menu.index())
	Input.action_press("attack")
	await wait_process_frames(3)
	assert_true(page.visible, "the press that opened it left it open")
	Input.action_release("attack")
	await wait_process_frames(2)
	Input.action_press("attack")
	await wait_process_frames(3)
	assert_false(page.visible, "the next one goes back")
	assert_eq(_opened, [] as Array[String], "and nothing was sent to the browser")


func test_only_a_tap_on_the_makers_name_opens_the_site() -> void:
	var menu := await _menu()
	var page := _page(menu)
	assert_false(page.tap(Vector2(160.0, 60.0)), "a hidden page takes no taps")
	page.open()
	await wait_process_frames(3)
	assert_true(page.site_rect().has_area(), "the name has a place to tap")
	assert_false(page.tap(page.site_rect().end + Vector2(4.0, 4.0)), "beside it is nothing")
	assert_true(page.tap(page.site_rect().get_center()))
	assert_eq(_opened, [CreditsPage.SITE] as Array[String], "once, to the maker's site")


func test_androids_back_closes_the_page_and_not_the_app() -> void:
	var menu := await _menu()
	var quits := [0]
	menu.quit_app = func() -> void: quits[0] += 1
	_page(menu).open()
	menu.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_page(menu).visible, "one step back")
	assert_eq(quits[0], 0, "and only one")


func _menu() -> MenuScene:
	var menu := MENU.instantiate() as MenuScene
	menu.quit_app = func() -> void: pass
	add_child_autofree(menu)
	await wait_process_frames(3)
	(menu.get_node(^"GoreNote") as GoreNote).visible = false
	_page(menu).opener = func(url: String) -> void: _opened.append(url)
	return menu


func _page(menu: MenuScene) -> CreditsPage:
	return menu.get_node(^"CreditsPage") as CreditsPage


func _row_of(menu: MenuScene, id: String) -> int:
	for row: int in menu.rows().size():
		if String(menu.rows()[row]["id"]) == id:
			return row
	return -1
