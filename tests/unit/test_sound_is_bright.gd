extends GutTest
## The game sounds like noon, and in tune.
##
## The owner's report was that the sound design is too dark, and it measured
## that way: the hard landing, the wound, the death and the door had most of
## their energy under 300 Hz, the music 95 per cent of its. Nobody building this
## can listen to it, and a recipe drifts back to a thump one "more weight" at a
## time, so the colour is held here as a number (Synth.brightness_db: how far the
## part above 1 kHz stands under the whole; 0 is all sparkle, -20 a thud).
##
## The other half of "dark" was sour. A plucked string's length was rounded to
## whole samples, so every note of the score was sharp by its own amount, up to
## 47 cents.
##
## Seen to fail: on the old recipes and the old string, both tests go red.

## A voice's darkest allowed colour, in dB.
const FLOOR_DB := -8.0
## The few that are heavy on purpose, or, for the owl, a low pure note by nature.
const HEAVY := {
	"land_hard": -11.0, "land_soft": -9.0, "die": -9.0, "kill": -9.0, "hoot": -16.0,
}
## The old bed was -27.
const MUSIC_FLOOR_DB := -12.0
const IN_TUNE_CENTS := 5.0


func test_every_voice_is_bright() -> void:
	var measured := 0
	for voice: String in Voices.names():
		var level := Synth.brightness_db(Voices.build_buffer(voice), Voices.rate_of(voice))
		var allowed: float = HEAVY.get(voice, FLOOR_DB)
		assert_gt(level, allowed, "%s is %.1f dB, darker than %.1f" % [voice, level, allowed])
		measured += 1
	assert_gt(measured, 30, "the catalogue was measured")


func test_the_music_is_bright() -> void:
	var level := Synth.brightness_db(Music.build_bed(), Music.RATE)
	assert_gt(level, MUSIC_FLOOR_DB, "the bed is %.1f dB" % level)


func test_a_plucked_string_plays_the_note_it_is_given() -> void:
	for rate: int in [Music.RATE, Synth.RATE]:
		for freq: float in [146.83, 293.66, 440.0, 587.33, 880.0, 1174.66]:
			var buf := Synth.buffer(0.4, rate)
			Synth.add_pluck(buf, {
				"rate": rate, "len": 0.4, "freq": freq, "decay": 3.0,
				"brightness": 0.8, "amp": 0.8, "seed": 5,
			})
			var off := _cents_off(buf, freq, rate)
			assert_lt(absf(off), IN_TUNE_CENTS,
				"%.0f Hz at %d is %.0f cents out" % [freq, rate, off])


## The pitch nearest `freq` with the most energy in it, in cents from `freq`.
func _cents_off(buf: PackedFloat32Array, freq: float, rate: int) -> float:
	var best := -1.0
	var found := 0.0
	for step: int in range(-20, 21):
		var cents := float(step) * 3.0
		var turn := TAU * freq * pow(2.0, cents / 1200.0) / float(rate)
		var re := 0.0
		var im := 0.0
		for i: int in buf.size():
			re += buf[i] * cos(turn * float(i))
			im += buf[i] * sin(turn * float(i))
		var power := re * re + im * im
		if power > best:
			best = power
			found = cents
	return found
