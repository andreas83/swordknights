extends GutTest
## A thrust must be seen by the player it is made at, whichever phone hosts.
##
## The guest runs ahead of the host, so its own thrusts reach the host in time and are
## drawn there whole. The host's reach the guest inside a correction, already several
## frames old -- and the sword is out for four. Found by the owner, between a browser and
## a phone: one of the two never saw the other's sword go out. LateThrust is the cure.
##
## Two of the real online scene over a loopback link, in real physics frames, and what is
## counted is what each figure draws and not what its fighter says.

const SCENE := "res://scenes/duel_match_online.tscn"
## Long enough for one thrust to be made, sent and drawn.
const WATCHED := 60


## Presses the button, and looks at both screens. The scenes are its children, so it looks
## before they step: at what the frame before left standing.
class Wire:
	extends Node

	var fights: Array[DuelMatch] = []
	## The seat that presses attack, and the frame of its own match it does so on.
	var attacker := 0
	var press_at := -1
	## By screen: frames the attacker's sword was drawn at its full reach, and the frame
	## of the thrust its fighter was first seen on, 0 if it never was.
	var drawn: Array[int] = [0, 0]
	var first: Array[int] = [0, 0]
	## Frames either screen drew something in place of its fighter's own state.
	var stood_in: Array[int] = [0, 0]
	var on := false

	func bits(seat: int) -> int:
		var at := fights[seat].frame
		return PlayerInput.BIT_ATTACK if seat == attacker and press_at >= 0 \
			and at >= press_at and at < press_at + 4 else 0

	func _physics_process(_delta: float) -> void:
		if not on:
			return
		_look()

	func _look() -> void:
		for screen: int in 2:
			var fighter := fights[screen].seats[attacker].node as Fighter
			if fighter.state == Fighter.State.THRUSTING and first[screen] == 0:
				first[screen] = fighter.state_frame
			var art := fighter.get_node("FighterArt") as FighterArt
			if is_equal_approx(art._blade_local().size.x, fighter.tuning.blade_reach):
				drawn[screen] += 1
			if art.swing > 0:
				stood_in[screen] += 1


func _thrust(attacker: int, latency: int) -> Wire:
	var wire := Wire.new()
	add_child_autofree(wire)
	var ends := LoopbackTransport.pair(7)
	for seat: int in 2:
		var scene := (load(SCENE) as PackedScene).instantiate()
		var store := UserData.at("user://test_thrust_seen_%d.cfg" % seat)
		scene.set("wardrobe_path", store)
		scene.set("choice_path", store)
		wire.add_child(scene)
		assert_true(scene.call("use_strip", DuelStrips.TUG), "the match builds")
		wire.fights.append(scene.get("fight") as DuelMatch)
		ends[seat].latency_frames = latency
		var session := NetSession.new()
		session.local_input = wire.bits.bind(seat)
		session.handshake_complete.connect(Callable(scene, "_on_seated"))
		scene.set("session", session)
		session.start(ends[seat], wire.fights[seat], seat == 0)
		scene.set("_online", true)
	wire.attacker = attacker
	wire.on = true
	var guard := 0
	while wire.fights[1].phase != DuelMatch.Phase.FIGHTING and guard < 600:
		await wait_physics_frames(1)
		guard += 1
	# A second for the guest to have found its lead over the host.
	await wait_physics_frames(60)
	wire.press_at = wire.fights[attacker].frame + 2
	await wait_physics_frames(WATCHED)
	wire.on = false
	return wire


func test_both_players_see_the_others_sword_go_out() -> void:
	var live := DuelTuning.new().thrust_active
	for latency: int in [0, 3, 6]:
		for attacker: int in 2:
			var wire := await _thrust(attacker, latency)
			var what := "%d frames each way, seat %d's thrust" % [latency, attacker]
			gut.p("%s: first seen on frame %s, sword out for %s" % [what, wire.first, wire.drawn])
			for screen: int in 2:
				assert_between(wire.drawn[screen], live, live + 1,
					"%s has the sword out for its %d frames on screen %d" % [what, live, screen])
			assert_eq(wire.stood_in[attacker], 0,
				"%s is drawn as the fighter has it on the screen that made it" % what)
			assert_eq(wire.stood_in[0], 0, "%s: and the host is never behind" % what)
			if attacker == 0 and latency == 6:
				assert_eq(wire.first[1], 0,
					"and the guest's fighter was never seen thrusting, or nothing was tested")
