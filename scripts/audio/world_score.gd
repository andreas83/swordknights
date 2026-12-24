class_name WorldScore
extends RefCounted
## What the worlds of the Adventure sound like: a loop in two stems and an air each.
##
## The Alcazar's music (Music) is the sun on the coast of Cadiz, and says so in every bar.
## Behind a mirror it would be the one thing that had not changed. So a world names a score
## and AudioDirector.set_score() plays it while the world stands, under the same law (Mix):
## the bed always, the drive when it comes to a fight, and the air where the wind was.
##
##   comic  2006: a walking bass, snapped fingers, and brass that shouts when he fights.
##   china  2014: one instrument, and the silence between two of its notes; a drum far off.
##   lake   2026: slow chords as if out of the mist, and water on stones. In a fight they come
##          closer, over one very large drum. And everything there is heard across water
##          (ROOMS): a world that is filmed cannot sound like a game of squares.
##   moon   3000: near silence, and somebody breathing in a helmet. In a fight, a pulse.
##
## Sparse, all four, for the reason Music.MELODY gives. Nobody here can listen, so what can
## be measured is held in tests/unit/test_world_score.gd: level, seam, and how far a sword
## stands above it.

const RATE := Music.RATE
const TAIL := 3.0
const AIR_RATE := 16000

## `loop` in seconds; `bed` and `drive` are the peaks the stems are levelled to, `air_db`
## the trim the air is played at.
const SCORES := {
	&"comic": {"loop": 27.4286, "bed": 0.42, "drive": 0.32, "air_db": -24.0},
	&"china": {"loop": 48.0, "bed": 0.4, "drive": 0.3, "air_db": -17.0},
	&"lake": {"loop": 36.0, "bed": 0.22, "drive": 0.32, "air_db": -16.0},
	&"moon": {"loop": 40.0, "bed": 0.08, "drive": 0.42, "air_db": -13.0},
}

## The space a world is heard in, for those that have one (AudioDirector): what of the edges
## of a sound the air takes, in Hz, how large the place is, and how much of it comes back.
const ROOMS := {
	&"lake": {"cutoff": 3600.0, "size": 0.86, "wet": 0.24, "music_wet": 0.3},
}

## Comic: 140 to the minute, sixteen bars. A root for each bar, in semitones from D3, and
## the steps that walk from it.
const COMIC_BEAT := 60.0 / 140.0
const COMIC_ROOTS := [0, 0, 0, 0, 5, 5, 0, 0, 8, 8, 7, 7, 0, 0, -2, -5]
const COMIC_WALK := [[0, 3, 5, 6], [7, 6, 5, 3]]
## [bar, beat, semitones above the root's octave]: a tune for a vibraphone, and rests.
const COMIC_TUNE := [
	[0, 0.5, 12], [0, 1.5, 15], [0, 2.5, 18], [1, 0.0, 17],
	[4, 0.5, 17], [4, 1.5, 20], [5, 0.0, 17], [6, 0.0, 15],
	[8, 0.5, 20], [8, 1.5, 19], [9, 0.0, 15], [11, 2.0, 13], [12, 0.0, 12],
]
const COMIC_BRASS := [[1, 1.5], [3, 3.5], [5, 1.5], [7, 3.5], [9, 1.5], [11, 3.5], [14, 0.0],
	[15, 2.5]]

## China: [seconds, semitones from A3, loudness]. Five tones to the octave, and no beat.
const CHINA_TUNE := [
	[0.5, 0, 0.8], [2.2, 3, 0.5], [3.0, 5, 0.7], [6.4, 7, 0.6], [7.1, 5, 0.4], [8.0, 3, 0.65],
	[14.0, 12, 0.6], [15.4, 10, 0.5], [16.2, 7, 0.7], [20.0, 5, 0.5], [21.0, 3, 0.4],
	[22.2, 0, 0.75], [29.0, -5, 0.6], [30.6, 0, 0.6], [31.4, 3, 0.5], [32.6, 5, 0.7],
	[37.5, 10, 0.5], [38.3, 7, 0.55], [39.6, 3, 0.5], [41.0, 0, 0.8],
]
const CHINA_DRUM := [0.0, 1.5, 2.0, 4.0, 5.5, 6.0, 6.5]

