extends GutTest
## The two duel seats stay crimson and sea-green whatever either player wears
## (scripts/duel/fighter_art.gd, scripts/player/character_look.gd).
##
## The body is the seat's, always. The head is the player's, and that is safe
## for two reasons this holds apart: a skin is no team's colour, so a duel can
## draw the one a player chose on either seat; and the one head that is a
## side's colour -- crimson, the look's default -- is repainted in the seat's,
## so it is never the other team's. Together: no seat ever wears a colour of
## the other's, in any look there is. The online half: a phone shows its own
## seat in its player's look and the other seat in the look the other phone
## sent -- or the seat's default when none came -- and a look that arrived
## over the wire is held to the same rule, whatever it claims.

const FIGHTER_SCENE := preload("res://scenes/fighter.tscn")
const ONLINE_SCENE := preload("res://scenes/duel_match_online.tscn")
var _store := UserData.at("user://test_duel_seats_distinct.cfg")


func after_each() -> void:
	if FileAccess.file_exists(_store):
		DirAccess.remove_absolute(_store)


func _team(seat: int) -> Array[Color]:
	return [FighterArt.seat_cloth[seat], FighterArt.seat_cloth_dark[seat]]


func _head(art: PlayerArt) -> Array[Color]:
	var stick := art.costume as StickCostume
	return [stick.head_lit, stick.head_shade]


## Every colour a dressed figure is drawn in: the body's two and the head's.
func _worn(art: PlayerArt) -> Array[Color]:
	var out: Array[Color] = [art.cloth, art.cloth_dark]
	out.append_array(_head(art))
	return out


func _fighter() -> Fighter:
	var fighter := FIGHTER_SCENE.instantiate() as Fighter
	add_child_autofree(fighter)
	fighter.setup(0, null)
	return fighter


func test_the_two_teams_share_no_colour() -> void:
	for colour: Color in _team(0):
		assert_false(_team(1).has(colour), "%s is in both teams" % colour.to_html())


## What lets a duel draw a skin at all. A skin added in a team's colour would
## put that team's colour on the other seat's shoulders.
func test_a_skin_is_no_teams_colour_and_the_sides_head_is_crimson() -> void:
	var sides := 0
	for skin: Dictionary in CharacterLook.skins:
		var colours: Array[Color] = [skin["lit"], skin["shade"]]
		if bool(skin.get("team", false)):
			sides += 1
			assert_eq(colours, _team(0), "the side's head is the adventure's crimson")
			continue
		for colour: Color in colours:
			for seat: int in 2:
				assert_false(_team(seat).has(colour),
					"%s is seat %d's %s" % [skin["id"], seat, colour.to_html()])
	assert_eq(sides, 1, "one head is a side's colour, and the rest are skins")


func test_the_body_is_the_seats_whatever_the_look() -> void:
	var fighter := _fighter()
	for outfit: Dictionary in CharacterLook.outfits:
		var look := CharacterLook.from_ids({"outfit": outfit["id"], "skin": "umber"})
		for seat: int in 2:
			var art := FighterArt.dress(fighter, seat, look)
			assert_eq([art.cloth, art.cloth_dark] as Array[Color], _team(seat),
				"seat %d in %s is its team's body" % [seat, outfit["id"]])


## The player's choice shows: the skin they chose is the head a duel draws,
## in the crimson seat and in the sea-green.
func test_a_skin_is_kept_on_either_seat() -> void:
	var fighter := _fighter()
	var kept := 0
	for skin: Dictionary in CharacterLook.skins:
		if bool(skin.get("team", false)):
			continue
		var look := CharacterLook.from_ids({"skin": skin["id"]})
		for seat: int in 2:
			var art := FighterArt.dress(fighter, seat, look)
			assert_eq(_head(art), [skin["lit"], skin["shade"]] as Array[Color],
				"seat %d keeps the %s head" % [seat, skin["id"]])
			kept += 1
	assert_gt(kept, 0, "there are skins to keep")


