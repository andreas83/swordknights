extends "res://tests/world_runner.gd"
## The machine player for the Comic's pages that are not read from left to right only
## (tests/world_runner.gd hands these to it).
##
## It knows what is printed: the arrow that says which way a row is read (ReadingOrder), a
## pair of scissors standing on a dotted line, a hole where the page has been cut. The
## rest it reads off the floor and the guards, as the other does.

## How far down a floor may be for him to step off without looking for another way.
const DEEP := 9

var _way := 1


func _think() -> int:
	var him := game.player
	_stuck = _stuck + 1 if him.position.distance_to(_last) < 0.2 else 0
	_last = him.position
	_read_the_arrow()
	var hand := _the_hand()
	if hand != null:
		var answer := _answer(hand)
		if answer >= 0:
			return answer
	if him.is_hanging():
		return BIT_UP if _stuck % 8 < 4 else 0
	if not him.is_grounded():
		return _fly()
	var up := _ride()
	if up >= 0:
		return up
	var foe := _in_the_way()
	if foe is Sketch and not (foe as Sketch).inked:
		foe = null
	if foe != null and not peaceful and not _is_past_a_drop(foe) and not _is_on_a_strip():
		_stuck = 0
		return _fight(foe)
	if _is_off_the_beat():
		return 0
	var tool := _by_hand()
	if tool >= 0:
		return tool
	return _walk()


func _read_the_arrow() -> void:
	var page := (game.world as ComicDesign).page
	var read := page.order.way_at(game.level.cell_of(game.player.position - Vector2(0.0, 4.0)))
	if read.x != 0:
		_way = read.x


func _toward() -> int:
	return BIT_RIGHT if _way > 0 else BIT_LEFT


func _back() -> int:
	return BIT_LEFT if _way > 0 else BIT_RIGHT


func _fly() -> int:
	var him := game.player
	_hold -= 1
	if _is_under_a_balloon():
		return BIT_JUMP if _hold > 0 else 0
	if _hold <= 0 and _is_over_the_last_of_it(him.position):
		return _back() if him.velocity.x * _way > 4.0 else 0
	return _toward() | (BIT_JUMP if _hold > 0 else 0)


func _walk() -> int:
	var him := game.player
	var ahead := him.position + Vector2(7.0 * _way, 0.0)
	var over := _drop(him.position + Vector2(1.0 * _way, 0.0))
	if _wall(ahead) or over or _sharp(ahead) or _stuck > 40:
		if over and _soft_landing(ahead) and not _is_balloon_across() \
				and not _is_footing_across():
			return _toward()
		if _before & BIT_JUMP == 0 and _stuck != 41:
			_hold = _long()
			_stuck = 0
			return _toward() | BIT_JUMP
	return _toward()


## A balloon over the gap in front, about as high as he is: worth more than the floor below.
func _is_balloon_across() -> bool:
	var him := game.player.position
	for node: Node in game.entities().get_children():
		var balloon := node as SpeechBalloon
		if balloon == null or absf(balloon.home() - him.y) > 34.0:
			continue
		var off := (balloon.rect().get_center().x - him.x) * _way
		if off > 20.0 and off < 80.0:
			return true
	return false


## Somewhere to stand on the far side of a gap a jump gets over.
func _is_footing_across() -> bool:
	# From a floor that is about to go one climbs as high as one can.
	var most := 2 if _is_on_a_plate() else 1
	for along: int in [2, 3]:
		for up: int in range(most, -2, -1):
			var at := game.player.position + Vector2(along * TILE * _way, 4.0 - up * TILE)
			if _holds(at) and not _holds(at - Vector2(0.0, TILE)):
				return true
	return false


func _is_on_a_plate() -> bool:
	var him := game.player.position
	for node: Node in game.entities().get_children():
		var plate := node as InkPlate
		if plate != null and plate.box().grow(6.0).has_point(him):
			return true
	return false


func _is_under_a_balloon() -> bool:
	var page := (game.world as ComicDesign).page
	return page.order.way_at(game.level.cell_of(
		game.player.position - Vector2(0.0, 4.0))).y < 0