## Lake: four chords, nine seconds each, in semitones from D3; and the notes over them:
## [seconds, semitones, loudness].
const LAKE_CHORDS := [[-12, 0, 7, 14], [-16, -4, 3, 10], [-7, 0, 5, 8], [-5, 2, 7, 9]]
const LAKE_NOTES := [[2.5, 15, 0.5], [6.0, 14, 0.35], [12.5, 10, 0.5], [20.5, 12, 0.45],
	[23.0, 8, 0.35], [30.0, 7, 0.5]]

## Moon: [seconds, semitones from E4], glass, and very far apart.
const MOON_GLASS := [[3.0, 0], [11.0, 7], [13.5, 6], [24.0, -5], [31.0, 2], [33.5, 14]]
const MOON_BREATH := 4.6


static func has(id: StringName) -> bool:
	return SCORES.has(id)


static func loop_samples(id: StringName) -> int:
	return roundi(float(SCORES[id]["loop"]) * RATE)


static func air_db(id: StringName) -> float:
	return float(SCORES[id]["air_db"])


## What to lay over the sounds, or with `music` over the score, of world `id`; nothing for one
## without a room.
static func room(id: StringName, music: bool) -> Array[AudioEffect]:
	var out: Array[AudioEffect] = []
	if not ROOMS.has(id):
		return out
	var about: Dictionary = ROOMS[id]
	if not music:
		var far := AudioEffectLowPassFilter.new()
		far.cutoff_hz = float(about["cutoff"])
		far.resonance = 0.3
		out.append(far)
	var hall := AudioEffectReverb.new()
	hall.room_size = float(about["size"])
	hall.damping = 0.7
	hall.hipass = 0.15
	hall.predelay_msec = 40.0
	hall.wet = float(about["music_wet" if music else "wet"])
	hall.dry = 0.9
	out.append(hall)
	return out


## [bed, drive, air] as the director plays them.
static func build(id: StringName) -> Array[AudioStreamWAV]:
	return [Synth.to_wav(bed(id), RATE, true), Synth.to_wav(drive(id), RATE, true),
		Synth.to_wav(air(id), AIR_RATE, true)]


static func bed(id: StringName) -> PackedFloat32Array:
	var buf := Synth.buffer(float(SCORES[id]["loop"]) + TAIL, RATE)
	match id:
		&"comic": _comic_bed(buf)
		&"china": _china_bed(buf)
		&"lake": _lake_bed(buf)
		&"moon": _moon_bed(buf)
	return _finish(buf, id, float(SCORES[id]["bed"]))


static func drive(id: StringName) -> PackedFloat32Array:
	var buf := Synth.buffer(float(SCORES[id]["loop"]) + TAIL, RATE)
	match id:
		&"comic": _comic_drive(buf)
		&"china": _china_drive(buf)
		&"lake": _lake_drive(buf)
		&"moon": _moon_drive(buf)
	return _finish(buf, id, float(SCORES[id]["drive"]))


static func air(id: StringName) -> PackedFloat32Array:
	var buf: PackedFloat32Array
	match id:
		&"comic": buf = _street()
		&"china": buf = _valley()
		&"lake": buf = _firs()
		_: buf = _helmet()
	Synth.remove_dc(buf)
	Synth.normalize(buf, 0.3)
	return buf


static func _finish(buf: PackedFloat32Array, id: StringName, level: float) -> PackedFloat32Array:
	var out := Synth.fold_tail(buf, loop_samples(id))
	Synth.remove_dc(out)
	Synth.normalize(out, 1.0)
	Synth.soft_clip(out, 1.6)
	Synth.normalize(out, level)
	return out


static func _hz(root: float, semitones: float) -> float:
	return root * pow(2.0, semitones / 12.0)


## --- the Comic ----------------------------------------------------------------

