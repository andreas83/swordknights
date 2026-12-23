class_name SteelVoices
extends RefCounted
## The recipes for a fight's steel and its deaths: the clash, the disarm, the
## kill, and the blow both deaths open on.
##
## Part of the catalogue in every way that matters -- their spec rows and their
## `match` arms are in Voices, and Voices.build_buffer() puts them through the
## same chain as every other voice. They live in their own file because they
## are one family, written together against one measurement (MixRender, as a
## phone plays them; docs/audio.md, "The mix"), and because the catalogue had
## passed the thousand lines gdlint holds a file to. Moving the threshold would
## have argued about the build, not about the code.


## The front of a killing blow, shared by `kill` and `die` so the two deaths
## open on the same sound: an edge tearing in (a short bright band), the cut (a
## band of noise from 2.4 kHz down) and the body taking it (a knock, with only
## as much bottom under it as says it was heavy).
static func blow(buf: PackedFloat32Array, rate: int, seed_value: int, amp: float) -> void:
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.035, "cutoff": 6000.0, "cutoff_end": 3200.0,
		"q": 1.0, "decay": 0.03, "curve": 2.0, "amp": 0.7 * amp, "seed": seed_value,
	})
	Synth.add_noise(buf, {
		"rate": rate, "start": 0.004, "len": 0.15, "cutoff": 2400.0,
		"cutoff_end": 1000.0, "q": 1.4, "decay": 0.13, "curve": 2.2,
		"amp": 0.75 * amp, "seed": seed_value + 1,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.16, "freq": 220.0, "freq_end": 110.0,
		"sweep_curve": 0.7, "attack": 0.002, "decay": 0.14, "curve": 2.2,
		"amp": 0.3 * amp,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.1, "freq": 620.0, "freq_end": 400.0,
		"shape": Synth.SHAPE_TRIANGLE, "attack": 0.002,
		"decay": 0.09, "curve": 2.4, "amp": 0.26 * amp,
	})


## Blade on blade in the duel, and neither gives. Harder than sword_hit, which
## is steel turned aside in the adventure: a crack, a clank in the 2-3 kHz band
## so a phone has it, and partials that ring for a fifth of a second and stop.
## No tail: the next exchange is a few frames away and must not land in this
## one's ring.
static func clash(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.3, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.02, "cutoff": 6000.0, "band": "high", "q": 0.7,
		"decay": 0.015, "curve": 1.8, "amp": 0.6, "seed": seed_value,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.06, "cutoff": 2900.0, "cutoff_end": 1700.0,
		"q": 2.0, "decay": 0.05, "curve": 2.4, "amp": 0.5, "seed": seed_value + 1,
	})
	var partials := [2093.0, 2105.0, 3322.0, 4699.0, 6645.0]
	var gains := [0.3, 0.24, 0.32, 0.2, 0.1]
	for i: int in partials.size():
		Synth.add_tone(buf, {
			"rate": rate, "len": 0.28, "freq": float(partials[i]),
			"freq_end": float(partials[i]) * 0.995, "attack": 0.001,
			"decay": 0.24 - 0.03 * float(i), "curve": 2.6, "amp": float(gains[i]),
		})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.07, "freq": 1040.0, "freq_end": 880.0,
		"shape": Synth.SHAPE_TRIANGLE, "attack": 0.001, "decay": 0.055,
		"curve": 2.4, "amp": 0.24,
	})
	return buf


## A pommel in a face, and feet on a head: hollow, two notes of a wooden bowl and
## no steel in it. It has to be the one thing in a duel that is not serious.
static func bonk(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.26, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.012, "cutoff": 2600.0, "q": 1.2,
		"decay": 0.01, "curve": 2.0, "amp": 0.4, "seed": seed_value,
	})
	var partials := [659.3, 1046.5, 2637.0, 3951.0]
	var gains := [0.5, 0.4, 0.34, 0.2]
	for i: int in partials.size():
		Synth.add_tone(buf, {
			"rate": rate, "len": 0.24, "freq": float(partials[i]) * 1.1,
			"freq_end": float(partials[i]) * 0.94, "attack": 0.001,
			"decay": 0.17 - 0.035 * float(i), "curve": 2.6, "amp": float(gains[i]),
		})
	return buf


