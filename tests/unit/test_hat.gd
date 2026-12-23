extends GutTest
## Gerald's helmet: on nobody's list until he is home, then a row of its own in
## the wardrobe, kept, drawn on the figure, and sent to the other phone.

const SCENE := preload("res://scenes/wardrobe.tscn")

var _store := UserData.at("user://test_hat.cfg")


func before_each() -> void:
	_forget()


func after_each() -> void:
	_forget()


func _forget() -> void:
	for path: String in [_store, UserData.at(Deeds.PATH)]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _open() -> WardrobeScreen:
	var screen := SCENE.instantiate() as WardrobeScreen
	screen.store_path = _store
	add_child_autofree(screen)
	return screen


func test_the_wardrobe_says_nothing_of_it_before() -> void:
	for row: Dictionary in _open().rows():
		assert_ne(row["id"], "hat")


func test_once_found_it_is_put_on_and_kept() -> void:
	Deeds.record(Deeds.GERALD_HOME)
	var screen := _open()
	var row := screen.rows().size() - 1
	assert_eq(screen.rows()[row]["id"], "hat")
	screen.move(-1)
	assert_eq(screen.index(), row)
	assert_eq(screen.value_text(row), "NONE")
	screen.adjust(1)
	assert_eq(screen.value_text(row), "GERALD'S")
	var saved := Wardrobe.open(_store).look(Wardrobe.PLAYER_ONE)
	assert_eq(saved.option("hat")["id"], "guard")
	var art := PlayerArt.new()
	saved.dress(art)
	assert_eq((art.costume as StickCostume).hat, "guard")
	art.free()


func test_the_other_phone_is_told() -> void:
	var look := CharacterLook.from_ids({"hat": "guard"})
	var heard := NetProtocol.decode(NetProtocol.hello(1, "A", look.to_ids()))
	assert_eq((heard["look"] as Dictionary).get("hat"), "guard")