static func _comic_bed(buf: PackedFloat32Array) -> void:
	var bar := COMIC_BEAT * 4.0
	for b: int in COMIC_ROOTS.size():
		for step: int in 4:
			var at := (b * 4 + step) * COMIC_BEAT
			var tone := int(COMIC_ROOTS[b]) + int(COMIC_WALK[b % 2][step])
			Synth.add_pluck(buf, {"rate": RATE, "start": at, "len": COMIC_BEAT * 0.95,
				"freq": _hz(146.83, tone), "decay": 0.7, "brightness": 0.5,
				"amp": 0.5 if step % 2 == 0 else 0.4, "release": 0.06, "seed": 300 + b * 4 + step})
		for beat: float in [1.0, 3.0]:
			Synth.add_noise(buf, {"rate": RATE, "start": b * bar + beat * COMIC_BEAT, "len": 0.05,
				"cutoff": 2600.0, "cutoff_end": 1900.0, "q": 3.0, "decay": 0.04, "amp": 0.5,
				"seed": 40 + b})
	for note: Array in COMIC_TUNE:
		var root := float(COMIC_ROOTS[int(note[0])])
		var home := 0.0 if root > 0.0 else root
		Synth.add_bell(buf, {"rate": RATE, "start": int(note[0]) * bar
			+ float(note[1]) * COMIC_BEAT, "freq": _hz(293.66, float(note[2]) - 12.0 + home),
			"amp": 0.24, "decay": 1.1})


static func _comic_drive(buf: PackedFloat32Array) -> void:
	var bar := COMIC_BEAT * 4.0
	for b: int in COMIC_ROOTS.size():
		for eighth: int in 8:
			if [0, 3, 4, 6, 7].has(eighth):
				var high := eighth == 3 or eighth == 7
				Synth.add_tone(buf, {"rate": RATE, "start": b * bar + eighth * COMIC_BEAT * 0.5,
					"len": 0.13, "freq": 420.0 if high else 290.0,
					"freq_end": 360.0 if high else 235.0, "attack": 0.002, "decay": 0.11,
					"amp": 0.34 if eighth == 0 else 0.22})
	for hit: Array in COMIC_BRASS:
		var at := int(hit[0]) * bar + float(hit[1]) * COMIC_BEAT
		for tone: int in [12, 15, 18, 22]:
			Synth.add_tone(buf, {"rate": RATE, "start": at, "len": 0.24,
				"freq": _hz(146.83, tone + int(COMIC_ROOTS[int(hit[0])])) * 0.985,
				"freq_end": _hz(146.83, tone + int(COMIC_ROOTS[int(hit[0])])),
				"sweep_curve": 0.3, "shape": Synth.SHAPE_SAW, "env": "asr", "attack": 0.015,
				"release": 0.09, "amp": 0.13})


## A street a long way under the roofs.
static func _street() -> PackedFloat32Array:
	var buf := Synth.buffer(6.0, AIR_RATE)
	Synth.add_noise(buf, {"rate": AIR_RATE, "len": 6.0, "cutoff": 520.0, "q": 0.6, "env": "asr",
		"attack": 0.05, "release": 0.05, "amp": 0.3, "seed": 71})
	return Synth.crossfade_loop(buf, 1.2, AIR_RATE)


## --- China --------------------------------------------------------------------

static func _china_bed(buf: PackedFloat32Array) -> void:
	for i: int in CHINA_TUNE.size():
		var note: Array = CHINA_TUNE[i]
		var loud := float(note[2])
		Synth.add_pluck(buf, {"rate": RATE, "start": float(note[0]), "len": 3.6,
			"freq": _hz(220.0, float(note[1])), "decay": 3.2, "brightness": 0.45,
			"amp": loud * 0.55, "release": 1.2, "seed": 900 + i * 17})
		# The finger that goes on sliding after the note.
		if i % 3 == 2:
			Synth.add_tone(buf, {"rate": RATE, "start": float(note[0]) + 0.12, "len": 1.5,
				"freq": _hz(220.0, float(note[1]) - 2.0), "freq_end": _hz(220.0, float(note[1])),
				"sweep_curve": 0.4, "env": "asr", "attack": 0.2, "release": 0.9,
				"amp": loud * 0.09, "vibrato_hz": 4.2, "vibrato_cents": 16.0})


