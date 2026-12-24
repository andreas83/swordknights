extends GutTest
## The navigation's pictures and its tones (scripts/ui/menu_pictures.gd, menu_wall.gd,
## ui_tone.gd).
##
## Held here: every place a page can choose has a picture, in every theme it is drawn in,
## of the size the wall expects; a slice of it stays inside it and holds the prince; the
## wall shows a picture without waiting for it; and the navigation's tones are not the
## theme's, which is the whole reason there are two sets.

const SIZE := Vector2(1280.0, 720.0)

var _wall: MenuWall


func test_every_place_has_a_picture_in_every_theme() -> void:
	var seen := 0
	for theme: StringName in GameTheme.ids():
		for place: String in _places():
			var path := MenuPictures.path(place, theme)
			assert_ne(path, "", "%s has a picture in %s" % [place, theme])
			if path == "":
				continue
			seen += 1
			assert_eq((load(path) as Texture2D).get_size(), SIZE, path)
	assert_gt(seen, 20, "and there was something to look at")


func test_a_place_that_is_not_there_has_none() -> void:
	assert_eq(MenuPictures.path("nowhere"), "")


func test_a_theme_has_its_own_picture_and_a_world_does_not() -> void:
	assert_ne(MenuPictures.path("sun_terrace", &"alcazar"),
		MenuPictures.path("sun_terrace", &"city_night"))
	assert_eq(MenuPictures.path("moon", &"alcazar"), MenuPictures.path("moon", &"city_night"))


func test_a_slice_stays_in_the_picture_and_holds_its_focus() -> void:
	for place: String in _places():
		for room: Vector2 in [Vector2(28.0, 98.0), Vector2(136.0, 180.0), Vector2(236.0, 180.0)]:
			for zoom: float in [1.0, 1.25]:
				var part := MenuPictures.crop(SIZE, room, zoom, MenuPictures.focus(place))
				assert_true(Rect2(Vector2.ZERO, SIZE).grow(0.1).encloses(part),
					"%s in %s" % [place, room])
				assert_almost_eq(part.size.aspect(), room.aspect(), 0.01, "not stretched")
				assert_true(part.grow(0.1).has_point(MenuPictures.focus(place) * SIZE),
					"%s keeps its focus in %s" % [place, room])


func test_every_place_says_where_to_look() -> void:
	for place: String in _places():
		assert_true(MenuPictures.FOCUS.has(place), "%s has a focus" % place)


func test_the_wall_asks_for_a_picture_and_does_not_wait() -> void:
	var page := Control.new()
	add_child_autofree(page)
	page.size = Vector2(320.0, 180.0)
	_wall = MenuWall.install(page)
	assert_eq(_wall.size, page.size, "it fills the page it is hung in")
	_wall.hang([MenuWall.picture("comic", Rect2(184.0, 0.0, 136.0, 180.0))] as Array[Dictionary])
	assert_false(_wall.is_still(), "not there in the frame it is asked for")
	await wait_until(_wall.is_still, 10.0)
	assert_true(_wall.is_still(), "and there soon after")


func test_random_shows_every_strip_and_a_strip_only_itself() -> void:
	assert_eq(MenuPictures.strips(DuelStrips.RANDOM).size(), DuelStrips.IDS.size())
	assert_eq(MenuPictures.strips("well"), ["strip_well"] as Array[String])


func test_the_navigation_keeps_its_tones_in_every_theme() -> void:
	var before := UiTone.ground
	var ramp := Palette.ink
	GameTheme.use(&"city_night")
	var night := Palette.ink
	assert_eq(UiTone.ground, before, "the wall is the wall")
	GameTheme.reset()
	assert_ne(ramp, night, "while the theme's own ink did change")


## Every place any page can put on the wall.
func _places() -> Array[String]:
	var out: Array[String] = [MenuPictures.ENDLESS]
	out.append_array(MenuPictures.strips(DuelStrips.RANDOM))
	for journey: StringName in [Campaign.LAST_LIGHT, Campaign.LONG_WAY, &"comic", &"china"]:
		for entry: Dictionary in Campaign.entries_of(journey):
			out.append(String(entry["id"]))
	return out