func test_a_head_in_a_sides_colour_is_the_seats() -> void:
	var fighter := _fighter()
	for seat: int in 2:
		var dressed := FighterArt.dress(fighter, seat, CharacterLook.new())
		assert_eq(_head(dressed), _team(seat), "seat %d, the look's crimson head" % seat)
	# And with no look at all: a fighter the scene dressed by setting `seat`.
	var bare := FIGHTER_SCENE.instantiate() as Fighter
	add_child_autofree(bare)
	bare.setup(1, null)
	var art := FighterArt.dress(bare, 1)
	assert_eq(_head(art), _team(1), "a fighter in no look is its seat's, head and all")


## The guarantee itself, over every look a wardrobe or a handshake can name.
func test_no_seat_wears_a_colour_of_the_other_team() -> void:
	var fighter := _fighter()
	var looks := 0
	for outfit: Dictionary in CharacterLook.outfits:
		for skin: Dictionary in CharacterLook.skins:
			var look := CharacterLook.from_ids({"outfit": outfit["id"], "skin": skin["id"]})
			looks += 1
			for seat: int in 2:
				var art := FighterArt.dress(fighter, seat, look)
				for colour: Color in _worn(art):
					assert_false(_team(1 - seat).has(colour),
						"seat %d in %s and %s wears the other team's %s" % [
							seat, outfit["id"], skin["id"], colour.to_html()])
	assert_eq(looks, CharacterLook.outfits.size() * CharacterLook.skins.size())


func test_the_seat_wins_whichever_order_things_happen_in() -> void:
	# Dressed before the fighter is in the tree: _bind() puts the seat on again,
	# and must again leave a skin alone and repaint a side's head.
	for id: String in ["sand", "crimson"]:
		var fighter := FIGHTER_SCENE.instantiate() as Fighter
		fighter.setup(1, null)
		var look := CharacterLook.from_ids({"skin": id})
		var art := FighterArt.dress(fighter, 1, look)
		add_child_autofree(fighter)
		await wait_process_frames(1)
		assert_eq(art.cloth, FighterArt.seat_cloth[1], "still sea-green once bound")
		assert_true(art.costume is StickCostume, "and still the stick")
		var head: Array[Color] = [look.option("skin")["lit"], look.option("skin")["shade"]]
		assert_eq(_head(art), _team(1) if look.has_team_head() else head,
			"the %s head is what it was before the fighter bound" % id)


func test_online_shows_my_look_on_my_seat_and_theirs_on_theirs() -> void:
	var wardrobe := Wardrobe.open(_store)
	var mine := CharacterLook.from_ids({"outfit": "saffron", "skin": "sand"})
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
	assert_eq(_head(art), [Palette.light_soft, Palette.light_warm] as Array[Color],
		"with the head I chose")

	# Seated as the host with a look received: it goes on seat two, in sea-green,
	# and an unknown figure falls back to the stick. It asks for the crimson
	# head, which is the host's team's: on seat two that head is sea-green.
	var session := NetSession.new()
	session.remote_look = {"figure": "nonsense", "skin": "crimson"}
	scene.set("session", session)
	assert_eq(scene.get("session"), session, "the session took")
	scene.call("_on_seated", 0)
	var theirs: CharacterLook = scene.call("look_for", 1)
	assert_true(theirs.equals(CharacterLook.new()), "a figure that names nothing is the stick")
	assert_true(scene.call("look_for", 0).equals(mine), "and mine is still mine")
	var their_art := (seats[1] as DuelSeat).node.get_node(^"FighterArt") as FighterArt
	assert_eq(their_art.cloth, FighterArt.seat_cloth[1], "in sea-green")
	assert_eq(their_art.cloth_dark, FighterArt.seat_cloth_dark[1], "all of it")
	assert_eq(_head(their_art), _team(1), "and no crimson head came over the wire")
	scene.set("_online", false)
