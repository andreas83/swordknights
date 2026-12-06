extends GutTest
## The two duel seats stay crimson and sea-green whatever either player wears
## (scripts/duel/fighter_art.gd, scripts/player/character_look.gd).
##
## With one character there is one look, so the guarantee is simpler than it
## was: the stick wears its seat's team colour, and nothing a player can choose
## belongs to either team. The online half: a phone shows its own seat in its
## player's look and the other seat in the look the other phone sent -- or the
## seat's default when none came -- and a look that arrived over the wire is
## held to the same rule, whatever it claims.

const FIGHTER_SCENE := preload("res://scenes/fighter.tscn")
const ONLINE_SCENE := preload("res://scenes/duel_match_online.tscn")
var _store := UserData.at("user://test_duel_seats_distinct.cfg")


func after_each() -> void:
	if FileAccess.file_exists(_store):
		DirAccess.remove_absolute(_store)


func _team(seat: int) -> Array[Color]:
	return [FighterArt.seat_cloth[seat], FighterArt.seat_cloth_dark[seat]]


## Every colour a dressed figure is drawn in: the body's two and the head's.
func _worn(art: PlayerArt) -> Array[Color]:
	var stick := art.costume as StickCostume
	return [art.cloth, art.cloth_dark, stick.head_lit, stick.head_shade]


func test_the_two_teams_share_no_colour() -> void:
	for colour: Color in _team(0):
		assert_false(_team(1).has(colour), "%s is in both teams" % colour.to_html())


func test_the_stick_keeps_each_seat_in_its_colour() -> void:
	var fighter := FIGHTER_SCENE.instantiate() as Fighter
	add_child_autofree(fighter)
	fighter.setup(0, null)
	# In a look that is neither team's anywhere, so that a colour of its own
	# left on the figure would show.
	var look := CharacterLook.from_ids({"outfit": "saffron", "skin": "umber"})
	for seat: int in 2:
		var art := FighterArt.dress(fighter, seat, look)
		for colour: Color in _worn(art):
			assert_true(_team(seat).has(colour),
				"seat %d is its team colour, body and head: %s" % [seat, colour.to_html()])


func test_the_seat_colour_wins_whichever_order_things_happen_in() -> void:
	var fighter := FIGHTER_SCENE.instantiate() as Fighter
	fighter.setup(1, null)
	# Dressed before the fighter is in the tree: _bind() re-imposes the seat.
	var art := FighterArt.dress(fighter, 1, CharacterLook.new())
	add_child_autofree(fighter)
	await wait_process_frames(1)
	assert_eq(art.cloth, FighterArt.seat_cloth[1], "still sea-green once bound")
	assert_true(art.costume is StickCostume, "and still the stick")


func test_online_shows_my_look_on_my_seat_and_theirs_on_theirs() -> void:
	var wardrobe := Wardrobe.open(_store)
	var mine := CharacterLook.new()
	wardrobe.set_look(Wardrobe.PLAYER_ONE, mine)
	wardrobe.save()

	var scene := ONLINE_SCENE.instantiate()
	scene.set("wardrobe_path", _store)
	assert_eq(scene.get("wardrobe_path"), _store, "the seam took")
	add_child_autofree(scene)
	await wait_process_frames(1)

	# In the lobby: nobody is seated, so both seats are their defaults.
	for slot: int in 2:
		assert_true(scene.call("look_for", slot).equals(CharacterLook.new()),
			"lobby seat %d is the default" % slot)

	# Seated as the guest, with no session and so no look from the other side:
	# player one's look goes on seat two -- a phone is one player.
	scene.set("_online", true)
	scene.call("_on_seated", 1)
	assert_true(scene.call("look_for", 1).equals(mine), "my seat wears my look")
	var seats: Array = scene.get_node(^"World/Match").get("seats")
	var art := (seats[1] as DuelSeat).node.get_node(^"FighterArt") as FighterArt
	assert_true(art.costume is StickCostume, "and it was put on")
	assert_eq(art.cloth, FighterArt.seat_cloth[1], "in the seat's colour")

	# Seated as the host with a look received: it goes on seat two, in sea-green,
	# and an unknown figure falls back to the stick.
	var session := NetSession.new()
	session.remote_look = {"figure": "nonsense"}
	scene.set("session", session)
	assert_eq(scene.get("session"), session, "the session took")
	scene.call("_on_seated", 0)
	var theirs: CharacterLook = scene.call("look_for", 1)
	assert_true(theirs.equals(CharacterLook.new()), "a figure that names nothing is the stick")
	assert_true(scene.call("look_for", 0).equals(mine), "and mine is still mine")
	var their_art := (seats[1] as DuelSeat).node.get_node(^"FighterArt") as FighterArt
	assert_eq(their_art.cloth, FighterArt.seat_cloth[1], "in sea-green")
	assert_eq(their_art.cloth_dark, FighterArt.seat_cloth_dark[1], "all of it")
	scene.set("_online", false)