## Where the arrow points up there is a balloon: on it, and wait. -1 where it does not.
func _ride() -> int:
	var him := game.player
	var page := (game.world as ComicDesign).page
	if page.order.way_at(game.level.cell_of(him.position - Vector2(0.0, 4.0))).y >= 0:
		return -1
	for node: Node in game.entities().get_children():
		var balloon := node as SpeechBalloon
		if balloon == null or absf(balloon.rect().get_center().x - him.position.x) > 26.0:
			continue
		if absf(balloon.top - him.position.y) < 2.0:
			return 0 if balloon.stand != SpeechBalloon.Stand.HANGING else -1
		if absf(balloon.home() - him.position.y) > 20.0:
			continue
		if balloon.stand == SpeechBalloon.Stand.SAID:
			var off := balloon.rect().get_center().x - him.position.x
			if absf(off) > 12.0:
				return BIT_RIGHT if off > 0.0 else BIT_LEFT
			_hold = _long()
			return BIT_JUMP if _before & BIT_JUMP == 0 else 0
		return 0
	return -1


## The next floor is one of those that come and go, and it is away, or shaking, or about to.
func _is_off_the_beat() -> bool:
	var him := game.player.position
	for node: Node in game.entities().get_children():
		var plate := node as InkPlate
		if plate == null:
			continue
		var box := plate.box()
		var near := (box.get_center().x - him.x) * _way - box.size.x * 0.5
		if near < -2.0 or near > 14.0 or box.end.y < him.y - 40.0 or box.position.y > him.y + 40.0:
			continue
		if box.size.y > box.size.x:
			return plate.is_there()
		if near < 2.0 and not _holds(him + Vector2(-5.0 * _way, 4.0)):
			# Nothing under his heels: it is the one he has just come down on.
			continue
		return plate.left() < 75
	return false


## Points standing on the floor he is running along.
func _sharp(at: Vector2) -> bool:
	return game.level.kind_at_world(at + Vector2(4.0 * _way, -4.0)) == Tiles.Kind.SPIKES


## What is standing in front of him and wants a sword: -1 for nothing.
func _by_hand() -> int:
	var him := game.player
	for node: Node in game.entities().get_children():
		var piece := node as CutPiece
		if piece != null and piece.stand in [CutPiece.Stand.SNIPPED, CutPiece.Stand.FALLING]:
			var box := piece.box_now().grow_individual(8.0, 0.0, 8.0, 0.0)
			if box.position.y < him.position.y and him.position.x > box.position.x \
					and him.position.x < box.end.x:
				return _back() if him.position.x * _way < box.get_center().x * _way else _toward()
			if absf(box.get_center().x - him.position.x) < 90.0 \
					and absf(box.get_center().y - him.position.y) < 100.0:
				return 0
		var line := node as PencilLine
		if line != null and line.is_running() and _drop(him.position + Vector2(9.0 * _way, 0.0)):
			return 0
		var scissors := node as Scissors
		if scissors == null or scissors.is_used():
			continue
		var off := scissors.box().get_center() - him.position
		if absf(off.y + 8.0) > 12.0 or absf(off.x) > 160.0 or off.x * _way > 26.0:
			continue
		if off.x * _way < -10.0:
			# He has jumped past them. Nothing on this row opens without.
			return _back()
		if int(signf(off.x)) != him.facing and absf(off.x) > 8.0:
			return (BIT_RIGHT if off.x > 0.0 else BIT_LEFT) | BIT_WALK
		return BIT_ATTACK if absf(off.x) < 18.0 else _toward()
	return -1


## Nobody stops to fight on something that is being cut from under him.
func _is_on_a_strip() -> bool:
	var under := game.level.cell_of(game.player.position + Vector2(0.0, 4.0))
	for node: Node in game.entities().get_children():
		if node is CrumblingStone and (node as CrumblingStone).cells.has(under):
			return true
	return false


## Nobody runs into a hole after a guard.
func _is_past_a_drop(foe: Foe) -> bool:
	var from := game.player.position
	var way := signf(foe.global_position.x - from.x)
	var at := 12.0
	while at < absf(foe.global_position.x - from.x) - 4.0:
		if _drop(from + Vector2(at * way, 0.0)):
			return true
		at += 8.0
	return false


func _is_over_the_last_of_it(at: Vector2) -> bool:
	for down: int in range(0, 14):
		var row := at + Vector2(0.0, 4.0 + down * TILE)
		if _holds(row):
			var on := Vector2(22.0 * _way, 0.0)
			return not _holds(row + on) and not _holds(row + on - Vector2(0.0, TILE))
	return false


func _is_over_points(at: Vector2, down: int) -> bool:
	for off: float in [2.0, 18.0]:
		if game.level.kind_at_world(at + Vector2(off * _way, 4.0 + down * TILE)) == Tiles.Kind.SPIKES:
			return true
	return false


