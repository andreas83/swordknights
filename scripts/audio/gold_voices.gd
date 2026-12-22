class_name GoldVoices
extends RefCounted
## The recipes for good news: the relic, the door, the secret, the level's end,
## and the kept sun gathered and let go.
##
## Part of the catalogue in every way that matters, as SteelVoices is: their
## spec rows and `match` arms are in Voices, and Voices.build_buffer() puts them
## through the same chain. They are one family because they are one instrument,
## the music's plucked string with a small bell on the same note, and one chord:
## D major, the music's own (Music), so whatever the score is doing when a relic
## is picked up, the relic belongs to it. They used to be in Hijaz over a saw
## drone, and good news with a drone under it sounds like a warning.

const D4 := 293.66
const F_SHARP_4 := 369.99
const A4 := 440.0
const D5 := 587.33
const F_SHARP_5 := 739.99
const A5 := 880.0
const D6 := 1174.66
const F_SHARP_6 := 1479.98
const A6 := 1760.0


## One gold note: the string for the strike, the bell for the ring.
static func _note(buf: PackedFloat32Array, rate: int, at: float, freq: float,
		amp: float, ring: float, seed_value: int) -> void:
	Synth.add_pluck(buf, {
		"rate": rate, "start": at, "len": ring, "freq": freq, "decay": ring,
		"brightness": 0.8, "amp": amp, "seed": seed_value, "release": ring * 0.35,
	})
	Synth.add_bell(buf, {
		"rate": rate, "start": at, "freq": freq, "decay": ring * 0.9, "amp": amp * 0.45,
	})


## A relic: a coin of light. D6 to A6, a rising fifth, over in half a second.
static func relic(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.6, rate)
	_note(buf, rate, 0.0, D6, 0.32, 0.3, seed_value)
	_note(buf, rate, 0.07, A6, 0.36, 0.52, seed_value + 1)
	return buf


## The door: a latch, a breath of air from outside, and the chord opening
## upward note by note. The stone grinding is a brush now, not a groan.
static func exit(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(1.1, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.5, "cutoff": 900.0, "cutoff_end": 3600.0,
		"q": 0.9, "attack": 0.08, "decay": 0.42, "curve": 1.8, "amp": 0.24,
		"seed": seed_value,
	})
	Synth.add_pluck(buf, {
		"rate": rate, "len": 0.1, "freq": A4, "decay": 0.08, "brightness": 0.8,
		"amp": 0.45, "seed": seed_value + 1, "release": 0.03,
	})
	var notes := [D5, F_SHARP_5, A5, D6]
	for i: int in notes.size():
		_note(buf, rate, 0.14 + 0.09 * float(i), float(notes[i]), 0.26,
			0.4 if i < 3 else 0.66, seed_value + 4 + i)
	return buf


## Escaped: up the chord and home, with the fifth and the third held under the
## last note so it lands as a whole chord, and two handclaps on the arrival.
static func level_complete(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(1.9, rate)
	var notes := [D5, F_SHARP_5, A5, D6]
	var times := [0.0, 0.14, 0.28, 0.5]
	for i: int in notes.size():
		_note(buf, rate, float(times[i]), float(notes[i]), 0.32,
			0.5 if i < 3 else 1.3, seed_value + i)
	for i: int in 3:
		Synth.add_pluck(buf, {
			"rate": rate, "start": 0.5 + 0.018 * float(i), "len": 1.3,
			"freq": [D4, F_SHARP_4, A4][i], "decay": 1.2, "brightness": 0.7,
			"amp": 0.2, "seed": seed_value + 20 + i, "release": 0.4,
		})
	for i: int in 2:
		clap(buf, rate, 0.5 + 0.18 * float(i), 0.3 - 0.08 * float(i), seed_value + 30 + i)
	return buf


## A secret found: the relic's instrument, climbing the chord to the relic's own
## last note, held. It climbs because finding is going somewhere.
static func secret(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(1.2, rate)
	var notes := [A5, D6, F_SHARP_6, A6]
	for i: int in notes.size():
		_note(buf, rate, float(i) * 0.075, float(notes[i]), 0.3,
			0.35 if i < 3 else 0.85, seed_value + i)
	return buf


## Light being gathered: a bell rung once, then a note and its fifth climbing
## two octaves together over a swell, with a band of air rising under them, and
## cut off clean a breath before the end -- the blow lands into that silence. A
## rising pitch is the one thing in the catalogue that means "about to".
static func sun_gather(rate: int, seed_value: int) -> PackedFloat32Array:
	var rise := 0.8
	var buf := Synth.buffer(0.9, rate)
	Synth.add_bell(buf, {"rate": rate, "freq": A5, "decay": 0.4, "amp": 0.45})
	Synth.add_tone(buf, {
		"rate": rate, "len": rise, "freq": A4, "freq_end": A5 * 2.0, "sweep_curve": 1.6,
		"env": "asr", "attack": 0.6, "release": 0.04, "amp": 0.24,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": rise, "freq": 659.26, "freq_end": 2637.0, "sweep_curve": 1.6,
		"shape": Synth.SHAPE_TRIANGLE, "env": "asr", "attack": 0.7, "release": 0.04,
		"amp": 0.13,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": rise, "cutoff": 1500.0, "cutoff_end": 6000.0, "q": 1.4,
		"env": "asr", "attack": 0.7, "release": 0.04, "amp": 0.14, "seed": seed_value + 1,
	})
	return buf


## The kept sun let go: bells climbing the chord, and under them the chord itself
## swelling up out of nothing, its top voice reaching the octave as the sun rises
## out of the Well, then letting go to silence. The release before the door, and
## the one long sound the adventure makes.
static func sunrise(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(2.8, rate)
	var notes := [D5, F_SHARP_5, A5, D6, F_SHARP_6]
	for i: int in notes.size():
		_note(buf, rate, float(i) * 0.1, float(notes[i]), 0.3, 1.5, seed_value + i)
	for freq: float in [D4, A4, D5, F_SHARP_5]:
		Synth.add_tone(buf, {
			"rate": rate, "start": 0.15, "len": 2.3, "freq": freq,
			"shape": Synth.SHAPE_TRIANGLE, "env": "asr", "attack": 0.8,
			"release": 1.2, "amp": 0.09,
		})
	Synth.add_tone(buf, {
		"rate": rate, "start": 0.3, "len": 2.0, "freq": A5, "freq_end": D6,
		"sweep_curve": 0.7, "env": "asr", "attack": 0.7, "release": 1.1, "amp": 0.1,
	})
	Synth.add_noise(buf, {
		"rate": rate, "start": 0.15, "len": 2.2, "cutoff": 2500.0, "cutoff_end": 6500.0,
		"q": 0.9, "env": "asr", "attack": 1.0, "release": 1.1, "amp": 0.09,
		"seed": seed_value + 40,
	})
	return buf


## One handclap, the palmas of the score's own style: two hands never land as
## one, so it is two bursts nine milliseconds apart.
static func clap(buf: PackedFloat32Array, rate: int, at: float, amp: float,
		seed_value: int) -> void:
	for i: int in 2:
		Synth.add_noise(buf, {
			"rate": rate, "start": at + 0.009 * float(i), "len": 0.07, "cutoff": 2300.0,
			"cutoff_end": 1500.0, "q": 1.5, "attack": 0.001, "decay": 0.055,
			"curve": 3.0, "amp": amp * (0.6 if i == 0 else 1.0), "seed": seed_value + i * 3,
		})
