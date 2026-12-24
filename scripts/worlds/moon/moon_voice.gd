class_name MoonVoice
extends HudSkin
## The Moon's display: somebody who watches, tells what they see, and is polite and wrong.
##
## There are no hearts in the corner, so the one thing a player must know is said in plain
## words, and at once: how many are left. Everything else is a guess about humans. One line
## stays until it is over or until something more important happens; being hurt, dying and a
## torch are, a kill is not.

const HOLD := 3.4
const TYPE := 0.028
const IDLE_AFTER := 6.0

const START: Array[String] = ["WELCOME. THIS IS THE MOON.", "BREATHING IS OPTIONAL HERE."]
const HURT := {
	2: ["HE HAS TWO HEARTS LEFT.", "MOST HUMANS START WITH ONE."],
	1: ["HE HAS ONE HEART LEFT.", "THIS IS THE USUAL NUMBER."],
}
const HURT_MANY: Array[String] = ["HE IS LEAKING A LITTLE.", "THERE IS PLENTY LEFT."]
const DEAD: Array[Array] = [
	["HE HAS STOPPED MOVING.", "WE ASSUME THAT HE IS HAPPY NOW."],
	["HE IS LYING DOWN AGAIN.", "HUMANS NEED A LOT OF SLEEP."],
	["WE HAVE SEEN THIS PART.", "HE SEEMS TO LIKE IT."],
]
const KILLS: Array[Array] = [
	["THE OTHER ONE IS RESTING.", "WE WILL NOT WAKE HIM."],
	["THEY HAVE FINISHED TALKING.", "WE THINK HE WON."],
	["HE GAVE THE OTHER ONE A HOLE.", "IT WAS PROBABLY A GIFT."],
	["THAT IS NOT WHERE HEADS GO.", "WE LOOKED IT UP."],
]
const IDLE: Array[Array] = [
	["HE IS THINKING.", "WE WILL WAIT. WE HAVE THE TIME."],
	["HE MAY BE BROKEN.", "HAVE YOU TRIED THE BUTTONS?"],
]
const LAMP: Array[String] = ["HE HAS SHOWN HIS COINS TO A LAMP.", "IT WILL REMEMBER HIM."]
const STONE: Array[String] = ["HE FOUND A STONE.", "WE HAVE MANY. WE SAID NOTHING."]
const HOME: Array[String] = ["THE HEAD IS GOING HOME.", "IT WILL ARRIVE IN NINE YEARS."]

var said: Array[String] = []

var _age := 0.0
var _weight := 0
var _deaths := 0
var _kills := 0
var _idles := 0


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
	say(HURT.get(left, HURT_MANY), 2)


func died() -> void:
	say(DEAD[_deaths % DEAD.size()], 3)
	_deaths += 1


func killed() -> void:
	say(KILLS[_kills % KILLS.size()], 0)
	_kills += 1


func idle() -> void:
	if not is_talking():
		say(IDLE[_idles % IDLE.size()], 0)
		_idles += 1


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
