class_name Crier
extends Patrol
## The Crier: a guard with a megaphone who has been told to keep the noise up.
##
## He breathes in for the length of every raise in the game, and what comes out is a word
## (ShoutedWord) that flies along the floor at the height of a head. Duck it, jump it, or
## send it back. What it hits is a wall, sooner or later, and there it sticks: a word on a
## wall is a step (ComicWord), for as long as it takes to fade.
##
## So he is a danger in a corridor and a ladder under a ledge, and it is the same shout.
## Two hearts, and nothing in his hand for whoever has come close: he breathes in all the
## same, and that is the opening.

const RANGE := 9.0 * 16.0
## Between the end of one shout and the next breath.
const HOARSE := 1.1
const MOUTH := 19.0
## How finely his line of sight is walked.
const TILE_STEP := 8.0
const SHOUTS: Array[String] = ["HEY!", "STOP!", "YOU!", "BOO!", "SHOO!"]

var _hoarse := 0.0
var _shouts := 0


func _init() -> void:
	worth = 5
	struck.connect(_shout)


func is_dangerous() -> bool:
	return false


## Nothing of his own to be parried: his word is.
func strike_rect() -> Rect2:
	return Rect2()


func tick(delta: float, grounded: bool, pull: float = Tuning.GRAVITY) -> void:
	_hoarse = maxf(0.0, _hoarse - delta)
	super(delta, grounded, pull)


## He starts from further away than a sword does, and only at somebody who is on the page
## with him: a shout from outside the picture is a death nobody could read.
func gap_to(rect: Rect2) -> float:
	var gap := super(rect)
	if rect != target_rect or gap <= 0.0:
		return gap
	if _hoarse > 0.0:
		return INF
	return maxf(0.0, gap - RANGE + ENGAGE_GAP) if _sees(rect) else INF


func _sees(rect: Rect2) -> bool:
	if not is_inside_tree():
		return true
	if not CameraView.rect_for(self).encloses(bounds()):
		return false
	var y := global_position.y - MOUTH
	var x := global_position.x
	while level != null and absf(x - rect.get_center().x) > TILE_STEP:
		if level.is_solid_at(Vector2(x, y)):
			return false
		x += facing * TILE_STEP
	return true


func _shout() -> void:
	_hoarse = HOARSE
	var word := ShoutedWord.new()
	word.word = SHOUTS[_shouts % SHOUTS.size()]
	_shouts += 1
	word.position = global_position + Vector2(facing * 12.0, -MOUTH)
	word.velocity = Vector2(facing * ShoutedWord.SPEED, 0.0)
	launch(word)
	cue.emit(&"honk", {"pitch": 0.6, "volume_db": -4.0})
