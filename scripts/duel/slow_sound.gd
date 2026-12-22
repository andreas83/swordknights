class_name SlowSound
extends RefCounted
## Rings slow motion in and out (MatchSlow): once each, whatever a correction
## does to the frame it began on.

## A slow first heard of later than this is under way: ringing it in would be
## announcing something the player is already looking at.
const LATE := 8

## How often it has rung each way.
var rang_in := 0
var rang_out := 0
var _rang := -1
var _left := true


## Once after every step.
func listen(fight: DuelMatch) -> void:
	var from := fight.slow_from
	var into := fight.frame - 1 - from
	if from < 0 or into < 0:
		return
	if _rang < 0 or absi(from - _rang) > MatchLedger.SAME_BEAT:
		_rang = from
		_left = into > LATE
		if not _left:
			rang_in += 1
			GameAudio.cue(&"slow_in")
	elif not _left and into >= MatchSlow.FULL:
		_left = true
		rang_out += 1
		GameAudio.cue(&"slow_out")


## A match begun again counts its frames from the start.
func reset() -> void:
	_rang = -1
	_left = true