func _soft_landing(at: Vector2) -> bool:
	for down: int in DEEP:
		var kind := game.level.kind_at_world(at + Vector2(10.0 * _way, 4.0 + down * TILE))
		if kind in [Tiles.Kind.SPIKES, Tiles.Kind.WATER] or _is_over_points(at, down):
			return false
		if kind in [Tiles.Kind.SOLID, Tiles.Kind.PLATFORM]:
			return true
	return false


## --- the last page ------------------------------------------------------------

func _the_hand() -> PenHand:
	for node: Node in game.get_tree().get_nodes_in_group(PenHand.HAND):
		var hand := node as PenHand
		if hand != null and hand.level == game.level and hand.is_engaged():
			return hand
	return null


## What he does about the hand: out from under it, over what it rules and spills, and at it
## when it sticks. -1 when there is nothing to do about it but what is on the floor.
func _answer(hand: PenHand) -> int:
	var him := game.player
	if him.is_hanging():
		return -1
	var over := _over_the_ink(hand)
	if over >= 0:
		return over
	var off := hand.position.x - him.position.x
	if hand.state in [PenHand.State.AIM, PenHand.State.STAB] \
			and absf(hand.mark.x - him.position.x) < 24.0:
		return _aside(hand, off)
	if hand.open:
		return _at_the_hand(hand, off)
	var foe := _in_the_way()
	if foe is Sketch and (foe as Sketch).inked:
		return -1
	if hand.phase == PenHand.Phase.THE_END and hand.state == PenHand.State.HOVER:
		return _climb(hand)
	for node: Node in game.get_tree().get_nodes_in_group(Foe.GROUP):
		var man := node as Sketch
		if man != null and man.is_alive() and man.inked \
				and absf(man.position.y - him.position.y) < 40.0:
			return BIT_RIGHT if man.position.x > him.position.x else BIT_LEFT
	if hand.phase == PenHand.Phase.THE_END and hand.state == PenHand.State.SIGN:
		# Nobody stands where a letter is coming down.
		return BIT_LEFT if him.position.x > hand.west + 30.0 else 0
	return 0


func _aside(hand: PenHand, off: float) -> int:
	var way := -signf(off) if absf(off) > 1.0 else float(-game.player.facing)
	var at := game.player.position.x
	if at + way * 30.0 < hand.west + 6.0 or at + way * 30.0 > hand.east - 6.0:
		way = -way
	return BIT_RIGHT if way > 0.0 else BIT_LEFT


func _over_the_ink(hand: PenHand) -> int:
	var him := game.player
	var comes: Array[Vector2] = []
	for run: Dictionary in hand.runs:
		comes.append(Vector2(run["x"], float(run["way"])))
	if hand.state == PenHand.State.RULE:
		comes.append(Vector2(hand.position.x, signf(hand.mark.x - hand.position.x)))
	for one: Vector2 in comes:
		var off := (him.position.x - one.x) * one.y
		if off > -8.0 and off < 34.0:
			if him.is_grounded() and _before & BIT_JUMP == 0:
				_hold = _long()
			_hold -= 1
			return (BIT_LEFT if one.y > 0.0 else BIT_RIGHT) | (BIT_JUMP if _hold > 0 else 0)
	return -1


func _at_the_hand(hand: PenHand, off: float) -> int:
	var him := game.player
	var toward := BIT_RIGHT if off > 0.0 else BIT_LEFT
	var up := him.position.y - hand.position.y
	if absf(off) > 30.0:
		return toward
	if int(signf(off)) != him.facing and absf(off) > 2.0:
		return toward | BIT_WALK
	if up > 8.0:
		# It is up on a word, and he is not.
		if him.is_grounded():
			_hold = _long()
			return 0 if _before & BIT_JUMP else toward | BIT_JUMP
		_hold -= 1
		return toward | (BIT_JUMP if _hold > 0 else 0) | (BIT_ATTACK if up < 24.0 else 0)
	return BIT_ATTACK if absf(off) < 26.0 else toward


## Up on the letters, and there he waits.
func _climb(hand: PenHand) -> int:
	var him := game.player
	var middle := (hand.west + hand.east) * 0.5
	for node: Node in game.get_tree().get_nodes_in_group(BigLetter.THE_END):
		var letter := node as BigLetter
		if letter.turn() == 4:
			middle = letter.box().get_center().x
			if him.is_grounded() and him.position.y <= letter.box().position.y + 2.0 \
					and absf(him.position.x - middle) < 20.0:
				return 0
	_way = 1 if middle > him.position.x else -1
	return -1
