extends GutTest
## A theme is a ramp, the atlas baked from it and a recipe (scripts/core/
## game_theme.gd), and GameTheme.use() sets all of it or none.
##
## Held here: every theme in the catalogue is whole -- its files are there,
## its ramp is a whole ramp, its recipe names only tones and silhouettes that
## exist, and its atlas is the reference's shape, because the TileSet's
## collision and custom data are laid over the reference's cells and a theme
## repaints the cells without moving them. And that use() changes the ramp,
## the atlas and the skyline together, refuses a theme it does not know with
## nothing changed, and reset() puts the reference back.
##
## The run's hook fails a test that ends themed (tests/death_watch.gd);
## after_each puts the reference back so that none of these does.

const SKYLINES: Array[StringName] = [&"domes", &"towers"]


func after_each() -> void:
	GameTheme.reset()


func _atlas_in_use() -> Texture2D:
	return (Level.TILE_SET.get_source(0) as TileSetAtlasSource).texture


func test_every_theme_in_the_catalogue_is_whole() -> void:
	assert_has(GameTheme.CATALOGUE, GameTheme.REFERENCE, "the reference is a theme")
	var reference := (load("res://assets/tiles.png") as Texture2D).get_size()
	for id: StringName in GameTheme.ids():
		var entry: Dictionary = GameTheme.CATALOGUE[id]
		var atlas := load(String(entry["atlas"])) as Texture2D
		assert_not_null(atlas, "%s: its atlas loads" % id)
		if atlas != null:
			assert_eq(atlas.get_size(), reference,
				"%s: its atlas has the reference's cells, which the TileSet is laid over" % id)
		assert_has(SKYLINES, entry["skyline"], "%s: a skyline ParallaxSky can build" % id)
		var sky: Array = entry["sky"]
		assert_true(sky.is_empty() or sky.size() == Palette.SKY_OFFSETS.size(),
			"%s: no bands of its own, or all four" % id)
		for band: StringName in sky:
			assert_has(Palette.TONES, band, "%s: a sky band is a tone of the palette" % id)
		assert_true(GameTheme.use(id), "%s: and it can be used" % id)
		assert_eq(GameTheme.current, id)


func test_using_a_theme_sets_its_ramp_its_atlas_and_its_skyline() -> void:
	var reference_atlas := _atlas_in_use()
	var reference_ink := Palette.ink
	assert_true(GameTheme.use(&"city_night"))
	assert_false(GameTheme.is_reference())
	assert_ne(Palette.ink, reference_ink, "the ramp is the city's")
	assert_eq(_atlas_in_use().resource_path, "res://themes/city_night/tiles.png",
		"the one TileSet draws the city's atlas")
	var sky := ParallaxSky.new()
	add_child_autofree(sky)
	var block: Dictionary = sky._layers[0][0]
	assert_true(block.has("lights"), "and the skyline is built of lit towers")
	GameTheme.reset()
	assert_true(GameTheme.is_reference(), "reset is the reference again")
	assert_eq(_atlas_in_use(), reference_atlas, "with its atlas")
	assert_eq(Palette.ink, reference_ink, "and its ramp")


func test_the_reference_skyline_has_no_towers_in_it() -> void:
	var sky := ParallaxSky.new()
	add_child_autofree(sky)
	var house: Dictionary = sky._layers[0][0]
	assert_false(house.has("lights"), "the Alcazar keeps its domes")


func test_the_shadow_solve_reads_the_atlas_of_the_theme_in_use() -> void:
	var before := Level.atlas_image()
	GameTheme.use(&"city_night")
	var city := Level.atlas_image()
	assert_ne(city.get_data(), before.get_data(),
		"a rail there is not shaped as a balustrade here, and casts its own shadow")
	GameTheme.reset()
	assert_eq(Level.atlas_image().get_data(), before.get_data(), "and back")


func test_a_theme_there_is_none_of_is_refused_with_nothing_changed() -> void:
	var atlas := _atlas_in_use()
	assert_false(GameTheme.use(&"atlantis"))
	assert_push_error("no theme 'atlantis'")
	assert_true(GameTheme.is_reference())
	assert_eq(_atlas_in_use(), atlas)
