class_name Music
extends RefCounted
## The score: one procedurally baked loop, in two stems.
##
## Mode and harmony. The first score was an Andalusian cadence, D minor walking
## down to A under a melody in Hijaz, over a saw drone: the shadow side of the
## city. This is the same coast in sunlight -- alegrias, the major-key flamenco
## of Cadiz. Eight chords, two bars each: D, C, G, D, B minor, G, A, D. The C in
## the first half is not in D major. It is the flattened seventh the old modes
## have, and it is what keeps the tune from being a nursery rhyme and in the same
## town as the arches.
##
## Instrumentation is all Synth: a plucked oud on the melody, the same string
## rolled softly into chords under it, a pad so quiet it is only warmth, and,
## when the game raises the intensity, a light frame drum, handclaps (palmas) on
## the backbeat and a reed doubling the second half.
##
## Two stems, not two mixes. `build_stems()` returns [bed, drive]: the bed always
## plays, the drive adds the drum, the claps and the reed. The director
## cross-fades the drive by intensity, so raising the tension costs a volume ramp
## instead of a re-bake, and both stems share one loop length so they stay locked.
##
## Rate is 22 kHz. The old score was baked at 16 because nothing in it lived
## above 5 kHz, which was a fair description of the problem.

const RATE := 22050
const BPM := 100.0
const BEATS_PER_BAR := 4
const BARS := 16
## Notes may ring past the end; the tail is folded back onto the head so the
## seam is a continuation rather than a cut.
const TAIL := 3.0

const TONIC := 293.66 # D4; everything is written in semitones from here

## Two bars each: the chord as it is rolled, low string first.
const CHORD_BARS := 2
const CHORDS := [
	[-12, -5, 0, 4], # D
	[-14, -7, -2, 2], # C
	[-7, -3, 0, 5], # G
	[-12, -5, 0, 4], # D
	[-15, -8, -3, 2], # B minor
	[-7, -3, 0, 5], # G
	[-17, -10, -5, -1], # A
	[-12, -5, 0, 4], # D
]
## Where in a bar the chord is rolled, and how hard. The second is only the top
## three strings.
const ROLLS := [[0.0, 1.0], [2.5, 0.55]]
## How hard the bed's pluck spikes are pressed, as Synth.soft_clip()'s drive.
const BED_PRESS := 3.0
## Between one string of a roll and the next, in seconds.
const ROLL_SPREAD := 0.028

## [bar, beat, semitone, amp, gate_in_beats]. Written out rather than generated:
## a tune is cheaper to read, and to re-voice, than a generator with a taste
## parameter.
##
## Sparse on purpose. A phone test called the first score, with a busy phrase in
## every bar, annoying: a phrase that comes round every half minute is learned
## by the third pass and heard as a nag from then on. So each four bars are a
## phrase and a rest, nothing goes above the octave, and the gaps are where the
## swords are heard.
const MELODY := [
	[0, 0.0, 7, 0.70, 2.0], [0, 2.0, 9, 0.45, 1.0], [0, 3.0, 7, 0.50, 1.0],
	[1, 0.0, 4, 0.60, 3.0],
	[2, 0.0, 7, 0.60, 1.5], [2, 1.5, 10, 0.50, 1.5], [2, 3.0, 7, 0.40, 1.0],
	[3, 0.0, 2, 0.55, 3.0],
	[4, 0.0, 5, 0.60, 1.0], [4, 1.0, 7, 0.45, 1.0], [4, 2.0, 9, 0.60, 2.0],
	[5, 0.0, 5, 0.50, 3.0],
	[6, 0.0, 4, 0.60, 1.5], [6, 1.5, 2, 0.45, 0.5], [6, 2.0, 0, 0.60, 3.0],
	[8, 0.0, 9, 0.65, 2.0], [8, 2.0, 12, 0.55, 2.0],
	[9, 0.0, 9, 0.50, 3.0],
	[10, 0.0, 5, 0.55, 1.0], [10, 1.0, 9, 0.50, 1.0], [10, 2.0, 12, 0.60, 2.0],
	[11, 0.0, 9, 0.50, 3.0],
	[12, 0.0, 7, 0.60, 1.5], [12, 1.5, 9, 0.45, 0.5], [12, 2.0, 11, 0.60, 2.0],
	[13, 0.0, 7, 0.50, 1.0], [13, 1.0, 2, 0.55, 3.0],
	[14, 0.0, 4, 0.55, 1.0], [14, 1.0, 2, 0.40, 1.0], [14, 2.0, 0, 0.65, 3.0],
]

## Bars where the reed doubles the melody, at pitch: the way home only.
const REED_BARS := [12, 13, 14]