## The sword struck out of a hand: a clash that slides up as the blade spins
## away, then the blade landing -- two light ticks on stone, which is what tells
## the ear the sword has gone and is on the floor.
static func disarm(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.62, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.025, "cutoff": 5400.0, "band": "high", "q": 0.7,
		"decay": 0.02, "curve": 1.8, "amp": 0.55, "seed": seed_value,
	})
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.08, "cutoff": 2500.0, "cutoff_end": 1300.0,
		"q": 1.6, "decay": 0.07, "curve": 2.2, "amp": 0.5, "seed": seed_value + 1,
	})
	var partials := [1568.0, 2489.0, 3729.0, 5274.0]
	var gains := [0.36, 0.32, 0.2, 0.1]
	for i: int in partials.size():
		Synth.add_tone(buf, {
			"rate": rate, "len": 0.36, "freq": float(partials[i]),
			"freq_end": float(partials[i]) * 1.06, "attack": 0.001,
			"decay": 0.33 - 0.04 * float(i), "curve": 2.4, "amp": float(gains[i]),
		})
	for i: int in 2:
		var at := 0.36 + 0.11 * float(i)
		Synth.add_pluck(buf, {
			"rate": rate, "start": at, "len": 0.1, "freq": 2349.3 + 787.0 * float(i),
			"decay": 0.07, "brightness": 0.95, "amp": 0.36 - 0.1 * float(i),
			"seed": seed_value + 3 + i, "release": 0.03,
		})
		Synth.add_noise(buf, {
			"rate": rate, "start": at, "len": 0.03, "cutoff": 3600.0, "q": 0.9,
			"decay": 0.02, "curve": 2.0, "amp": 0.2 - 0.07 * float(i),
			"seed": seed_value + 7 + i,
		})
	return buf


## A kill, in either mode: the blow, two notes of the string settling onto D,
## and the fall onto stone. Shorter than `die` by a second, because in a duel it
## comes every few seconds. It is somebody's point scored, so it resolves.
static func kill(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.72, rate)
	blow(buf, rate, seed_value, 1.0)
	var steps := [880.0, 1174.66]
	for i: int in steps.size():
		Synth.add_pluck(buf, {
			"rate": rate, "start": 0.09 + 0.09 * float(i), "len": 0.42,
			"freq": float(steps[i]), "decay": 0.4, "brightness": 0.85,
			"amp": 0.34, "seed": seed_value + 20 + i, "release": 0.15,
		})
	# The body on the floor.
	Synth.add_noise(buf, {
		"rate": rate, "start": 0.42, "len": 0.12, "cutoff": 2200.0,
		"cutoff_end": 900.0, "q": 1.0, "decay": 0.1, "curve": 2.4, "amp": 0.3,
		"seed": seed_value + 5,
	})
	Synth.add_tone(buf, {
		"rate": rate, "start": 0.42, "len": 0.1, "freq": 210.0, "freq_end": 120.0,
		"decay": 0.09, "curve": 2.2, "amp": 0.16,
	})
	return buf


## Slow motion coming on: everything let down a fifth and more in half a second,
## the ring of the steel first, with the air going out behind it. It begins under
## the kill's own blow, so it starts soft and is heard when that is over.
static func slow_in(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.62, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.6, "cutoff": 2600.0, "cutoff_end": 420.0,
		"q": 2.4, "attack": 0.08, "decay": 0.5, "curve": 1.6, "amp": 0.5, "seed": seed_value,
	})
	for partial: Vector2 in [Vector2(880.0, 0.3), Vector2(1318.0, 0.18)]:
		Synth.add_tone(buf, {
			"rate": rate, "len": 0.58, "freq": partial.x, "freq_end": partial.x * 0.4,
			"sweep_curve": 0.8, "attack": 0.06, "decay": 0.5, "curve": 1.8, "amp": partial.y,
		})
	return buf


## And going off: the same way back up, in half the time, stopping short.
static func slow_out(rate: int, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(0.3, rate)
	Synth.add_noise(buf, {
		"rate": rate, "len": 0.28, "cutoff": 900.0, "cutoff_end": 4200.0,
		"q": 1.6, "attack": 0.14, "decay": 0.13, "curve": 1.6, "amp": 0.6, "seed": seed_value,
	})
	Synth.add_tone(buf, {
		"rate": rate, "len": 0.27, "freq": 528.0, "freq_end": 1318.0,
		"sweep_curve": 1.2, "attack": 0.12, "decay": 0.14, "curve": 1.8, "amp": 0.24,
	})
	return buf