static func _china_drum(buf: PackedFloat32Array, at: float, loud: float, seed_value: int) -> void:
	Synth.add_tone(buf, {"rate": RATE, "start": at, "len": 0.55, "freq": 150.0, "freq_end": 92.0,
		"sweep_curve": 0.5, "attack": 0.003, "decay": 0.5, "amp": 0.6 * loud})
	Synth.add_noise(buf, {"rate": RATE, "start": at, "len": 0.07, "cutoff": 900.0,
		"cutoff_end": 500.0, "q": 1.0, "decay": 0.06, "amp": 0.35 * loud, "seed": seed_value})


static func _china_drive(buf: PackedFloat32Array) -> void:
	for round_of: int in 6:
		for i: int in CHINA_DRUM.size():
			_china_drum(buf, round_of * 8.0 + float(CHINA_DRUM[i]), 1.0 if i % 3 == 0 else 0.6,
				60 + round_of * 9 + i)
		# A stick on wood, once, where the drum leaves room.
		Synth.add_tone(buf, {"rate": RATE, "start": round_of * 8.0 + 3.0, "len": 0.08,
			"freq": 980.0, "freq_end": 900.0, "attack": 0.001, "decay": 0.07, "amp": 0.3})


## Wind up a valley, and water at the bottom of it.
static func _valley() -> PackedFloat32Array:
	var buf := Synth.buffer(9.0, AIR_RATE)
	for i: int in 5:
		Synth.add_noise(buf, {"rate": AIR_RATE, "start": i * 1.6, "len": 2.6,
			"cutoff": 500.0 + 170.0 * (i % 3), "cutoff_end": 900.0 - 110.0 * (i % 2), "q": 1.1,
			"attack": 1.2, "decay": 2.6, "curve": 1.2, "amp": 0.3, "seed": 210 + i})
	Synth.add_noise(buf, {"rate": AIR_RATE, "len": 9.0, "cutoff": 2100.0, "q": 0.6,
		"env": "asr", "attack": 0.05, "release": 0.05, "amp": 0.07, "seed": 260})
	return Synth.crossfade_loop(buf, 1.4, AIR_RATE)


## --- the Lake -----------------------------------------------------------------

## Four slow chords that come up out of the water one after another, a few low notes far
## apart, and small waves running up on stones, never two alike.
static func _lake_bed(buf: PackedFloat32Array) -> void:
	for i: int in LAKE_CHORDS.size():
		for tone: int in LAKE_CHORDS[i]:
			_lake_breath(buf, i * 9.0, 11.6, _hz(146.83, tone), 0.12)
	for note: Array in LAKE_NOTES:
		var freq := _hz(146.83, float(note[1]))
		var loud := float(note[2])
		for part: Array in [[1.0, 0.5, 4.2], [2.0, 0.16, 2.6], [3.0, 0.05, 1.4]]:
			Synth.add_tone(buf, {"rate": RATE, "start": float(note[0]), "len": 5.0,
				"freq": freq * float(part[0]), "attack": 0.03, "decay": float(part[2]),
				"curve": 1.6, "amp": float(part[1]) * loud})
	for i: int in 9:
		var loud := 0.5 + 0.3 * sin(i * 1.7)
		Synth.add_noise(buf, {"rate": RATE, "start": 0.3 + i * 3.9 + 0.7 * sin(i * 2.3),
			"len": 3.2, "cutoff": 340.0, "cutoff_end": 820.0, "q": 0.6, "env": "asr",
			"attack": 1.3, "release": 1.7, "amp": 0.3 * loud, "seed": 700 + i})


## Somebody with a long bow: a tone and what rings above it, twice, a hair apart.
static func _lake_breath(buf: PackedFloat32Array, start: float, length: float, freq: float,
		amp: float) -> void:
	for side: float in [0.9985, 1.0015]:
		for part: Array in [[1.0, 1.0], [2.0, 0.42], [3.0, 0.16], [4.0, 0.06]]:
			Synth.add_tone(buf, {"rate": RATE, "start": start, "len": length,
				"freq": freq * side * float(part[0]), "env": "asr", "attack": length * 0.38,
				"release": length * 0.45, "amp": amp * float(part[1])})


