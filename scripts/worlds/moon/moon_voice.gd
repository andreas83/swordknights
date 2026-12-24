class_name MoonVoice
extends HudSkin
## The Moon's display: a voice that says what the picture does not show, and nothing else.
##
## There are no hearts in the corner and no count, so what a player has to know is said in
## plain words, and at once: where he is, how many hearts are left, how many relics he has.
## It does not remark on anything, on a kill least of all. One line stays until it is over
## or until something more important happens; being hurt is.

const HOLD := 3.4
const TYPE := 0.028

const START: Array[String] = ["THIS IS THE MOON.", "YOU WEIGH LESS HERE."]
const HURT := {
	2: ["TWO HEARTS LEFT."],
	1: ["ONE HEART LEFT."],
}
const HOME: Array[String] = ["HE IS ON HIS WAY HOME."]

var said: Array[String] = []

var _age := 0.0
var _weight := 0


## Puts `lines` on the sky. Nothing lighter interrupts something heavier.
func say(lines: Array, weight: int = 0) -> bool:
	if is_talking() and weight < _weight:
		return false
	said.assign(lines)
	_age = 0.0
	_weight = weight
	return true


func is_talking() -> bool:
	return not said.is_empty() and _age < HOLD


## A little past the end, so that the last thing drawn is nothing.
func is_moving() -> bool:
	return not said.is_empty() and _age < HOLD + 0.2


func hurt(left: int) -> void:
	if HURT.has(left):
		say(HURT[left], 2)


## His death needs no words, and the count of his hearts is over with it.
func died() -> void:
	said.clear()


func found(relics: int, of: int) -> void:
	say(["RELIC %d OF %d." % [relics, of]], 1)


func step(delta: float) -> void:
	_age += delta


func draw(hud: Hud, content: Rect2) -> void:
	if not is_talking():
		return
	var typed := int(_age / TYPE)
	var at := content.position + Vector2(12.0, 16.0)
	for line: String in said:
		if typed <= 0:
			return
		Lettering.write(hud, line.left(typed), at, Lettering.Cut.THIN, 10, Palette.paper, 2.4,
			Palette.ink)
		typed -= line.length() + 6
		at.y += 15.0


## No card: the place says what it is.
func draw_card(_hud: Hud, _band: Rect2, _alpha: float) -> bool:
	return true


func draw_lesson(hud: Hud, band: Rect2, alpha: float, lines: Array[String]) -> bool:
	if alpha < 0.5:
		return true
	var at := Vector2(0.0, band.position.y + 34.0)
	for line: String in lines:
		at.x = band.get_center().x - Lettering.width(line, Lettering.Cut.THIN, 9) * 0.5
		Lettering.write(hud, line, at, Lettering.Cut.THIN, 9, Palette.paper, 2.4, Palette.ink)
		at.y += 13.0
	return true
