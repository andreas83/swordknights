class_name LakeBlend
extends RefCounted
## From one picture of a figure to the next without a cut.
##
## Within a step or a stroke the pictures follow each other as those of a film do. Between
## two moves they do not: he runs, and on the next frame he stands. So a picture of another
## move comes up over the one before it, which stays whole underneath until it is covered and
## then goes: two half-clear pictures would let the wood show through him. A cut has to
## answer the button and is up in half the time, and two pictures with their heads far apart are
## changed at once: laid over each other they are two men.

## Physics frames from one move to another.
const SLOW := 7
const QUICK := 3
## Units between two heads that are still seen as one.
const ONE_MAN := 2.4
const AT_ONCE: Array[String] = ["stroke", "parry", "throw", "kick", "hurt", "strike", "stagger"]
## Of a stroke's last picture, what is still on the film.
const TRAIL := 0.3

var _now := -1
var _from := -1
var _since := 0
var _long := 0
## The picture of the move before, and when the one on show came.
var _under := -1
var _changed := 0


## `clock` counts physics frames.
func draw(on: CanvasItem, film: LakeFilm, index: int, tone: Color, clock: int) -> void:
	if index != _now:
		_from = _now
		_now = index
		if _from >= 0 and film.clips[_from] == film.clips[index]:
			# Still coming up from another move: that goes on, with this picture.
			if clock - _since >= _long:
				_long = 0
		else:
			_since = clock
			_long = length_between(film, _from, index) if _from >= 0 else 0
			_under = _from
		_changed = clock
	if _long > 0 and clock - _since < _long:
		var gone := float(clock - _since + 1) / float(_long + 1)
		film.draw(on, _under, Color(tone, tone.a * (1.0 - smoothstep(0.6, 1.0, gone))))
		film.draw(on, index, Color(tone, tone.a * smoothstep(0.0, 0.75, gone)))
		return
	if _from >= 0 and clock - _changed < 2 and film.clips[index].begins_with("stroke"):
		film.draw(on, _from, Color(tone, tone.a * TRAIL))
	film.draw(on, index, tone)


static func length_between(film: LakeFilm, from: int, to: int) -> int:
	if film.heads[from].distance_to(film.heads[to]) > ONE_MAN:
		return 0
	return length_to(film.clips[to])


static func length_to(clip: String) -> int:
	for quick: String in AT_ONCE:
		if clip.begins_with(quick):
			return QUICK
	return SLOW