## The same chords closer by, a tone that does not belong leaning on each, and a drum as
## large as the valley, slowly.
static func _lake_drive(buf: PackedFloat32Array) -> void:
	for i: int in LAKE_CHORDS.size() * 2:
		var chord: Array = LAKE_CHORDS[i / 2]
		_lake_breath(buf, i * 4.5, 5.6, _hz(146.83, float(chord[0])), 0.2)
		_lake_breath(buf, i * 4.5 + 0.5, 4.8, _hz(146.83, float(chord[2]) + float(i % 2)), 0.13)
	for beat: int in 12:
		var loud := 1.0 if beat % 2 == 0 else 0.55
		Synth.add_tone(buf, {"rate": RATE, "start": beat * 3.0, "len": 1.7, "freq": 96.0,
			"freq_end": 52.0, "sweep_curve": 0.4, "attack": 0.02, "decay": 1.5,
			"amp": 0.6 * loud})
		Synth.add_noise(buf, {"rate": RATE, "start": beat * 3.0, "len": 0.5, "cutoff": 300.0,
			"cutoff_end": 120.0, "q": 0.7, "attack": 0.02, "decay": 0.45, "amp": 0.4 * loud,
			"seed": 760 + beat})


## Wind in the tops of firs: it comes in from one side and goes over.
static func _firs() -> PackedFloat32Array:
	var buf := Synth.buffer(11.0, AIR_RATE)
	Synth.add_noise(buf, {"rate": AIR_RATE, "len": 11.0, "cutoff": 640.0, "q": 0.5,
		"env": "asr", "attack": 0.05, "release": 0.05, "amp": 0.16, "seed": 740})
	for i: int in 4:
		Synth.add_noise(buf, {"rate": AIR_RATE, "start": i * 2.3 + 0.2, "len": 3.6,
			"cutoff": 420.0 + 120.0 * (i % 2), "cutoff_end": 1150.0 - 150.0 * (i % 3), "q": 0.8,
			"env": "asr", "attack": 1.7, "release": 1.6, "amp": 0.3, "seed": 741 + i})
	return Synth.crossfade_loop(buf, 1.4, AIR_RATE)


## --- the Moon -----------------------------------------------------------------

static func _moon_bed(buf: PackedFloat32Array) -> void:
	for note: Array in MOON_GLASS:
		Synth.add_tone(buf, {"rate": RATE, "start": float(note[0]), "len": 5.0,
			"freq": _hz(329.63, float(note[1])), "env": "asr", "attack": 0.9, "release": 3.4,
			"amp": 0.3})
		Synth.add_tone(buf, {"rate": RATE, "start": float(note[0]) + 0.3, "len": 4.0,
			"freq": _hz(329.63, float(note[1]) + 12.0) * 1.003, "env": "asr", "attack": 1.2,
			"release": 2.4, "amp": 0.1})


## His own heart, and nothing else: it is the only thing up here that can hurry.
static func _moon_drive(buf: PackedFloat32Array) -> void:
	for beat: int in 40:
		for half: int in 2:
			Synth.add_tone(buf, {"rate": RATE, "start": beat + half * 0.27, "len": 0.2,
				"freq": 210.0 - half * 30.0, "freq_end": 130.0, "sweep_curve": 0.5,
				"attack": 0.006, "decay": 0.17, "amp": 0.6 - 0.2 * half})


## In, and out, and a rest: two breaths to a loop, and no two the same.
static func _helmet() -> PackedFloat32Array:
	var buf := Synth.buffer(MOON_BREATH * 2.0, AIR_RATE)
	for i: int in 2:
		var at := MOON_BREATH * i + 0.15
		Synth.add_noise(buf, {"rate": AIR_RATE, "start": at, "len": 1.3, "cutoff": 1100.0,
			"cutoff_end": 1900.0 + 200.0 * i, "q": 1.6, "env": "asr", "attack": 0.7,
			"release": 0.35, "amp": 0.3, "seed": 500 + i})
		Synth.add_noise(buf, {"rate": AIR_RATE, "start": at + 1.75, "len": 1.7,
			"cutoff": 1500.0, "cutoff_end": 600.0, "q": 1.3, "env": "asr", "attack": 0.2,
			"release": 1.2, "amp": 0.42 - 0.06 * i, "seed": 520 + i})
	return buf