## Percussion, in beats. The drum is low and light, the claps are the backbeat,
## and there is no shaker: a hiss on every eighth is the most tiring thing a
## phone can play.
const DUM_BEATS := [0.0, 2.5]
const TEK_BEATS := [1.5]
const CLAP_BEATS := [1.0, 3.0]


static func beat_seconds() -> float:
	return 60.0 / BPM


static func loop_seconds() -> float:
	return beat_seconds() * float(BEATS_PER_BAR * BARS)


static func loop_samples() -> int:
	return int(round(loop_seconds() * float(RATE)))


static func note_hz(semitones: float) -> float:
	return TONIC * pow(2.0, semitones / 12.0)


## [bed, drive] — both exactly one loop long, both loop-flagged.
static func build_stems(seed_value: int = 20250) -> Array[AudioStreamWAV]:
	var out: Array[AudioStreamWAV] = []
	out.append(Synth.to_wav(build_bed(seed_value), RATE, true))
	out.append(Synth.to_wav(build_drive(seed_value), RATE, true))
	return out


## Melody, chords and pad: what the game sounds like when nothing is happening.
static func build_bed(seed_value: int = 20250) -> PackedFloat32Array:
	var beat := beat_seconds()
	var bar := beat * float(BEATS_PER_BAR)
	var buf := Synth.buffer(loop_seconds() + TAIL, RATE)

	# A chord comes back many times and a string costs far more to compute than
	# to copy, so each is rolled once and mixed in wherever it is played.
	var rolled := {}
	for b: int in BARS:
		var chord: Array = CHORDS[b / CHORD_BARS]
		for r: int in ROLLS.size():
			var key := "%s/%d" % [chord, r]
			if not rolled.has(key):
				rolled[key] = _roll(chord, r > 0, seed_value + 500 + rolled.size() * 11)
			Synth.mix_into(buf, rolled[key], float(b) * bar + float(ROLLS[r][0]) * beat,
				float(ROLLS[r][1]), RATE)

	# The pad: the chord's top note on a triangle, under everything. One note,
	# because a held tone is the dearest thing here to bake.
	for section: int in CHORDS.size():
		Synth.add_tone(buf, {
			"rate": RATE, "start": float(section * CHORD_BARS) * bar,
			"len": bar * float(CHORD_BARS) + 0.4,
			"freq": note_hz(float(CHORDS[section][3])),
			"shape": Synth.SHAPE_TRIANGLE, "env": "asr",
			"attack": 0.7, "release": 0.6, "amp": 0.03,
		})

	for i: int in MELODY.size():
		var note: Array = MELODY[i]
		var at := float(note[0]) * bar + float(note[1]) * beat
		var gate := float(note[4]) * beat
		Synth.add_pluck(buf, {
			"rate": RATE, "start": at, "len": gate + 0.5,
			"freq": note_hz(float(note[2])), "decay": 1.0 + float(note[3]) * 0.6,
			"brightness": 0.85, "amp": float(note[3]) * 0.5,
			"release": 0.25, "seed": seed_value + i * 31,
		})
		# A quick grace note a tone below on the long notes: the ornament is the
		# style, and it costs one extra pluck.
		if float(note[4]) >= 2.0:
			Synth.add_pluck(buf, {
				"rate": RATE, "start": maxf(0.0, at - 0.07), "len": 0.13,
				"freq": note_hz(float(note[2]) - 2.0), "decay": 0.2,
				"brightness": 0.75, "amp": float(note[3]) * 0.16,
				"release": 0.05, "seed": seed_value + 991 + i,
			})

	var folded := Synth.fold_tail(buf, loop_samples())
	Synth.remove_dc(folded)
	Synth.air(folded, 2500.0, 4.0, RATE)
	# A pluck is a spike and then a note. Scaled by its spikes the whole tune
	# came out under the claps, so they are pressed down before it is levelled.
	Synth.normalize(folded, 1.0)
	Synth.soft_clip(folded, BED_PRESS)
	Synth.normalize(folded, 0.80)
	return folded


## Drum, claps and the reed doubling: everything the intensity adds.
static func build_drive(seed_value: int = 20250) -> PackedFloat32Array:
	var beat := beat_seconds()
	var bar := beat * float(BEATS_PER_BAR)
	var buf := Synth.buffer(loop_seconds() + TAIL, RATE)

	for b: int in BARS:
		var bar_at := float(b) * bar
		for d: int in DUM_BEATS.size():
			_dum(buf, bar_at + float(DUM_BEATS[d]) * beat,
				0.9 if d == 0 else 0.7, seed_value + b * 7 + d)
		for t: int in TEK_BEATS.size():
			_tek(buf, bar_at + float(TEK_BEATS[t]) * beat,
				0.45, seed_value + b * 13 + t)
		for c: int in CLAP_BEATS.size():
			GoldVoices.clap(buf, RATE, bar_at + float(CLAP_BEATS[c]) * beat,
				0.34 if c == 0 else 0.42, seed_value + 700 + b * 17 + c * 5)

	for i: int in MELODY.size():
		var note: Array = MELODY[i]
		if not REED_BARS.has(int(note[0])):
			continue
		var at := float(note[0]) * bar + float(note[1]) * beat
		var gate := float(note[4]) * beat
		# A ney is mostly breath: a soft triangle with vibrato, plus a band of
		# noise riding the same envelope.
		Synth.add_tone(buf, {
			"rate": RATE, "start": at, "len": gate * 0.95,
			"freq": note_hz(float(note[2])),
			"shape": Synth.SHAPE_TRIANGLE, "env": "asr",
			"attack": 0.05, "release": 0.12, "amp": float(note[3]) * 0.2,
			"vibrato_hz": 4.6, "vibrato_cents": 18.0,
		})
		Synth.add_noise(buf, {
			"rate": RATE, "start": at, "len": gate * 0.9,
			"cutoff": note_hz(float(note[2])) * 3.0, "q": 1.4,
			"env": "asr", "attack": 0.06, "release": 0.12,
			"amp": float(note[3]) * 0.06, "seed": seed_value + 400 + i,
		})

	var folded := Synth.fold_tail(buf, loop_samples())
	Synth.remove_dc(folded)
	Synth.soft_clip(folded, 1.1)
	Synth.normalize(folded, 0.55)
	return folded


## A chord rolled across the strings, low to high; `light` leaves the bass out.
static func _roll(chord: Array, light: bool, seed_value: int) -> PackedFloat32Array:
	var buf := Synth.buffer(1.7, RATE)
	for i: int in chord.size():
		if light and i == 0:
			continue
		Synth.add_pluck(buf, {
			"rate": RATE, "start": ROLL_SPREAD * float(i), "len": 1.55,
			"freq": note_hz(float(chord[i])), "decay": 1.1, "brightness": 0.6,
			"amp": 0.1 if i == 0 else 0.13, "release": 0.5, "seed": seed_value + i,
		})
	return buf


## The open stroke: a membrane is a pitch that falls away fast. Tuned up to a
## hand drum's, so it taps the time rather than tolling it.
static func _dum(buf: PackedFloat32Array, at: float, amp: float, seed_value: int) -> void:
	Synth.add_tone(buf, {
		"rate": RATE, "start": at, "len": 0.2, "freq": 190.0, "freq_end": 118.0,
		"sweep_curve": 0.55, "attack": 0.002, "decay": 0.18, "curve": 2.6,
		"amp": 0.42 * amp,
	})
	Synth.add_noise(buf, {
		"rate": RATE, "start": at, "len": 0.05, "cutoff": 1800.0,
		"cutoff_end": 800.0, "q": 1.0, "decay": 0.04, "curve": 2.6,
		"amp": 0.24 * amp, "seed": seed_value,
	})


## The rim stroke: almost all noise, with just enough pitch to place it.
static func _tek(buf: PackedFloat32Array, at: float, amp: float, seed_value: int) -> void:
	Synth.add_noise(buf, {
		"rate": RATE, "start": at, "len": 0.06, "cutoff": 3200.0,
		"cutoff_end": 2000.0, "q": 1.3, "decay": 0.045, "curve": 3.0,
		"amp": 0.4 * amp, "seed": seed_value,
	})
	Synth.add_tone(buf, {
		"rate": RATE, "start": at, "len": 0.05, "freq": 640.0, "freq_end": 520.0,
		"decay": 0.04, "curve": 2.6, "amp": 0.14 * amp,
	})


## A continuous render of both stems for the previews: the same mix the
## director produces, with the intensity ramped so a listener hears the bed
## first and the drum arrive. Loops the stems rather than re-baking them.
static func render_excerpt(seconds: float, seed_value: int = 20250) -> PackedFloat32Array:
	var bed := build_bed(seed_value)
	var drive := build_drive(seed_value)
	var out := Synth.buffer(seconds, RATE)
	var n := out.size()
	var ramp_in := 10.0
	var ramp_out := 24.0

	for i: int in n:
		var t := float(i) / float(RATE)
		var intensity := clampf((t - ramp_in) / maxf(1.0, ramp_out - ramp_in), 0.0, 1.0)
		out[i] = bed[i % bed.size()] * 0.85 + drive[i % drive.size()] * 0.85 * intensity
	Synth.fade_edges(out, 0.05, 1.5, RATE)
	# Two stems at 0.8 peak sum past full scale; the game solves that with the
	# music bus fader, the preview has to solve it here.
	Synth.normalize(out, 0.92)
	return out
